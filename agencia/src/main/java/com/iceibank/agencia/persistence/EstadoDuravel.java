package com.iceibank.agencia.persistence;

import com.iceibank.agencia.model.Conta;
import java.util.LinkedHashMap;
import java.util.Map;

/** Todo estado que influencia uma promessa 2PC pertence ao mesmo snapshot. */
public class EstadoDuravel {
    public Map<Integer, Conta> contas = new LinkedHashMap<>();
    public Map<String, Reserva> reservas = new LinkedHashMap<>();
    public Map<String, Map<String, Object>> coordenacoes = new LinkedHashMap<>();
    public Map<String, Map<String, Object>> participacoes = new LinkedHashMap<>();

    public static class Reserva {
        public int contaId;
        public double valor;
        public Reserva() { }
        public Reserva(int contaId, double valor) { this.contaId = contaId; this.valor = valor; }
    }
}
