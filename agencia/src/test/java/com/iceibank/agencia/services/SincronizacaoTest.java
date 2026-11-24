package com.iceibank.agencia.services;

import com.iceibank.agencia.controllers.*;
import com.iceibank.agencia.model.Conta;
import com.iceibank.agencia.model.TransacaoRequest;
import com.iceibank.agencia.model.TransferenciaRequest;
import com.iceibank.agencia.routing.AppRouting;
import org.junit.jupiter.api.Test;
import org.springframework.http.ResponseEntity;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class SincronizacaoTest {
    @Test void rejeitaVetoresInvalidosOuDiferentes() {
        assertTrue(CompararVetores.iguais(new int[]{1,2,0},new int[]{1,2,0}));
        assertFalse(CompararVetores.iguais(null,new int[]{1,2,0}));
        assertFalse(CompararVetores.iguais(new int[]{1,2},new int[]{1,2,0}));
        assertFalse(CompararVetores.iguais(new int[]{1,1,0},new int[]{1,2,0}));
        assertFalse(CompararVetores.iguais(new int[]{2,1,0},new int[]{1,2,0}));
        assertFalse(CompararVetores.iguais(new int[]{2,3,0},new int[]{1,2,0}));
    }

    @Test void depositoRepetidoNaoDuplicaEConflitoDevolveSaldoReal() {
        var relogio = new RelogioVetorial(0,3);
        var repositorio = new ContaRepository();
        repositorio.salvar(new Conta(3,"Teste",100));
        var log = mock(EventLogService.class);
        var contas = new ContaController(mock(AppRouting.class),relogio,log,repositorio,new ValidacaoFinanceira());
        var sync = new SincronizacaoController(relogio,repositorio,contas,mock(TransferenciaController.class),log);
        var op = new SincronizacaoController.Operacao("a","DEPOSITO",10.0,null,new int[]{0,0,0});
        assertEquals(200,sync.sincronizar(3,op).getStatusCode().value());
        assertEquals(200,sync.sincronizar(3,op).getStatusCode().value());
        assertEquals(110,repositorio.buscar(3).getSaldo());
        contas.depositar(3,new TransacaoRequest(20.0));
        var antiga = new SincronizacaoController.Operacao("b","SAQUE",1.0,null,new int[]{0,0,0});
        var resposta = sync.sincronizar(3,antiga);
        assertEquals(409,resposta.getStatusCode().value());
        assertEquals(130.0,((Map<?,?>)((Map<?,?>)resposta.getBody()).get("contaAtual")).get("saldo"));
        assertEquals(130,repositorio.buscar(3).getSaldo());
        var reutilizada = new SincronizacaoController.Operacao("a","DEPOSITO",20.0,null,relogio.valorAtual());
        assertEquals(409,sync.sincronizar(3,reutilizada).getStatusCode().value());
        var atualizada = new SincronizacaoController.Operacao("b","SAQUE",1.0,null,relogio.valorAtual());
        assertEquals(200,sync.sincronizar(3,atualizada).getStatusCode().value());
        assertEquals(129,repositorio.buscar(3).getSaldo());
    }

    @Test void rejeitaOperacaoInvalidaSemAlterarConta() {
        var relogio = new RelogioVetorial(0,3);
        var repo = new ContaRepository();
        repo.salvar(new Conta(3,"Teste",100));
        var log = mock(EventLogService.class);
        var contas = new ContaController(mock(AppRouting.class),relogio,log,repo,new ValidacaoFinanceira());
        var sync = new SincronizacaoController(relogio,repo,contas,mock(TransferenciaController.class),log);
        assertEquals(400,sync.sincronizar(3,new SincronizacaoController.Operacao("x","DEPOSITO",-1.0,null,new int[]{0,0,0})).getStatusCode().value());
        assertEquals(422,sync.sincronizar(3,new SincronizacaoController.Operacao("x","SAQUE",101.0,null,new int[]{0,0,0})).getStatusCode().value());
        assertEquals(400,sync.sincronizar(3,new SincronizacaoController.Operacao("x","TRANSFERENCIA",1.0,null,new int[]{0,0,0})).getStatusCode().value());
        assertEquals(404,sync.sincronizar(99,new SincronizacaoController.Operacao("x","DEPOSITO",1.0,null,new int[]{0,0,0})).getStatusCode().value());
        assertEquals(100,repo.buscar(3).getSaldo());
        assertArrayEquals(new int[]{0,0,0},relogio.valorAtual());
    }

    @Test void transferenciaDelegaAoFluxoExistenteComDestino() {
        var relogio = new RelogioVetorial(0,3);
        var repositorio = new ContaRepository();
        repositorio.salvar(new Conta(3,"Teste",100));
        var log = mock(EventLogService.class);
        var contas = new ContaController(mock(AppRouting.class),relogio,log,repositorio,new ValidacaoFinanceira());
        var transferencias = mock(TransferenciaController.class);
        doReturn(ResponseEntity.ok(Map.of("mensagem","publicada"))).when(transferencias).transferir(any());
        var sync = new SincronizacaoController(relogio,repositorio,contas,transferencias,log);
        var op = new SincronizacaoController.Operacao("t","TRANSFERENCIA",5.0,301,new int[]{0,0,0});

        assertEquals(200,sync.sincronizar(3,op).getStatusCode().value());
        verify(transferencias).transferir(new TransferenciaRequest(3,301,5.0));
        verify(log).registrarEvento(any(),eq("SINCRONIZACAO_OFFLINE"),any());
    }
}
