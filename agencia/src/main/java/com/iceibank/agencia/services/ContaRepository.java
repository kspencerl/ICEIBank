package com.iceibank.agencia.services;

import com.iceibank.agencia.model.Conta;
import com.iceibank.agencia.persistence.ArmazenamentoService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Repository;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Repository
public class ContaRepository {

    private final ArmazenamentoService armazenamento;
    private final Map<Integer, Conta> contasEmMemoria;
    @Autowired public ContaRepository(ArmazenamentoService armazenamento) {
        this.armazenamento = armazenamento; this.contasEmMemoria = null;
    }
    /** Mantem compatibilidade com os testes unitarios antigos, sem estado em disco. */
    public ContaRepository() { this.armazenamento = null; this.contasEmMemoria = new ConcurrentHashMap<>(); }
    private Map<Integer, Conta> contas() { return armazenamento != null ? armazenamento.estado().contas : contasEmMemoria; }

    public Conta buscar(int id) {
        return contas().get(id);
    }

    public boolean existe(int id) {
        return contas().containsKey(id);
    }

    public void salvar(Conta conta) {
        contas().put(conta.getId(), conta);
        persistir();
    }

    public int quantidade() {
        return contas().size();
    }
    public void persistir() { if (armazenamento != null) armazenamento.salvar(); }
}
