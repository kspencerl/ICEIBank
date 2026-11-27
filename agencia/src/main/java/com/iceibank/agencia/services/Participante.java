package com.iceibank.agencia.services;

import com.iceibank.agencia.model.Conta;
import com.iceibank.agencia.persistence.ArmazenamentoService;
import com.iceibank.agencia.persistence.EstadoDuravel;
import com.iceibank.agencia.persistence.EstadoDuravel.Operacao;
import com.iceibank.agencia.persistence.EstadoDuravel.Participacao;
import com.iceibank.agencia.persistence.EstadoDuravel.Reserva;
import jakarta.annotation.PreDestroy;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.time.Duration;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

/**
 * Papel de PARTICIPANTE no 2PC: cada agência envolvida na transferência (a do débito e a
 * do crédito) responde a "preparar" e "decidir".
 *
 * Concorrência: preparar, decidir e o salvar() rodam sob o mesmo lock global usado pelos
 * controllers de conta (o relógio vetorial). Assim um saque não consegue gastar um valor
 * que está sendo reservado ao mesmo tempo. Nenhuma chamada HTTP é feita segurando o lock.
 */
@Service
public class Participante {
    public static final String PREPARADO = "PREPARADO";
    public static final String ABORTADO = "ABORTADO";
    public static final String COMMITADO = "COMMITADO";

    private final ArmazenamentoService armazenamento;
    private final RelogioVetorial relogio;
    private final EventLogService registro;
    private final SaldoService saldo;
    private final ClienteInterno cliente;
    private final Falhas falhas;
    private final Duration timeout;
    private final long intervaloResolucaoMs;
    private final Set<String> avisouBloqueio = new HashSet<>();
    private final ScheduledExecutorService agendador = Executors.newSingleThreadScheduledExecutor();

    public Participante(ArmazenamentoService armazenamento, RelogioVetorial relogio, EventLogService registro,
                        SaldoService saldo, ClienteInterno cliente, Falhas falhas,
                        @Value("${twopc.timeout-ms:2000}") long timeoutMs,
                        @Value("${twopc.intervalo-resolucao-ms:3000}") long intervaloResolucaoMs) {
        this.armazenamento = armazenamento; this.relogio = relogio; this.registro = registro;
        this.saldo = saldo; this.cliente = cliente; this.falhas = falhas;
        this.timeout = Duration.ofMillis(timeoutMs);
        this.intervaloResolucaoMs = intervaloResolucaoMs;
    }

    private EstadoDuravel estado() { return armazenamento.estado(); }

    /**
     * FASE 1: o participante vota. Só vota SIM se tem certeza de que conseguirá aplicar a
     * operação quando o coordenador mandar. E, ao votar SIM, ele se COMPROMETE: grava a
     * promessa em disco ANTES de responder.
     */
    public Map<String, Object> preparar(String txId, Operacao operacao, int coordenador, int[] vetorEnvio) {
        synchronized (relogio) {
            if (vetorEnvio != null) relogio.aoReceber(vetorEnvio);

            // A chave inclui o tipo porque, numa transferência entre contas da MESMA agência,
            // ela participa duas vezes da mesma transação (débito e crédito).
            String chave = txId + ":" + operacao.tipo;
            Participacao existente = estado().participacoes.get(chave);
            if (existente != null) {
                // idempotência: o coordenador pode repetir a pergunta
                return voto(ABORTADO.equals(existente.estado) ? "NAO" : "SIM", existente.motivo);
            }

            Conta conta = estado().contas.get(operacao.idConta);
            String motivo = null;
            if (conta == null) {
                motivo = "Conta " + operacao.idConta + " não encontrada nesta agência.";
            } else if ("DEBITO".equals(operacao.tipo) && saldo.disponivel(conta.getId(), conta.getSaldo()) < operacao.valor) {
                motivo = "Saldo insuficiente na conta " + operacao.idConta + ".";
            }

            if (motivo != null) {
                estado().participacoes.put(chave, new Participacao(txId, coordenador, operacao, ABORTADO, motivo));
                armazenamento.salvar();
                registro.registrarEvento(relogio.eventoLocal(), "2PC_VOTO_NAO", detalhes(txId, operacao, "motivo", motivo));
                return voto("NAO", motivo);
            }

            if ("DEBITO".equals(operacao.tipo)) {
                estado().reservas.put(chave, new Reserva(operacao.idConta, operacao.valor)); // o dinheiro fica "travado"
            }
            estado().participacoes.put(chave, new Participacao(txId, coordenador, operacao, PREPARADO, null));
            armazenamento.salvar(); // promessa durável ANTES de responder SIM
            registro.registrarEvento(relogio.eventoLocal(), "2PC_VOTO_SIM", detalhes(txId, operacao));
            falhas.falhar("participante-apos-votar"); // caiu depois de se comprometer, antes de responder
            return voto("SIM", null);
        }
    }

    /**
     * FASE 2: o coordenador comunica a decisão final. Aplica (ou descarta) a operação
     * preparada. Idempotente: receber a mesma decisão duas vezes é seguro.
     */
    public Map<String, Object> decidir(String txId, String decisao, int[] vetorEnvio) {
        synchronized (relogio) {
            if (vetorEnvio != null) relogio.aoReceber(vetorEnvio);

            List<Map.Entry<String, Participacao>> minhas = estado().participacoes.entrySet().stream()
                    .filter(e -> e.getValue().txId.equals(txId)).toList();
            if (minhas.isEmpty()) {
                // Nunca votei: um ABORT é inofensivo; um COMMIT seria um erro do coordenador.
                if ("ABORT".equals(decisao)) return resposta(Map.of("ok", true));
                return Map.of("erro", "Transação desconhecida por este participante.");
            }

            if (minhas.stream().anyMatch(e -> PREPARADO.equals(e.getValue().estado))) {
                falhas.falhar("participante-antes-de-aplicar"); // caiu com a decisão em mãos, sem aplicá-la
            }
            for (Map.Entry<String, Participacao> e : minhas) {
                Participacao p = e.getValue();
                if (!PREPARADO.equals(p.estado)) continue; // já aplicada (ou votou NÃO): nada a fazer
                Conta conta = estado().contas.get(p.operacao.idConta);
                boolean debito = "DEBITO".equals(p.operacao.tipo);
                if ("COMMIT".equals(decisao)) {
                    conta.setSaldo(debito ? conta.getSaldo() - p.operacao.valor : conta.getSaldo() + p.operacao.valor);
                    p.estado = COMMITADO;
                } else {
                    p.estado = ABORTADO;
                }
                if (debito) estado().reservas.remove(e.getKey()); // a reserva vira débito (COMMIT) ou é liberada (ABORT)
                registro.registrarEvento(relogio.eventoLocal(), "2PC_" + decisao + "_APLICADO",
                        detalhes(txId, p.operacao, "novoSaldo", conta.getSaldo()));
            }
            armazenamento.salvar(); // saldo, reserva e estado da transação mudam juntos, de forma atômica
            return resposta(Map.of("ok", true));
        }
    }

    /**
     * Se este participante votou SIM e nunca recebeu a decisão (o coordenador caiu, a rede
     * falhou...), ele está "em dúvida": não pode decidir sozinho. Só resta perguntar ao
     * coordenador, repetidamente, até conseguir resposta.
     */
    public synchronized void resolverEmDuvida() {
        List<Participacao> emDuvida;
        synchronized (relogio) {
            emDuvida = estado().participacoes.values().stream().filter(p -> PREPARADO.equals(p.estado)).toList();
        }
        for (Participacao p : emDuvida) {
            try {
                var r = cliente.get(p.coordenador, "/2pc/status/" + p.txId, timeout);
                Object decisao = r.corpo().get("decisao");
                if (r.sucesso() && ("COMMIT".equals(decisao) || "ABORT".equals(decisao))) {
                    synchronized (relogio) {
                        registro.registrarEvento(relogio.eventoLocal(), "2PC_RESOLVIDA_POR_CONSULTA",
                                Map.of("txId", p.txId, "decisao", decisao));
                    }
                    decidir(p.txId, (String) decisao, null);
                    avisouBloqueio.remove(p.txId);
                }
            } catch (IOException | RuntimeException erro) {
                if (avisouBloqueio.add(p.txId)) {
                    synchronized (relogio) {
                        registro.registrarEvento(relogio.eventoLocal(), "2PC_BLOQUEADA_AGUARDANDO_COORDENADOR",
                                Map.of("txId", p.txId, "coordenador", p.coordenador));
                    }
                }
            }
        }
    }

    @EventListener(ApplicationReadyEvent.class)
    public void iniciarResolucao() {
        agendador.scheduleWithFixedDelay(this::resolverComSeguranca, 0, intervaloResolucaoMs, TimeUnit.MILLISECONDS);
    }

    private void resolverComSeguranca() {
        try { resolverEmDuvida(); } catch (RuntimeException e) { System.err.println("Resolução de dúvida falhou: " + e); }
    }

    @PreDestroy public void parar() { agendador.shutdownNow(); }

    private Map<String, Object> voto(String voto, String motivo) {
        Map<String, Object> r = new LinkedHashMap<>();
        r.put("voto", voto);
        if (motivo != null) r.put("motivo", motivo);
        return resposta(r);
    }

    private Map<String, Object> resposta(Map<String, Object> corpo) {
        Map<String, Object> r = new LinkedHashMap<>(corpo);
        r.put("vetorEnvio", relogio.aoEnviar());
        return r;
    }

    private static Map<String, Object> detalhes(String txId, Operacao op, Object... extras) {
        Map<String, Object> d = new LinkedHashMap<>();
        d.put("txId", txId);
        d.put("tipo", op.tipo);
        d.put("idConta", op.idConta);
        d.put("valor", op.valor);
        for (int i = 0; i + 1 < extras.length; i += 2) d.put((String) extras[i], extras[i + 1]);
        return d;
    }
}
