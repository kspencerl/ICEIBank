class TransicaoLideranca {
  const TransicaoLideranca({required this.liderId, required this.ocorreuEm});

  final int liderId;
  final DateTime ocorreuEm;

  factory TransicaoLideranca.fromJson(Map<String, dynamic> json) {
    return TransicaoLideranca(
      liderId: (json['liderId'] as num).toInt(),
      ocorreuEm: DateTime.parse(json['ocorreuEm'] as String),
    );
  }
}

class EstadoLideranca {
  const EstadoLideranca({required this.liderId, required this.historico});

  final int? liderId;
  final List<TransicaoLideranca> historico;
}
