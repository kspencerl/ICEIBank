import 'dart:convert';

/// Conta bancária como a agência devolve em `GET /contas/{id}`.
///
/// O `vetorAtual` é o relógio vetorial da agência no momento da consulta:
/// cada operação local guarda uma cópia dele para que o servidor detecte
/// alterações concorrentes (e o app saiba quando precisa revisar).
class Conta {
  const Conta({
    required this.id,
    required this.nomeAluno,
    required this.saldo,
    required this.vetorAtual,
  });

  final int id;
  final String nomeAluno;
  final double saldo;
  final List<int> vetorAtual;

  factory Conta.fromJson(Map<String, dynamic> json) => Conta(
    id: (json['id'] as num?)?.toInt() ?? 0,
    nomeAluno: json['nomeAluno'] as String? ?? '',
    saldo: (json['saldo'] as num?)?.toDouble() ?? 0,
    vetorAtual: (json['vetorAtual'] as List? ?? const [])
        .map((e) => (e as num).toInt())
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nomeAluno': nomeAluno,
    'saldo': saldo,
    'vetorAtual': vetorAtual,
  };

  @override
  String toString() => jsonEncode(toJson());
}
