package com.iceibank.agencia.controllers;

import com.iceibank.agencia.model.TransacaoRequest;
import com.iceibank.agencia.model.TransferenciaRequest;
import com.iceibank.agencia.services.CompararVetores;
import com.iceibank.agencia.services.ContaRepository;
import com.iceibank.agencia.services.EventLogService;
import com.iceibank.agencia.services.RelogioVetorial;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.Map;
import java.util.Objects;

@RestController
@RequiredArgsConstructor
public class SincronizacaoController {
    public record Operacao(String operacaoId, String tipo, Double valor, Integer idDestino, int[] vetorConhecido) {}
    private record Processada(int idConta, Operacao operacao, Object resultado) {}

    private final RelogioVetorial relogio;
    private final ContaRepository repositorio;
    private final ContaController contas;
    private final TransferenciaController transferencias;
    private final EventLogService registro;
    private final Map<String, Processada> processadas = new HashMap<>();

    @PostMapping("/contas/{id}/sincronizar")
    public ResponseEntity<?> sincronizar(@PathVariable int id, @RequestBody Operacao op) {
        synchronized (relogio) {
            ResponseEntity<?> recusa = verificar(id, op);
            if (recusa != null) return recusa;
            if (!"TRANSFERENCIA".equals(op.tipo())) return concluir(id, op, aplicar(id, op));
        }
        // Sprint 4: a transferência passa pelo 2PC, em que a líder chama as agências por HTTP
        // (inclusive esta). Por isso ela roda FORA do lock global, senão a agência travaria
        // esperando por si mesma.
        ResponseEntity<?> resposta = aplicar(id, op);
        synchronized (relogio) {
            return concluir(id, op, resposta);
        }
    }

    private ResponseEntity<?> verificar(int id, Operacao op) {
        if (op.operacaoId() == null || op.operacaoId().isBlank()) {
            return ResponseEntity.badRequest().body(Map.of("erro", "operacaoId obrigatório."));
        }
        Processada anterior = processadas.get(op.operacaoId());
        if (anterior != null) {
            return mesmaOperacao(anterior, id, op)
                    ? ResponseEntity.ok(anterior.resultado())
                    : ResponseEntity.status(409).body(Map.of("erro", "Identificador reutilizado com outros dados."));
        }
        if (repositorio.buscar(id) == null) {
            return ResponseEntity.status(404).body(Map.of("erro", "Conta não encontrada nesta agência."));
        }
        if (!CompararVetores.iguais(op.vetorConhecido(), relogio.valorAtual())) {
            return ResponseEntity.status(409).body(Map.of(
                    "erro", "Conflito: o estado da agência mudou. Revise a operação.",
                    "vetorAtual", relogio.valorAtual(), "contaAtual", contas.consultarSaldo(id).getBody()));
        }
        return null;
    }

    private ResponseEntity<?> concluir(int id, Operacao op, ResponseEntity<?> resposta) {
        if (!resposta.getStatusCode().is2xxSuccessful()) return resposta;
        registro.registrarEvento(relogio.eventoLocal(), "SINCRONIZACAO_OFFLINE",
                Map.of("id", id, "tipo", op.tipo(), "valor", op.valor(), "operacaoId", op.operacaoId()));
        Object resultado = Map.of("operacaoId", op.operacaoId(), "vetorAtual", relogio.valorAtual(),
                "contaAtual", contas.consultarSaldo(id).getBody(), "resultado", resposta.getBody());
        processadas.put(op.operacaoId(), new Processada(id, op, resultado));
        return ResponseEntity.ok(resultado);
    }

    private ResponseEntity<?> aplicar(int id, Operacao op) {
        if (op.tipo() == null) return ResponseEntity.badRequest().body(Map.of("erro", "Tipo obrigatório."));
        return switch (op.tipo()) {
            case "DEPOSITO" -> contas.depositar(id, new TransacaoRequest(op.valor()));
            case "SAQUE" -> contas.sacar(id, new TransacaoRequest(op.valor()));
            case "TRANSFERENCIA" -> op.idDestino() == null || op.idDestino() < 0
                    ? ResponseEntity.badRequest().body(Map.of("erro", "Destino inválido."))
                    : transferencias.transferir(new TransferenciaRequest(id, op.idDestino(), op.valor()));
            default -> ResponseEntity.badRequest().body(Map.of("erro", "Tipo não suportado."));
        };
    }

    private boolean mesmaOperacao(Processada anterior, int id, Operacao op) {
        Operacao original = anterior.operacao();
        return anterior.idConta() == id && Objects.equals(original.tipo(), op.tipo())
                && Objects.equals(original.valor(), op.valor()) && Objects.equals(original.idDestino(), op.idDestino());
    }
}
