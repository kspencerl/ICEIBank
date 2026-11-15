package com.iceibank.agencia.services;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import java.io.IOException;
import java.net.http.*;
import java.util.concurrent.TimeUnit;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class BullyServiceTest {
    private static final String URLS = "http://localhost:4000,http://localhost:4001,http://localhost:4002";

    @Test void maiorIdVenceEAnunciaATodosComVetor() throws Exception {
        var log = mock(EventLogService.class);
        var http = mock(HttpClient.class);
        var resposta = mock(HttpResponse.class);
        when(resposta.statusCode()).thenReturn(200);
        when(http.send(any(), any())).thenReturn(resposta);
        var relogio = new RelogioVetorial(2, 3);
        var bully = new BullyService(2, URLS, 1000, 3000, relogio, log, new ObjectMapper(), http);
        try {
            bully.iniciarEleicao().get(10, TimeUnit.SECONDS);
            assertEquals(2, bully.obterLiderAtual());
            verify(log).registrarEvento(any(), eq("TORNOU_LIDER"), any());
            verify(http, times(2)).send(argThat((HttpRequest req) ->
                    req.uri().getPath().equals("/bully/coordenador") && req.bodyPublisher().isPresent()
                    && req.headers().firstValue("Content-Type").orElse("").equals("application/json")), any());
            assertArrayEquals(new int[]{0, 0, 4}, relogio.valorAtual());
        } finally { bully.parar(); }
    }

    @Test void respostaSuperiorFazCandidatoEsperarCoordenador() throws Exception {
        var log = mock(EventLogService.class);
        var http = mock(HttpClient.class);
        var resposta = mock(HttpResponse.class);
        when(resposta.statusCode()).thenReturn(200);
        when(http.send(any(), any())).thenReturn(resposta);
        var relogio = new RelogioVetorial(0, 3);
        var bully = new BullyService(0, URLS, 1000, 3000, relogio, log, new ObjectMapper(), http);
        try {
            bully.iniciarEleicao().get(10, TimeUnit.SECONDS);
            assertNull(bully.obterLiderAtual());
            verify(log, never()).registrarEvento(any(), eq("TORNOU_LIDER"), any());
            verify(http, times(2)).send(argThat((HttpRequest req) -> req.uri().getPath().equals("/bully/eleicao")), any());
            bully.receberCoordenador(2, new int[]{0, 0, 5});
            assertEquals(2, bully.obterLiderAtual());
            assertArrayEquals(new int[]{4, 0, 5}, relogio.valorAtual());
        } finally { bully.parar(); }
    }

    @Test void semRespostaDeSuperioresCandidatoVence() throws Exception {
        var http = mock(HttpClient.class);
        when(http.send(any(), any())).thenThrow(new IOException("fora do ar"));
        var bully = new BullyService(1, URLS, 1000, 3000, new RelogioVetorial(1, 3),
                mock(EventLogService.class), new ObjectMapper(), http);
        try {
            bully.iniciarEleicao().get(10, TimeUnit.SECONDS);
            assertEquals(1, bully.obterLiderAtual());
        } finally { bully.parar(); }
    }

    @Test void mensagemInvalidaNaoAvancaRelogio() {
        var relogio = new RelogioVetorial(1, 3);
        var bully = new BullyService(1, URLS, 1000, 3000, relogio, mock(EventLogService.class),
                new ObjectMapper(), mock(HttpClient.class));
        try {
            assertThrows(IllegalArgumentException.class, () -> bully.receberEleicao(2, new int[]{0,0,0}));
            assertThrows(IllegalArgumentException.class, () -> bully.receberEleicao(0, new int[]{1,0}));
            assertThrows(IllegalArgumentException.class, () -> bully.receberCoordenador(9, new int[]{0,0,0}));
            assertArrayEquals(new int[]{0,0,0}, relogio.valorAtual());
        } finally { bully.parar(); }
    }
    @Test void heartbeatComLiderAtivaNaoIniciaEleicaoNemAvancaVetor() throws Exception {
        var log = mock(EventLogService.class);
        var http = mock(HttpClient.class);
        var resposta = mock(HttpResponse.class);
        when(resposta.statusCode()).thenReturn(200);
        when(http.send(any(), any())).thenReturn(resposta);
        var relogio = new RelogioVetorial(0, 3);
        var bully = new BullyService(0, URLS, 1000, 3000, relogio, log, new ObjectMapper(), http);
        try {
            bully.receberCoordenador(2, new int[]{0,0,1});
            int[] antes = relogio.valorAtual();
            clearInvocations(log, http);
            bully.verificarLider();
            assertEquals(2, bully.obterLiderAtual());
            assertArrayEquals(antes, relogio.valorAtual());
            verifyNoInteractions(log);
            verify(http).send(argThat((HttpRequest req) ->
                    req.method().equals("GET") && req.uri().toString().equals("http://localhost:4002/bully/lider")), any());
        } finally { bully.parar(); }
    }

    @Test void heartbeatComLiderForaDoArRegistraFalhaEElegeSobrevivente() throws Exception {
        var log = mock(EventLogService.class);
        var http = mock(HttpClient.class);
        when(http.send(any(), any())).thenThrow(new IOException("fora do ar"));
        var bully = new BullyService(1, URLS, 1000, 3000, new RelogioVetorial(1, 3), log, new ObjectMapper(), http);
        try {
            bully.receberCoordenador(2, new int[]{0,0,1});
            bully.verificarLider();
            verify(log).registrarEvento(any(), eq("LIDER_NAO_RESPONDEU"), eq(java.util.Map.of("liderAtual",2,"agencia",1)));
            // Espera o estado em vez de usar verify(timeout): a eleição roda em
            // outra thread e o polling do Mockito não deve disputar o mock.
            long limite = System.currentTimeMillis() + 10_000;
            while (!Integer.valueOf(1).equals(bully.obterLiderAtual())
                    && System.currentTimeMillis() < limite) {
                Thread.sleep(20);
            }
            assertEquals(1, bully.obterLiderAtual(), "Eleição não concluiu dentro de 10 s");
            verify(log).registrarEvento(any(), eq("TORNOU_LIDER"), any());
            assertEquals(1, bully.obterLiderAtual());
        } finally { bully.parar(); }
    }

    @Test void liderNaoConsultaASiMesmaNoHeartbeat() throws Exception {
        var http = mock(HttpClient.class);
        var bully = new BullyService(2, URLS, 1000, 3000, new RelogioVetorial(2, 3),
                mock(EventLogService.class), new ObjectMapper(), http);
        try {
            bully.receberCoordenador(2, new int[]{0,0,1});
            bully.verificarLider();
            verifyNoInteractions(http);
        } finally { bully.parar(); }
    }

    @Test void historicoRegistraSomenteMudancasDeLiderEMaisRecentePrimeiro() {
        var bully = new BullyService(0, URLS, 1000, 3000, new RelogioVetorial(0, 3),
                mock(EventLogService.class), new ObjectMapper(), mock(HttpClient.class));
        try {
            bully.receberCoordenador(2, new int[]{0, 0, 1});
            bully.receberCoordenador(2, new int[]{0, 0, 2});
            bully.receberCoordenador(1, new int[]{0, 0, 3});

            var historico = bully.obterHistoricoLideres();
            assertEquals(2, historico.size());
            assertEquals(1, historico.get(0).liderId());
            assertEquals(2, historico.get(1).liderId());
            assertNotNull(historico.get(0).ocorreuEm());
        } finally { bully.parar(); }
    }

}
