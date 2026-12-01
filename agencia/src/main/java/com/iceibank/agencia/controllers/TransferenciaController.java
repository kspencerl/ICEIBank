package com.iceibank.agencia.controllers;

import com.iceibank.agencia.model.TransferenciaRequest;
import com.iceibank.agencia.services.BullyService;
import com.iceibank.agencia.services.ClienteInterno;
import com.iceibank.agencia.services.Coordenador;
import com.iceibank.agencia.services.ValidacaoFinanceira;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Sprint 4: a transferência passa pelo Two-Phase Commit. Qualquer agência recebe o pedido
 * do cliente, mas quem COORDENA o 2PC é sempre a líder eleita pelo Bully. Se esta agência
 * não for a líder, encaminha o pedido a ela (rota interna /2pc/coordenar).
 *
 * Respostas: 200 (COMMIT), 422 (ABORT, com os motivos) e 503 (sem líder ou coordenador
 * inacessível: nada foi aplicado, ou o próprio 2PC resolverá a transação sozinho).
 */
@RestController
@RequiredArgsConstructor
public class TransferenciaController {

    @Value("${agencia.id:0}")
    private int idAgenciaLocal;

    private final BullyService bully;
    private final Coordenador coordenador;
    private final ClienteInterno cliente;
    private final ValidacaoFinanceira validacaoFinanceira;

    @PostMapping("/transferencias")
    public ResponseEntity<?> transferir(@RequestBody TransferenciaRequest req) {
        ResponseEntity<?> invalida = validar(req);
        if (invalida != null) return invalida;

        Integer lider = bully.obterLiderAtual();
        if (lider == null) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                    .body(Map.of("erro", "Sem líder eleito no momento. Tente novamente."));
        }
        if (lider == idAgenciaLocal) return responder(coordenador.coordenar(req.idOrigem(), req.idDestino(), req.valor()));

        try {
            var r = cliente.post(lider, "/2pc/coordenar", req, Duration.ofSeconds(15));
            return ResponseEntity.status(r.status()).body(r.corpo());
        } catch (Exception erro) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(Map.of("erro",
                    "Coordenador (agência " + lider + ") indisponível. Se a transação já tinha sido decidida, o 2PC a concluirá sozinho; consulte o saldo antes de tentar de novo."));
        }
    }

    /** Rota interna: outra agência pede para esta líder coordenar. */
    @PostMapping("/2pc/coordenar")
    public ResponseEntity<?> coordenarARequisicao(@RequestBody TransferenciaRequest req) {
        if (!Integer.valueOf(idAgenciaLocal).equals(bully.obterLiderAtual())) {
            return ResponseEntity.status(HttpStatus.CONFLICT).body(Map.of("erro", "Esta agência não é a líder."));
        }
        ResponseEntity<?> invalida = validar(req);
        if (invalida != null) return invalida;
        return responder(coordenador.coordenar(req.idOrigem(), req.idDestino(), req.valor()));
    }

    private ResponseEntity<?> validar(TransferenciaRequest req) {
        if (!validacaoFinanceira.valorPositivo(req.valor())) {
            return ResponseEntity.badRequest().body(Map.of("erro", "O valor deve ser positivo."));
        }
        if (req.idOrigem() < 0 || req.idDestino() < 0) {
            return ResponseEntity.badRequest().body(Map.of("erro", "Informe idOrigem e idDestino válidos."));
        }
        if (req.idOrigem() == req.idDestino()) {
            return ResponseEntity.badRequest().body(Map.of("erro", "Origem e destino devem ser diferentes."));
        }
        return null;
    }

    private ResponseEntity<?> responder(Map<String, Object> resumo) {
        Map<String, Object> corpo = new LinkedHashMap<>(resumo);
        boolean commit = "COMMIT".equals(resumo.get("resultado"));
        if (commit) {
            corpo.put("mensagem", "Transferência concluída (2PC: COMMIT).");
        } else {
            // "erro" mantém a compatibilidade com o frontend web e com o app Flutter.
            corpo.put("erro", "Transferência não realizada (2PC: ABORT): "
                    + String.join(" ", ((List<?>) resumo.get("motivos")).stream().map(String::valueOf).toList()));
        }
        return ResponseEntity.status(commit ? HttpStatus.OK : HttpStatus.UNPROCESSABLE_CONTENT).body(corpo);
    }
}
