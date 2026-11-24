package com.iceibank.agencia.persistence;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.iceibank.agencia.model.Conta;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.*;

class ArmazenamentoServiceTest {
    @TempDir Path pasta;

    @Test void estadoGravadoSobreviveAoReinicio() {
        Path arquivo = pasta.resolve("estado-agencia-0.json");
        var antes = new ArmazenamentoService(new ObjectMapper(), arquivo.toString());
        antes.carregar();
        antes.estado().contas.put(0, new Conta(0, "Ana", 1000));
        antes.estado().reservas.put("tx-1:DEBITO", new EstadoDuravel.Reserva(0, 100));
        antes.salvar();

        // Simula o reinício da agência: uma nova instância lê o mesmo arquivo.
        var depois = new ArmazenamentoService(new ObjectMapper(), arquivo.toString());
        depois.carregar();
        assertEquals(1000, depois.estado().contas.get(0).getSaldo());
        assertEquals("Ana", depois.estado().contas.get(0).getNomeAluno());
        assertEquals(100, depois.estado().reservas.get("tx-1:DEBITO").valor);
        assertFalse(Files.exists(pasta.resolve("estado-agencia-0.json.tmp")), "o temporário deve ter sido renomeado");
    }
}
