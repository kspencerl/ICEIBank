#!/bin/sh
# Cria, dentro do LocalStack, os recursos "AWS" do ICEIBank: topico SNS, fila SQS (com
# dead-letter queue), bucket S3, tabela DynamoDB, as duas funcoes Lambda (Java) e o
# API Gateway que expoe a consulta de comprovantes.
# Rode UMA vez a cada vez que o LocalStack subir (ele nao guarda estado entre reinicios):
#   docker compose exec localstack sh /scripts/init.sh
# Antes, empacote as funcoes:  cd serverless && ./gradlew pacotes
set -e
CONTA=000000000000
REGIAO=us-east-1
TOPICO=arn:aws:sns:$REGIAO:$CONTA:iceibank-transferencias-concluidas
FILA=arn:aws:sqs:$REGIAO:$CONTA:comprovantes
DLQ=arn:aws:sqs:$REGIAO:$CONTA:comprovantes-dlq
PAPEL=arn:aws:iam::$CONTA:role/lambda-role
AMBIENTE="Variables={BUCKET=iceibank-comprovantes,TABELA=comprovantes}"

echo "Criando topico SNS, fila SQS (com DLQ) e a inscricao entre eles..."
awslocal sns create-topic --name iceibank-transferencias-concluidas
awslocal sqs create-queue --queue-name comprovantes-dlq
# Uma mensagem que falhar 3 vezes vai para a DLQ, em vez de voltar para sempre. A
# visibilidade (30 s) precisa ser maior que o timeout da funcao (25 s).
awslocal sqs create-queue --queue-name comprovantes \
  --attributes '{"VisibilityTimeout":"30","RedrivePolicy":"{\"deadLetterTargetArn\":\"'$DLQ'\",\"maxReceiveCount\":\"3\"}"}'
awslocal sns subscribe --topic-arn $TOPICO --protocol sqs --notification-endpoint $FILA \
  --attributes RawMessageDelivery=true

echo "Criando bucket S3 e tabela DynamoDB..."
awslocal s3 mb s3://iceibank-comprovantes
awslocal dynamodb create-table --table-name comprovantes \
  --attribute-definitions AttributeName=txId,AttributeType=S \
  --key-schema AttributeName=txId,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST

echo "Criando o papel (IAM) e as funcoes Lambda..."
awslocal iam create-role --role-name lambda-role \
  --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
awslocal lambda create-function --function-name gerar-comprovante \
  --runtime java21 --handler com.iceibank.serverless.GerarComprovante::handleRequest \
  --memory-size 512 --timeout 25 --role $PAPEL \
  --zip-file fileb:///serverless/gerar-comprovante.zip --environment "$AMBIENTE"
awslocal lambda create-function --function-name consultar-comprovante \
  --runtime java21 --handler com.iceibank.serverless.ConsultarComprovante::handleRequest \
  --memory-size 512 --timeout 30 --role $PAPEL \
  --zip-file fileb:///serverless/consultar-comprovante.zip --environment "$AMBIENTE"
awslocal lambda wait function-active-v2 --function-name gerar-comprovante
awslocal lambda wait function-active-v2 --function-name consultar-comprovante

echo "Ligando a fila a funcao gerar-comprovante (event source mapping)..."
awslocal lambda create-event-source-mapping --function-name gerar-comprovante \
  --event-source-arn $FILA --batch-size 5 --function-response-types ReportBatchItemFailures

echo "Criando o API Gateway: GET /comprovantes/{txId} -> consultar-comprovante..."
# _custom_id_ e um recurso do LocalStack que fixa o id da API (a URL fica previsivel).
API=$(awslocal apigateway create-rest-api --name iceibank-comprovantes \
  --tags _custom_id_=iceibank --query id --output text)
RAIZ=$(awslocal apigateway get-resources --rest-api-id $API --query 'items[?path==`/`].id' --output text)
COMPROVANTES=$(awslocal apigateway create-resource --rest-api-id $API --parent-id $RAIZ \
  --path-part comprovantes --query id --output text)
POR_TX=$(awslocal apigateway create-resource --rest-api-id $API --parent-id $COMPROVANTES \
  --path-part '{txId}' --query id --output text)
awslocal apigateway put-method --rest-api-id $API --resource-id $POR_TX --http-method GET \
  --authorization-type NONE --request-parameters method.request.path.txId=true
awslocal apigateway put-integration --rest-api-id $API --resource-id $POR_TX --http-method GET \
  --type AWS_PROXY --integration-http-method POST \
  --uri arn:aws:apigateway:$REGIAO:lambda:path/2015-03-31/functions/arn:aws:lambda:$REGIAO:$CONTA:function:consultar-comprovante/invocations
awslocal lambda add-permission --function-name consultar-comprovante --statement-id apigateway \
  --action lambda:InvokeFunction --principal apigateway.amazonaws.com \
  --source-arn "arn:aws:execute-api:$REGIAO:$CONTA:$API/*/GET/comprovantes/*"
awslocal apigateway create-deployment --rest-api-id $API --stage-name prod

echo "Pronto."
echo "Consulta de comprovante: http://localhost:4566/_aws/execute-api/$API/prod/comprovantes/<txId>"
