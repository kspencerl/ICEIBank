package com.iceibank.agencia.services;
import java.util.Arrays;
public final class CompararVetores {
    private CompararVetores() {}
    public static boolean iguais(int[] cliente, int[] atual) {
        return cliente != null && Arrays.stream(cliente).allMatch(v -> v >= 0)
            && Arrays.equals(cliente, atual);
    }
}
