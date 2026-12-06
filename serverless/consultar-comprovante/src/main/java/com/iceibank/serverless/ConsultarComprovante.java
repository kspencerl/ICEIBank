package com.iceibank.serverless;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.APIGatewayProxyRequestEvent;
import com.amazonaws.services.lambda.runtime.events.APIGatewayProxyResponseEvent;
import com.fasterxml.jackson.databind.ObjectMapper;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.dynamodb.model.AttributeValue;
import software.amazon.awssdk.services.dynamodb.model.GetItemRequest;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Segunda função Lambda: GET /comprovantes/{txId}, exposta por um API Gateway (integração
 * proxy). Consulta o índice no DynamoDB; se o txId não existir, responde 404. Se existir,
 * devolve o comprovante completo guardado no S3 (ou, na falta dele, o próprio índice).
 */
public class ConsultarComprovante implements RequestHandler<APIGatewayProxyRequestEvent, APIGatewayProxyResponseEvent> {
    private static final String BUCKET = System.getenv().getOrDefault("BUCKET", "iceibank-comprovantes");
    private static final String TABELA = System.getenv().getOrDefault("TABELA", "comprovantes");
    private static final Pattern TX_ID = Pattern.compile("[A-Za-z0-9-]{1,64}");
    private static final ObjectMapper JSON = new ObjectMapper();

    private final S3Client s3 = Clientes.s3();
    private final DynamoDbClient dynamo = Clientes.dynamo();

    @Override
    public APIGatewayProxyResponseEvent handleRequest(APIGatewayProxyRequestEvent req, Context contexto) {
        String txId = req.getPathParameters() == null ? null : req.getPathParameters().get("txId");
        if (txId == null || !TX_ID.matcher(txId).matches()) {
            return resposta(400, Map.of("erro", "Informe um txId valido em /comprovantes/{txId}."));
        }
        try {
            var item = dynamo.getItem(GetItemRequest.builder().tableName(TABELA)
                    .key(Map.of("txId", AttributeValue.fromS(txId))).consistentRead(true).build());
            if (!item.hasItem() || item.item().isEmpty()) {
                return resposta(404, Map.of("erro", "Comprovante nao encontrado.", "txId", txId));
            }
            try {
                String comprovante = s3.getObjectAsBytes(GetObjectRequest.builder().bucket(BUCKET)
                        .key("comprovantes/" + txId + ".json").build()).asUtf8String();
                return new APIGatewayProxyResponseEvent().withStatusCode(200)
                        .withHeaders(Map.of("Content-Type", "application/json")).withBody(comprovante);
            } catch (NoSuchKeyException semArquivo) {
                Map<String, Object> indice = new LinkedHashMap<>();
                item.item().forEach((k, v) -> indice.put(k, v.s() != null ? v.s() : v.n()));
                return resposta(200, indice);
            }
        } catch (Exception erro) {
            contexto.getLogger().log("erro ao consultar " + txId + ": " + erro + "\n");
            return resposta(500, Map.of("erro", "Falha ao consultar o comprovante."));
        }
    }

    private static APIGatewayProxyResponseEvent resposta(int status, Object corpo) {
        try {
            return new APIGatewayProxyResponseEvent().withStatusCode(status)
                    .withHeaders(Map.of("Content-Type", "application/json")).withBody(JSON.writeValueAsString(corpo));
        } catch (Exception e) {
            return new APIGatewayProxyResponseEvent().withStatusCode(500).withBody("{\"erro\":\"serializacao\"}");
        }
    }
}
