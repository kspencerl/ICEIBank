package com.iceibank.agencia.services;

import com.iceibank.agencia.persistence.ArmazenamentoService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * Quando uma agência vota SIM para um débito, ela reserva o valor: o dinheiro continua
 * na conta (saldo), mas não pode mais ser gasto por outra operação.
 */
@Service @RequiredArgsConstructor
public class SaldoService {
    private final ArmazenamentoService armazenamento;

    /** Soma das reservas de transações distribuídas que ainda não terminaram. */
    public double reservado(int contaId) {
        return armazenamento.estado().reservas.values().stream()
                .filter(r -> r.contaId == contaId).mapToDouble(r -> r.valor).sum();
    }

    /** Saldo que realmente pode ser gasto agora: o saldo menos o que está reservado. */
    public double disponivel(int contaId, double saldo) {
        return saldo - reservado(contaId);
    }
}
