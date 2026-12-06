package com.iceibank.agencia.controllers;

import com.iceibank.agencia.persistence.ArmazenamentoService;
import com.iceibank.agencia.persistence.EstadoDuravel.Operacao;
import com.iceibank.agencia.services.Coordenador;
import com.iceibank.agencia.services.Participante;
import com.iceibank.agencia.services.RelogioVetorial;
import com.iceibank.agencia.services.SaldoService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Rotas internas do 2PC (o /2pc/coordenar fica no TransferenciaController) (chamadas apenas por outras agências). Todas exigem o cabeçalho
 * x-token-interno, verificado pelo AutenticacaoInternaFilter.
 */
@RestController @RequestMapping("/2pc") @RequiredArgsConstructor
public class ProtocoloController {
    public record PrepararRequest(String txId, Operacao operacao, Integer coordenador, int[] vetorEnvio) {}
    public record DecidirRequest(String txId, String decisao, int[] vetorEnvio) {}

    private final ArmazenamentoService armazenamento;
    private final Participante participante;
    private final Coordenador coordenador;
    private final RelogioVetorial relogio;
    private final SaldoService saldo;

    @PostMapping("/preparar")
    public ResponseEntity<?> preparar(@RequestBody PrepararRequest req) {
        if (req.txId() == null || req.operacao() == null || req.coordenador() == null
                || !("DEBITO".equals(req.operacao().tipo) || "CREDITO".equals(req.operacao().tipo))
                || !(req.operacao().valor > 0)) {
            return ResponseEntity.badRequest().body(Map.of("erro", "Informe txId, coordenador e operacao (DEBITO/CREDITO, valor > 0)."));
        }
        return ResponseEntity.ok(participante.preparar(req.txId(), req.operacao(), req.coordenador(), req.vetorEnvio()));
    }

    @PostMapping("/decidir")
    public ResponseEntity<?> decidir(@RequestBody DecidirRequest req) {
        if (req.txId() == null || !("COMMIT".equals(req.decisao()) || "ABORT".equals(req.decisao()))) {
            return ResponseEntity.badRequest().body(Map.of("erro", "Informe txId e decisao (COMMIT ou ABORT)."));
        }
        Map<String, Object> r = participante.decidir(req.txId(), req.decisao(), req.vetorEnvio());
        return ResponseEntity.status(r.containsKey("erro") ? 409 : 200).body(r);
    }

    /** Um participante em dúvida pergunta à coordenadora qual foi a decisão. */
    @GetMapping("/status/{txId}")
    public Map<String, Object> status(@PathVariable String txId) {
        return coordenador.statusDe(txId);
    }

    @GetMapping("/transacoes")
    public Map<String, Object> transacoes() {
        synchronized (relogio) {
            var e = armazenamento.estado();
            Map<String, Object> r = new LinkedHashMap<>();
            // Contas com saldo e reservado: permite conferir o invariante (soma dos saldos) e reservas presas.
            r.put("contas", e.contas.values().stream().map(c -> {
                Map<String, Object> v = new LinkedHashMap<>();
                v.put("id", c.getId()); v.put("saldo", c.getSaldo()); v.put("reservado", saldo.reservado(c.getId()));
                return v;
            }).toList());
            r.put("coordenacoes", e.coordenacoes.values());
            r.put("participacoes", e.participacoes.values());
            r.put("reservas", e.reservas);
            r.put("vetor", relogio.valorAtual());
            return r;
        }
    }
}
