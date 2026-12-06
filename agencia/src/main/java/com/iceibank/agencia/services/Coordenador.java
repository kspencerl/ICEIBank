package com.iceibank.agencia.services;

import com.iceibank.agencia.persistence.ArmazenamentoService;
import com.iceibank.agencia.persistence.EstadoDuravel;
import com.iceibank.agencia.persistence.EstadoDuravel.Coordenacao;
import com.iceibank.agencia.persistence.EstadoDuravel.Operacao;
import com.iceibank.agencia.persistence.EstadoDuravel.ParticipanteCoord;
import com.iceibank.agencia.routing.AppRouting;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

/**
 * Papel de COORDENADOR no 2PC: quem conduz a transação. No ICEIBank, é a agência que o
 * Bully elegeu como líder.
 *
 * Concorrência: toda mudança no estado durável acontece sob o lock global (o relógio
 * vetorial), mas NENHUMA chamada HTTP é feita segurando esse lock: a coordenadora pode ser
 * também participante da mesma transação e responder a si própria por HTTP.
 */
@Service
public class Coordenador {
    public static final String PREPARANDO = "PREPARANDO";
    public static final String DECIDIDA = "DECIDIDA";
    public static final String CONCLUIDA = "CONCLUIDA";

    private final int idAgencia;
    private final ArmazenamentoService armazenamento;
    private final RelogioVetorial relogio;
    private final EventLogService registro;
    private final ClienteInterno cliente;
    private final AppRouting roteamento;
    private final Falhas falhas;
    private final EventosNuvem eventosNuvem;
    private final Duration timeout;
    private final long intervaloReentregaMs;
    private final ExecutorService mensagens = Executors.newCachedThreadPool();
    private final ScheduledExecutorService agendador = Executors.newSingleThreadScheduledExecutor();

    public Coordenador(@Value("${agencia.id:0}") int idAgencia, ArmazenamentoService armazenamento,
                       RelogioVetorial relogio, EventLogService registro, ClienteInterno cliente,
                       AppRouting roteamento, Falhas falhas, EventosNuvem eventosNuvem,
                       @Value("${twopc.timeout-ms:2000}") long timeoutMs,
                       @Value("${twopc.intervalo-reentrega-ms:3000}") long intervaloReentregaMs) {
        this.idAgencia = idAgencia; this.armazenamento = armazenamento; this.relogio = relogio;
        this.registro = registro; this.cliente = cliente; this.roteamento = roteamento; this.falhas = falhas;
        this.eventosNuvem = eventosNuvem;
        this.timeout = Duration.ofMillis(timeoutMs);
        this.intervaloReentregaMs = intervaloReentregaMs;
    }

    private EstadoDuravel estado() { return armazenamento.estado(); }

    public Map<String, Object> coordenar(int idOrigem, int idDestino, double valor) {
        Coordenacao coord = new Coordenacao();
        coord.txId = UUID.randomUUID().toString();
        coord.estado = PREPARANDO;
        coord.iniciadaEm = Instant.now().toString();
        coord.participantes.add(new ParticipanteCoord(roteamento.obterAgenciaResponsavel(idOrigem).id(),
                new Operacao("DEBITO", idOrigem, valor)));
        coord.participantes.add(new ParticipanteCoord(roteamento.obterAgenciaResponsavel(idDestino).id(),
                new Operacao("CREDITO", idDestino, valor)));
        synchronized (relogio) {
            estado().coordenacoes.put(coord.txId, coord);
            armazenamento.salvar();
            registro.registrarEvento(relogio.eventoLocal(), "2PC_INICIO", Map.of("txId", coord.txId,
                    "idOrigem", idOrigem, "idDestino", idDestino, "valor", valor));
        }

        // FASE 1: pergunta a todos os participantes se podem se comprometer (em paralelo)
        CompletableFuture.allOf(coord.participantes.stream()
                .map(p -> CompletableFuture.runAsync(() -> pedirVoto(coord, p), mensagens))
                .toArray(CompletableFuture[]::new)).join();
        falhas.falhar("coordenador-antes-de-decidir");

        // DECISÃO: commit só se TODOS votaram SIM; qualquer outra coisa é abort.
        // Gravar a decisão em disco é o ponto sem volta da transação.
        synchronized (relogio) {
            coord.decisao = coord.participantes.stream().allMatch(p -> "SIM".equals(p.voto)) ? "COMMIT" : "ABORT";
            coord.estado = DECIDIDA;
            armazenamento.salvar();
            registro.registrarEvento(relogio.eventoLocal(), "2PC_DECISAO_" + coord.decisao, Map.of("txId", coord.txId));
        }
        falhas.falhar("coordenador-apos-decidir");
        if (eventosNuvem != null) eventosNuvem.publicarDecisao(coord); // notificação opcional, fora do caminho crítico

        // FASE 2: comunica a decisão a todos
        entregarATodos(coord);
        return resumo(coord);
    }

    private void pedirVoto(Coordenacao coord, ParticipanteCoord p) {
        String voto;
        String motivo;
        try {
            int[] vetorEnvio;
            synchronized (relogio) {
                vetorEnvio = relogio.aoEnviar();
                registro.registrarEvento(vetorEnvio, "2PC_PREPARAR_ENVIADO",
                        Map.of("txId", coord.txId, "para", p.agencia, "tipo", p.operacao.tipo, "idConta", p.operacao.idConta));
            }
            Map<String, Object> corpo = new LinkedHashMap<>();
            corpo.put("txId", coord.txId);
            corpo.put("operacao", p.operacao);
            corpo.put("coordenador", idAgencia);
            corpo.put("vetorEnvio", vetorEnvio);
            var r = cliente.post(p.agencia, "/2pc/preparar", corpo, timeout);
            if (!r.sucesso()) throw new java.io.IOException("HTTP " + r.status());
            voto = String.valueOf(r.corpo().get("voto"));
            motivo = (String) r.corpo().get("motivo");
            synchronized (relogio) {
                int[] recebido = ClienteInterno.vetor(r.corpo().get("vetorEnvio"));
                int[] vetor = recebido != null ? relogio.aoReceber(recebido) : relogio.eventoLocal();
                Map<String, Object> d = new LinkedHashMap<>();
                d.put("txId", coord.txId); d.put("de", p.agencia); d.put("voto", voto);
                if (motivo != null) d.put("motivo", motivo);
                registro.registrarEvento(vetor, "2PC_VOTO_RECEBIDO", d);
            }
        } catch (Exception erro) {
            // sem resposta dentro do prazo conta como voto NAO
            voto = "NAO";
            motivo = "Agência " + p.agencia + " não respondeu a tempo.";
            synchronized (relogio) {
                registro.registrarEvento(relogio.eventoLocal(), "2PC_VOTO_TIMEOUT", Map.of("txId", coord.txId, "agencia", p.agencia));
            }
        }
        synchronized (relogio) { p.voto = voto; p.motivo = motivo; }
    }

    private void entregarDecisao(Coordenacao coord, ParticipanteCoord p) {
        synchronized (relogio) { if (p.confirmou) return; }
        try {
            int[] vetorEnvio;
            synchronized (relogio) {
                vetorEnvio = relogio.aoEnviar();
                registro.registrarEvento(vetorEnvio, "2PC_DECISAO_ENVIADA",
                        Map.of("txId", coord.txId, "para", p.agencia, "decisao", coord.decisao));
            }
            var r = cliente.post(p.agencia, "/2pc/decidir",
                    Map.of("txId", coord.txId, "decisao", coord.decisao, "vetorEnvio", vetorEnvio), timeout);
            if (!r.sucesso()) return; // ex.: 409; a reentrega periódica tenta de novo
            synchronized (relogio) {
                int[] recebido = ClienteInterno.vetor(r.corpo().get("vetorEnvio"));
                if (recebido != null) relogio.aoReceber(recebido);
                p.confirmou = true;
            }
        } catch (Exception erro) {
            // participante fora do ar: a reentrega periódica tenta de novo
        }
    }

    private void entregarATodos(Coordenacao coord) {
        List<ParticipanteCoord> pendentes;
        synchronized (relogio) { pendentes = coord.participantes.stream().filter(p -> !p.confirmou).toList(); }
        CompletableFuture.allOf(pendentes.stream()
                .map(p -> CompletableFuture.runAsync(() -> entregarDecisao(coord, p), mensagens))
                .toArray(CompletableFuture[]::new)).join();
        concluirSeTudoConfirmado(coord);
    }

    private void concluirSeTudoConfirmado(Coordenacao coord) {
        synchronized (relogio) {
            if (DECIDIDA.equals(coord.estado) && coord.participantes.stream().allMatch(p -> p.confirmou)) {
                coord.estado = CONCLUIDA;
                armazenamento.salvar();
                registro.registrarEvento(relogio.eventoLocal(), "2PC_CONCLUIDA", Map.of("txId", coord.txId, "decisao", coord.decisao));
            } else if (DECIDIDA.equals(coord.estado)) {
                armazenamento.salvar(); // guarda quem já confirmou
            }
        }
    }

    private Map<String, Object> resumo(Coordenacao coord) {
        synchronized (relogio) {
            Map<String, Object> r = new LinkedHashMap<>();
            r.put("txId", coord.txId);
            r.put("resultado", coord.decisao);
            r.put("coordenador", idAgencia);
            r.put("motivos", coord.participantes.stream().filter(p -> !"SIM".equals(p.voto)).map(p -> p.motivo).toList());
            r.put("pendentesDeConfirmacao", coord.participantes.stream().filter(p -> !p.confirmou).map(p -> p.agencia).toList());
            return r;
        }
    }

    /** Reenvia decisões que algum participante ainda não confirmou. */
    public synchronized void reentregarPendentes() {
        List<Coordenacao> decididas;
        synchronized (relogio) {
            decididas = estado().coordenacoes.values().stream().filter(c -> DECIDIDA.equals(c.estado)).toList();
        }
        decididas.forEach(this::entregarATodos);
    }

    /**
     * Chamado UMA vez, ao subir, antes de aceitar requisições. Transações que estavam na
     * fase 1 quando a agência caiu nunca chegaram a uma decisão: por segurança, são
     * abortadas ("aborto presumido").
     */
    @PostConstruct
    public void recuperar() {
        synchronized (relogio) {
            boolean mudou = false;
            for (Coordenacao coord : estado().coordenacoes.values()) {
                if (PREPARANDO.equals(coord.estado)) {
                    coord.decisao = "ABORT";
                    coord.estado = DECIDIDA;
                    mudou = true;
                    registro.registrarEvento(relogio.eventoLocal(), "2PC_ABORTO_PRESUMIDO", Map.of("txId", coord.txId));
                }
            }
            if (mudou) armazenamento.salvar();
        }
    }

    /** Resposta à pergunta de um participante em dúvida: "qual foi a decisão?" */
    public Map<String, Object> statusDe(String txId) {
        synchronized (relogio) {
            Coordenacao coord = estado().coordenacoes.get(txId);
            if (coord == null) return Map.of("decisao", "ABORT", "observacao", "transação desconhecida (aborto presumido)");
            if (coord.decisao != null) return Map.of("decisao", coord.decisao, "estado", coord.estado);
            return Map.of("decisao", "EM_ANDAMENTO");
        }
    }

    @EventListener(ApplicationReadyEvent.class)
    public void iniciarReentrega() {
        agendador.scheduleWithFixedDelay(() -> {
            try { reentregarPendentes(); } catch (RuntimeException e) { System.err.println("Reentrega falhou: " + e); }
        }, intervaloReentregaMs, intervaloReentregaMs, TimeUnit.MILLISECONDS);
    }

    @PreDestroy public void parar() { agendador.shutdownNow(); mensagens.shutdownNow(); }
}
