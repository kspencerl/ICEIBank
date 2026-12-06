package com.iceibank.agencia.services;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.iceibank.agencia.persistence.EstadoDuravel.Coordenacao;
import com.iceibank.agencia.persistence.EstadoDuravel.ParticipanteCoord;
import jakarta.annotation.PreDestroy;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import software.amazon.awssdk.auth.credentials.DefaultCredentialsProvider;
import software.amazon.awssdk.http.urlconnection.UrlConnectionHttpClient;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.sns.SnsClient;
import software.amazon.awssdk.services.sns.model.PublishRequest;

import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Publica, em um tópico SNS (na nuvem local, o LocalStack), o resultado de cada
 * transferência decidida. É uma notificação "melhor esforço": acontece FORA do caminho
 * crítico do 2PC, em outra thread e com timeout curto. Se a nuvem estiver fora do ar, a
 * transferência não é afetada (só o comprovante deixa de ser gerado).
 *
 * Só fica ativo se SNS_TOPIC_ARN estiver definido. O endpoint vem de AWS_ENDPOINT_URL
 * (ex.: http://localstack:4566); sem ele, o SDK usa a AWS real.
 */
@Service
public class EventosNuvem {
    private final int idAgencia;
    private final String topico;
    private final RelogioVetorial relogio;
    private final EventLogService registro;
    private final ObjectMapper json;
    private final SnsClient sns;
    private final ExecutorService publicador = Executors.newSingleThreadExecutor();

    public EventosNuvem(@Value("${agencia.id:0}") int idAgencia, @Value("${SNS_TOPIC_ARN:}") String topico,
                        @Value("${AWS_ENDPOINT_URL:}") String endpoint, @Value("${AWS_REGION:us-east-1}") String regiao,
                        RelogioVetorial relogio, EventLogService registro, ObjectMapper json) {
        this.idAgencia = idAgencia;
        this.topico = topico == null ? "" : topico.trim();
        this.relogio = relogio; this.registro = registro; this.json = json;
        if (this.topico.isEmpty()) {
            this.sns = null;
            return;
        }
        var builder = SnsClient.builder()
                .region(Region.of(regiao))
                .credentialsProvider(DefaultCredentialsProvider.builder().build())
                .httpClientBuilder(UrlConnectionHttpClient.builder()
                        .connectionTimeout(Duration.ofSeconds(1)).socketTimeout(Duration.ofSeconds(2)))
                .overrideConfiguration(c -> c.apiCallTimeout(Duration.ofSeconds(2)).retryStrategy(r -> r.maxAttempts(1)));
        if (endpoint != null && !endpoint.isBlank()) builder.endpointOverride(URI.create(endpoint));
        this.sns = builder.build();
    }

    public void publicarDecisao(Coordenacao coord) {
        if (sns == null) return;
        ParticipanteCoord debito = coord.participantes.stream().filter(p -> "DEBITO".equals(p.operacao.tipo)).findFirst().orElseThrow();
        ParticipanteCoord credito = coord.participantes.stream().filter(p -> "CREDITO".equals(p.operacao.tipo)).findFirst().orElseThrow();
        Map<String, Object> evento = new LinkedHashMap<>();
        evento.put("txId", coord.txId);
        evento.put("resultado", coord.decisao); // COMMIT ou ABORT
        evento.put("idOrigem", debito.operacao.idConta);
        evento.put("idDestino", credito.operacao.idConta);
        evento.put("valor", debito.operacao.valor);
        evento.put("coordenador", idAgencia);
        evento.put("decididaEm", Instant.now().toString());

        publicador.submit(() -> {
            try {
                sns.publish(PublishRequest.builder().topicArn(topico).message(json.writeValueAsString(evento)).build());
                registrar("NUVEM_EVENTO_PUBLICADO", Map.of("txId", coord.txId, "resultado", coord.decisao));
            } catch (Exception erro) {
                // Nunca propaga para o coordenador: a nuvem não está no caminho crítico.
                registrar("NUVEM_PUBLICACAO_FALHOU", Map.of("txId", coord.txId, "erro", erro.getClass().getSimpleName()));
            }
        });
    }

    private void registrar(String tipo, Object detalhes) {
        synchronized (relogio) {
            registro.registrarEvento(relogio.eventoLocal(), tipo, detalhes);
        }
    }

    @PreDestroy public void parar() {
        publicador.shutdown();
        if (sns != null) sns.close();
    }
}
