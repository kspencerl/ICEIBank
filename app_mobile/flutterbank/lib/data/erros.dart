/// Erros do app, separados pela decisão que obrigam a tomar:
/// tentar de novo (rede) ou desfazer/revisar (recusa do servidor).
library;

/// Sem conexão, timeout ou HTTP 5xx: a operação continua na fila.
class OfflineException implements Exception {
  const OfflineException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// A agência respondeu e recusou (4xx). Reenviar do mesmo jeito não adianta.
class RejectedException implements Exception {
  const RejectedException(this.status, this.message, [this.dados = const {}]);

  final int status;
  final String message;
  final Map<String, dynamic> dados;

  bool get sessaoExpirada => status == 401;
  bool get conflito => status == 409;

  @override
  String toString() => message;
}
