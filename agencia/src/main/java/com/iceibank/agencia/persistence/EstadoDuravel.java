package com.iceibank.agencia.persistence;

import com.iceibank.agencia.model.Conta;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Todo estado que influencia uma promessa 2PC pertence ao mesmo snapshot: contas,
 * reservas e o estado das transações distribuídas são gravados juntos, ou nenhum é.
 */
public class EstadoDuravel {
    public Map<Integer, Conta> contas = new LinkedHashMap<>();
    /** Reservas de débito, com chave "txId:DEBITO". */
    public Map<String, Reserva> reservas = new LinkedHashMap<>();
    public Map<String, Map<String, Object>> coordenacoes = new LinkedHashMap<>();
    /** Participações em transações 2PC, com chave "txId:tipo". */
    public Map<String, Participacao> participacoes = new LinkedHashMap<>();

    public static class Reserva {
        public int contaId;
        public double valor;
        public Reserva() { }
        public Reserva(int contaId, double valor) { this.contaId = contaId; this.valor = valor; }
    }

    /** Operação que um participante aplica: DEBITO ou CREDITO em uma conta local. */
    public static class Operacao {
        public String tipo;
        public int idConta;
        public double valor;
        public Operacao() { }
        public Operacao(String tipo, int idConta, double valor) { this.tipo = tipo; this.idConta = idConta; this.valor = valor; }
    }

    /** Estado de PREPARADO, ABORTADO ou COMMITADO deste participante em uma transação. */
    public static class Participacao {
        public String txId;
        public int coordenador;
        public Operacao operacao;
        public String estado;
        public String motivo;
        public Participacao() { }
        public Participacao(String txId, int coordenador, Operacao operacao, String estado, String motivo) {
            this.txId = txId; this.coordenador = coordenador; this.operacao = operacao;
            this.estado = estado; this.motivo = motivo;
        }
    }
}
