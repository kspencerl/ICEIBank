package com.iceibank.agencia.services;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Arrays;
import java.util.Map;

/**
 * Cliente HTTP para falar com as agências nas rotas internas (Bully e 2PC).
 * Já anexa o token compartilhado (x-token-interno) em todas as requisições.
 */
@Component
public class ClienteInterno {
    public record Resposta(int status, Map<String, Object> corpo) {
        public boolean sucesso() { return status >= 200 && status < 300; }
    }

    private final String[] urls;
    private final String token;
    private final ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(2)).build();

    public ClienteInterno(@Value("${bully.urls}") String urls, @Value("${interno.segredo}") String token,
                          ObjectMapper json) {
        this.urls = Arrays.stream(urls.split(",")).map(String::trim).toArray(String[]::new);
        this.token = token;
        this.json = json;
    }

    public String urlDe(int idAgencia) { return urls[idAgencia]; }

    public Resposta post(int idAgencia, String rota, Object corpo, Duration timeout) throws IOException {
        HttpRequest req = base(idAgencia, rota, timeout).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(corpo))).build();
        return enviar(req);
    }

    public Resposta get(int idAgencia, String rota, Duration timeout) throws IOException {
        return enviar(base(idAgencia, rota, timeout).GET().build());
    }

    private HttpRequest.Builder base(int idAgencia, String rota, Duration timeout) {
        return HttpRequest.newBuilder(URI.create(urls[idAgencia] + rota)).timeout(timeout)
                .header("x-token-interno", token);
    }

    private Resposta enviar(HttpRequest req) throws IOException {
        try {
            HttpResponse<String> r = http.send(req, HttpResponse.BodyHandlers.ofString());
            Map<String, Object> corpo = r.body() == null || r.body().isBlank()
                    ? Map.of() : json.readValue(r.body(), new TypeReference<Map<String, Object>>() {});
            return new Resposta(r.statusCode(), corpo);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IOException("Requisição interrompida", e);
        }
    }

    /** Converte o vetorEnvio de um corpo JSON (lista de números) em int[]. */
    public static int[] vetor(Object valor) {
        if (!(valor instanceof java.util.List<?> lista)) return null;
        return lista.stream().mapToInt(v -> ((Number) v).intValue()).toArray();
    }
}
