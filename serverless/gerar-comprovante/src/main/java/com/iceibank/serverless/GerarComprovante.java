package com.iceibank.serverless;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.SQSBatchResponse;
import com.amazonaws.services.lambda.runtime.events.SQSEvent;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.dynamodb.model.AttributeValue;
import software.amazon.awssdk.services.dynamodb.model.ConditionalCheckFailedException;
import software.amazon.awssdk.services.dynamodb.model.PutItemRequest;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Função Lambda acionada pela fila SQS "comprovantes". Cada mensagem é o resultado de uma
 * transferência (publicado pela agência coordenadora no tópico SNS). Para cada uma:
 *   1. grava o comprovante (JSON) no bucket S3, em comprovantes/{txId}.json;
 *   2. registra um índice no DynamoDB (tabela "comprovantes", chave txId).
 * O SQS entrega "pelo menos uma vez", então a função é IDEMPOTENTE: a chave do S3 é o
 * txId (reprocessar sobrescreve o mesmo objeto) e o índice só é criado se ainda não existir.
 * Mensagens que falham voltam sozinhas para a fila (batchItemFailures), sem afetar o lote.
 */
public class GerarComprovante implements RequestHandler<SQSEvent, SQSBatchResponse> {
    private static final String BUCKET = System.getenv().getOrDefault("BUCKET", "iceibank-comprovantes");
    private static final String TABELA = System.getenv().getOrDefault("TABELA", "comprovantes");
    private static final ObjectMapper JSON = new ObjectMapper();

    // Criados uma vez por ambiente de execução e reaproveitados entre invocações ("warm start").
    private final S3Client s3 = Clientes.s3();
    private final DynamoDbClient dynamo = Clientes.dynamo();

    @Override
    public SQSBatchResponse handleRequest(SQSEvent evento, Context contexto) {
        List<SQSBatchResponse.BatchItemFailure> falhas = new ArrayList<>();
        for (SQSEvent.SQSMessage mensagem : evento.getRecords()) {
            try {
                processar(mensagem.getBody(), contexto);
            } catch (Exception erro) {
                contexto.getLogger().log("falha ao processar " + mensagem.getMessageId() + ": " + erro + "\n");
                falhas.add(new SQSBatchResponse.BatchItemFailure(mensagem.getMessageId())); // só esta volta para a fila
            }
        }
        return new SQSBatchResponse(falhas);
    }

    private void processar(String corpo, Context contexto) throws Exception {
        JsonNode ev = lerEvento(corpo);
        String txId = ev.path("txId").asText("");
        if (txId.isEmpty()) throw new IllegalArgumentException("Evento sem txId: " + corpo);

        String emitidoEm = Instant.now().toString();
        ObjectNode comprovante = ((ObjectNode) ev.deepCopy())
                .put("emitidoEm", emitidoEm)
                .put("mensagem", "COMMIT".equals(ev.path("resultado").asText())
                        ? "Transferencia concluida." : "Transferencia nao realizada.");

        s3.putObject(PutObjectRequest.builder().bucket(BUCKET).key("comprovantes/" + txId + ".json")
                        .contentType("application/json").build(),
                RequestBody.fromString(JSON.writerWithDefaultPrettyPrinter().writeValueAsString(comprovante)));

        try {
            dynamo.putItem(PutItemRequest.builder().tableName(TABELA)
                    .item(Map.of(
                            "txId", AttributeValue.fromS(txId),
                            "resultado", AttributeValue.fromS(ev.path("resultado").asText()),
                            "valor", AttributeValue.fromN(ev.path("valor").asText("0")),
                            "idOrigem", AttributeValue.fromN(ev.path("idOrigem").asText("0")),
                            "idDestino", AttributeValue.fromN(ev.path("idDestino").asText("0")),
                            "coordenador", AttributeValue.fromN(ev.path("coordenador").asText("0")),
                            "emitidoEm", AttributeValue.fromS(emitidoEm)))
                    .conditionExpression("attribute_not_exists(txId)") // reentrega da mesma mensagem: ignora
                    .build());
            contexto.getLogger().log("comprovante emitido: " + txId + " " + ev.path("resultado").asText() + "\n");
        } catch (ConditionalCheckFailedException repetida) {
            contexto.getLogger().log("mensagem repetida ignorada (idempotencia): " + txId + "\n");
        }
    }

    /** Sem "raw message delivery", o SNS embrulha o evento em um envelope com o campo Message. */
    static JsonNode lerEvento(String corpo) throws Exception {
        JsonNode externo = JSON.readTree(corpo);
        return externo.has("Message") ? JSON.readTree(externo.get("Message").asText()) : externo;
    }
}
