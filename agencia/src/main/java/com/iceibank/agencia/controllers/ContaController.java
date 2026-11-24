package com.iceibank.agencia.controllers;

import com.iceibank.agencia.model.Conta;
import com.iceibank.agencia.model.CriarContaRequest;
import com.iceibank.agencia.model.TransacaoRequest;
import com.iceibank.agencia.routing.AppRouting;
import com.iceibank.agencia.services.EventLogService;
import com.iceibank.agencia.services.RelogioVetorial;
import com.iceibank.agencia.services.ContaRepository;
import com.iceibank.agencia.services.ValidacaoFinanceira;
import com.iceibank.agencia.services.SaldoService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.LinkedHashMap;
import java.util.Map;

@RestController
@RequestMapping("/contas")
public class ContaController {

    @Value("${agencia.id:0}")
    private int idAgenciaLocal;

    private final AppRouting appRouting;
    private final RelogioVetorial relogio;
    private final EventLogService registro;
    private final ContaRepository contas;
    private final ValidacaoFinanceira validacaoFinanceira;
    private final SaldoService saldo;

    @Autowired
    public ContaController(AppRouting appRouting, RelogioVetorial relogio, EventLogService registro,
                           ContaRepository contas, ValidacaoFinanceira validacaoFinanceira, SaldoService saldo) {
        this.appRouting = appRouting; this.relogio = relogio; this.registro = registro;
        this.contas = contas; this.validacaoFinanceira = validacaoFinanceira; this.saldo = saldo;
    }
    /** Construtor de compatibilidade dos testes unitarios anteriores ao Sprint 4. */
    public ContaController(AppRouting appRouting, RelogioVetorial relogio, EventLogService registro,
                           ContaRepository contas, ValidacaoFinanceira validacaoFinanceira) {
        this(appRouting, relogio, registro, contas, validacaoFinanceira, null);
    }

    private double reservado(Conta conta) {
        return saldo == null ? 0.0 : saldo.reservado(conta.getId());
    }

    private double disponivel(Conta conta) {
        return conta.getSaldo() - reservado(conta);
    }

    /** Visão pública da conta: saldo, quanto está reservado pelo 2PC e quanto pode ser gasto. */
    Map<String, Object> visao(Conta conta) {
        Map<String, Object> v = new LinkedHashMap<>();
        v.put("id", conta.getId());
        v.put("nomeAluno", conta.getNomeAluno());
        v.put("saldo", conta.getSaldo());
        v.put("reservado", reservado(conta));
        v.put("disponivel", disponivel(conta));
        v.put("vetorAtual", relogio.valorAtual());
        return v;
    }

    @PostMapping
    public ResponseEntity<?> criarConta(@RequestBody CriarContaRequest req) {
        synchronized (relogio) {
            if (appRouting.obterAgenciaResponsavel(req.id()).id() != idAgenciaLocal) {
                return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                        .body(Map.of("erro", "Conta " + req.id() + " não pertence a esta agência."));
            }
            if (contas.existe(req.id())) {
                return ResponseEntity.status(HttpStatus.CONFLICT)
                        .body(Map.of("erro", "Conta já existe."));
            }
            if (!validacaoFinanceira.saldoInicialValido(req.saldoInicial())) {
                return ResponseEntity.badRequest()
                    .body(Map.of("erro", "O saldo inicial deve ser um valor finito e não negativo."));
            }

            int[] ts = relogio.eventoLocal();
            double saldoInicial = req.saldoInicial() != null ? req.saldoInicial() : 0.0;
            Conta novaConta = new Conta(req.id(), req.nomeAluno(), saldoInicial);

            contas.salvar(novaConta);

            registro.registrarEvento(ts, "CRIAR_CONTA", Map.of(
                "id", req.id(),
                "nomeAluno", req.nomeAluno(),
                "saldoInicial", saldoInicial));

            return ResponseEntity.status(HttpStatus.CREATED).body(novaConta);
        }
    }

    @GetMapping("/{id}")
    public ResponseEntity<?> consultarSaldo(@PathVariable int id) {
        synchronized (relogio) {
            Conta conta = contas.buscar(id);
            if (conta == null) {
                return ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(Map.of("erro", "Conta não encontrada nesta agência."));
            }
            return ResponseEntity.ok(visao(conta));
        }
    }

    @PostMapping("/{id}/depositar")
    public ResponseEntity<?> depositar(@PathVariable int id, @RequestBody TransacaoRequest req) {
        synchronized (relogio) {
            Conta conta = contas.buscar(id);
            if (conta == null) {
                return ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(Map.of("erro", "Conta não encontrada nesta agência."));
            }
            if (!validacaoFinanceira.valorPositivo(req.valor())) {
                return ResponseEntity.badRequest()
                    .body(Map.of("erro", "O valor deve ser positivo e finito."));
            }

            int[] ts = relogio.eventoLocal();
            conta.setSaldo(conta.getSaldo() + req.valor());
            contas.persistir();

            registro.registrarEvento(ts, "DEPOSITO", Map.of(
                "id", id,
                "valor", req.valor(),
                "novoSaldo", conta.getSaldo()));

            return ResponseEntity.ok(visao(conta));
        }
    }

    @PostMapping("/{id}/sacar")
    public ResponseEntity<?> sacar(@PathVariable int id, @RequestBody TransacaoRequest req) {
        synchronized (relogio) {
            Conta conta = contas.buscar(id);
            if (conta == null) {
                return ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(Map.of("erro", "Conta não encontrada nesta agência."));
            }
            if (!validacaoFinanceira.valorPositivo(req.valor())) {
                return ResponseEntity.badRequest()
                    .body(Map.of("erro", "O valor deve ser positivo e finito."));
            }
            // O saque respeita o saldo disponível: valores reservados por transações 2PC
            // ainda em andamento (ou "em dúvida") não podem ser gastos.
            if (disponivel(conta) < req.valor()) {
                return ResponseEntity.status(HttpStatus.UNPROCESSABLE_CONTENT)
                        .body(Map.of("erro", "Saldo insuficiente."));
            }

            int[] ts = relogio.eventoLocal();
            conta.setSaldo(conta.getSaldo() - req.valor());
            contas.persistir();

            registro.registrarEvento(ts, "SAQUE", Map.of(
                "id", id,
                "valor", req.valor(),
                "novoSaldo", conta.getSaldo()));

            return ResponseEntity.ok(visao(conta));
        }
    }
}
