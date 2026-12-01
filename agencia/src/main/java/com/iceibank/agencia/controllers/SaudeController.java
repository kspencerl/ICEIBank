package com.iceibank.agencia.controllers;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * Endpoint público usado pelo healthcheck do docker compose. Só responde depois que o
 * Spring terminou de subir (inclusive a recuperação do 2PC), então "healthy" significa
 * "pronta para receber requisições".
 */
@RestController
public class SaudeController {
    @Value("${agencia.id:0}")
    private int idAgencia;

    @GetMapping("/saude")
    public Map<String, Object> saude() {
        return Map.of("status", "ok", "agencia", idAgencia);
    }
}
