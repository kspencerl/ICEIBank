package com.iceibank.agencia.services;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.iceibank.agencia.config.AgenciaConfig;
import com.iceibank.agencia.persistence.ArmazenamentoService;
import com.iceibank.agencia.persistence.EstadoDuravel.Coordenacao;
import com.iceibank.agencia.routing.AppRouting;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class CoordenadorTest {
    @TempDir Path pasta;
    ArmazenamentoService armazenamento;
    ClienteInterno cliente;
    Coordenador coordenador;

    @BeforeEach void preparar() {
        armazenamento = new ArmazenamentoService(new ObjectMapper(), pasta.resolve("estado.json").toString());
        armazenamento.carregar();
        cliente = mock(ClienteInterno.class);
        var roteamento = mock(AppRouting.class);
        when(roteamento.obterAgenciaResponsavel(anyInt())).thenAnswer(i -> new AgenciaConfig((int) i.getArgument(0) % 3, "x"));
        coordenador = new Coordenador(2, armazenamento, new RelogioVetorial(2, 3), mock(EventLogService.class),
                cliente, roteamento, new Falhas("", 2, pasta.toString()), null, 2000, 3000);
    }

    private static ClienteInterno.Resposta ok(Map<String, Object> corpo) { return new ClienteInterno.Resposta(200, corpo); }

    @Test void commitSoQuandoTodosVotamSim() throws Exception {
        when(cliente.post(anyInt(), eq("/2pc/preparar"), any(), any())).thenReturn(ok(Map.of("voto", "SIM", "vetorEnvio", List.of(0, 0, 0))));
        when(cliente.post(anyInt(), eq("/2pc/decidir"), any(), any())).thenReturn(ok(Map.of("ok", true)));
        var r = coordenador.coordenar(0, 1, 100);
        assertEquals("COMMIT", r.get("resultado"));
        Coordenacao c = armazenamento.estado().coordenacoes.get((String) r.get("txId"));
        assertEquals(Coordenador.CONCLUIDA, c.estado);
    }

    @Test void timeoutContaComoNaoEDecideAbort() throws Exception {
        when(cliente.post(eq(0), eq("/2pc/preparar"), any(), any())).thenReturn(ok(Map.of("voto", "SIM")));
        when(cliente.post(eq(1), eq("/2pc/preparar"), any(), any())).thenThrow(new IOException("timeout"));
        when(cliente.post(anyInt(), eq("/2pc/decidir"), any(), any())).thenReturn(ok(Map.of("ok", true)));
        var r = coordenador.coordenar(0, 1, 100);
        assertEquals("ABORT", r.get("resultado"));
        assertEquals(List.of("Agência 1 não respondeu a tempo."), r.get("motivos"));
    }

    @Test void decisaoFicaPendenteAteParticipanteConfirmar() throws Exception {
        when(cliente.post(anyInt(), eq("/2pc/preparar"), any(), any())).thenReturn(ok(Map.of("voto", "SIM")));
        when(cliente.post(eq(1), eq("/2pc/decidir"), any(), any())).thenThrow(new IOException("fora do ar"))
                .thenReturn(ok(Map.of("ok", true)));
        when(cliente.post(eq(0), eq("/2pc/decidir"), any(), any())).thenReturn(ok(Map.of("ok", true)));
        var r = coordenador.coordenar(0, 1, 100);
        assertEquals(List.of(1), r.get("pendentesDeConfirmacao"));
        coordenador.reentregarPendentes();
        assertEquals(Coordenador.CONCLUIDA, armazenamento.estado().coordenacoes.get((String) r.get("txId")).estado);
    }

    @Test void abortoPresumidoNaRecuperacaoEStatusDeTransacaoDesconhecida() {
        var c = new Coordenacao();
        c.txId = "t-perdida"; c.estado = Coordenador.PREPARANDO;
        armazenamento.estado().coordenacoes.put(c.txId, c);
        coordenador.recuperar();
        assertEquals("ABORT", coordenador.statusDe("t-perdida").get("decisao"));
        assertEquals("ABORT", coordenador.statusDe("nunca-vista").get("decisao"));
    }
}
