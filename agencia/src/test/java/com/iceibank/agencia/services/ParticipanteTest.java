package com.iceibank.agencia.services;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.iceibank.agencia.model.Conta;
import com.iceibank.agencia.persistence.ArmazenamentoService;
import com.iceibank.agencia.persistence.EstadoDuravel.Operacao;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;

class ParticipanteTest {
    @TempDir Path pasta;
    ArmazenamentoService armazenamento;
    SaldoService saldo;
    Participante participante;

    @BeforeEach void preparar() {
        armazenamento = new ArmazenamentoService(new ObjectMapper(), pasta.resolve("estado.json").toString());
        armazenamento.carregar();
        armazenamento.estado().contas.put(0, new Conta(0, "Ana", 1000));
        saldo = new SaldoService(armazenamento);
        participante = new Participante(armazenamento, new RelogioVetorial(0, 3), mock(EventLogService.class), saldo,
                mock(ClienteInterno.class), new Falhas("", 0, pasta.toString()), 2000, 3000);
    }

    @Test void votoSimReservaECommitIdempotenteDebitaUmaVez() {
        var op = new Operacao("DEBITO", 0, 100);
        assertEquals("SIM", participante.preparar("t1", op, 2, null).get("voto"));
        assertEquals("SIM", participante.preparar("t1", op, 2, null).get("voto")); // pergunta repetida
        assertEquals(100, saldo.reservado(0));
        assertEquals(900, saldo.disponivel(0, 1000));

        participante.decidir("t1", "COMMIT", null);
        participante.decidir("t1", "COMMIT", null); // decisão repetida
        assertEquals(900, armazenamento.estado().contas.get(0).getSaldo());
        assertEquals(0, saldo.reservado(0));
    }

    @Test void abortLiberaReservaSemMudarSaldo() {
        participante.preparar("t2", new Operacao("DEBITO", 0, 300), 2, null);
        participante.decidir("t2", "ABORT", null);
        assertEquals(1000, armazenamento.estado().contas.get(0).getSaldo());
        assertEquals(0, saldo.reservado(0));
    }

    @Test void reservaImpedeSegundoDebitoAcimaDoDisponivel() {
        assertEquals("SIM", participante.preparar("t3", new Operacao("DEBITO", 0, 700), 2, null).get("voto"));
        var segundo = participante.preparar("t4", new Operacao("DEBITO", 0, 700), 2, null);
        assertEquals("NAO", segundo.get("voto"));
        assertEquals(700, saldo.reservado(0));
    }

    @Test void contaInexistenteVotaNaoECommitDesconhecidoEhErro() {
        assertEquals("NAO", participante.preparar("t5", new Operacao("CREDITO", 99, 10), 2, null).get("voto"));
        assertTrue(participante.decidir("nunca-vista", "COMMIT", null).containsKey("erro"));
        assertEquals(true, participante.decidir("nunca-vista", "ABORT", null).get("ok"));
    }

    @Test void promessaSobreviveAoReinicio() {
        participante.preparar("t6", new Operacao("DEBITO", 0, 50), 2, null);
        var reiniciado = new ArmazenamentoService(new ObjectMapper(), pasta.resolve("estado.json").toString());
        reiniciado.carregar();
        assertEquals("PREPARADO", reiniciado.estado().participacoes.get("t6:DEBITO").estado);
        assertEquals(50, reiniciado.estado().reservas.get("t6:DEBITO").valor);
    }
}
