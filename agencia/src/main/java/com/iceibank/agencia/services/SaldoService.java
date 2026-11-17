package com.iceibank.agencia.services;

import com.iceibank.agencia.persistence.ArmazenamentoService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service @RequiredArgsConstructor
public class SaldoService {
    private final ArmazenamentoService armazenamento;
    public double disponivel(int contaId, double saldo) {
        double reservado = armazenamento.estado().reservas.values().stream()
                .filter(r -> r.contaId == contaId).mapToDouble(r -> r.valor).sum();
        return saldo - reservado;
    }
}
