package com.iceibank.agencia.services;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Instant;

/**
 * Injeção de falhas para os testes da Parte D: derruba o processo em um ponto exato do
 * protocolo, UMA única vez. Um arquivo marcador no volume impede que a agência caia de
 * novo toda vez que o Docker a reiniciar (o que causaria um loop de quedas).
 *
 * Uso: FALHA_2PC_<id>=participante-apos-votar docker compose up -d
 * Para repetir um cenário, apague /dados/falha-*.consumida.
 */
@Component
public class Falhas {
    private final String pontoAtivo;
    private final int idAgencia;
    private final Path pastaDados;

    public Falhas(@Value("${FALHA_2PC:}") String pontoAtivo, @Value("${agencia.id:0}") int idAgencia,
                  @Value("${DATA_DIR:data}") String pastaDados) {
        this.pontoAtivo = pontoAtivo == null ? "" : pontoAtivo.trim();
        this.idAgencia = idAgencia;
        this.pastaDados = Paths.get(pastaDados);
    }

    public void falhar(String ponto) {
        if (!ponto.equals(pontoAtivo)) return;
        Path marcador = pastaDados.resolve("falha-" + idAgencia + "-" + ponto + ".consumida");
        if (Files.exists(marcador)) return;
        try {
            Files.createDirectories(pastaDados);
            Files.writeString(marcador, Instant.now().toString());
        } catch (IOException e) {
            System.err.println("Não foi possível gravar o marcador de falha: " + e.getMessage());
        }
        System.err.println("[FALHA INJETADA] " + ponto + ": derrubando a agência " + idAgencia + " agora");
        System.err.flush();
        // halt (e não exit): simula uma queda de verdade, sem shutdown hooks nem respostas pendentes.
        Runtime.getRuntime().halt(1);
    }
}
