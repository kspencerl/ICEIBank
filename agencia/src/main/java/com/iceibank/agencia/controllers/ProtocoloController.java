package com.iceibank.agencia.controllers;

import com.iceibank.agencia.persistence.ArmazenamentoService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import java.util.Map;

/** Endpoint de inspeção interno. As mensagens 2PC serão adicionadas na Parte B. */
@RestController @RequestMapping("/2pc") @RequiredArgsConstructor
public class ProtocoloController {
    private final ArmazenamentoService armazenamento;
    @GetMapping("/transacoes") public Map<String, Object> transacoes() {
        var e = armazenamento.estado();
        return Map.of("coordenacoes", e.coordenacoes, "participacoes", e.participacoes, "reservas", e.reservas);
    }
}
