package com.iceibank.agencia.persistence;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import java.io.IOException;
import java.nio.channels.FileChannel;
import java.nio.file.*;
import static java.nio.file.StandardOpenOption.WRITE;
import static java.nio.file.StandardCopyOption.ATOMIC_MOVE;
import static java.nio.file.StandardCopyOption.REPLACE_EXISTING;

@Service
public class ArmazenamentoService {
    private final ObjectMapper json;
    private final Path arquivo;
    private EstadoDuravel estado = new EstadoDuravel();

    public ArmazenamentoService(ObjectMapper json, @Value("${estado.arquivo:/dados/estado.json}") String local) {
        this.json = json; this.arquivo = Paths.get(local);
    }
    @PostConstruct public synchronized void carregar() {
        try {
            Files.createDirectories(arquivo.getParent());
            if (Files.exists(arquivo)) estado = json.readValue(arquivo.toFile(), EstadoDuravel.class);
        } catch (IOException e) { throw new IllegalStateException("Falha ao carregar estado duravel", e); }
    }
    public synchronized EstadoDuravel estado() { return estado; }
    /** Escreve, fsync e somente entao publica o snapshot por rename atomico. */
    public synchronized void salvar() {
        Path temporario = arquivo.resolveSibling(arquivo.getFileName() + ".tmp");
        try {
            json.writeValue(temporario.toFile(), estado);
            try (FileChannel canal = FileChannel.open(temporario, WRITE)) { canal.force(true); }
            try { Files.move(temporario, arquivo, ATOMIC_MOVE, REPLACE_EXISTING); }
            catch (AtomicMoveNotSupportedException e) { Files.move(temporario, arquivo, REPLACE_EXISTING); }
        } catch (IOException e) { throw new IllegalStateException("Falha ao gravar estado duravel", e); }
    }
}
