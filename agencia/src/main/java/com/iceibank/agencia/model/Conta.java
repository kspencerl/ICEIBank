package com.iceibank.agencia.model;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@AllArgsConstructor
@NoArgsConstructor // necessário para recarregar o estado durável do disco (Jackson)
public class Conta {
    private int id;
    private String nomeAluno;
    private double saldo;
}