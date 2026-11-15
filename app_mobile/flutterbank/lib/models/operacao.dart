/// Tipos aceitos pelo endpoint `POST /contas/{id}/sincronizar`.
enum TipoOperacao {
  deposito('DEPOSITO', 'Depósito', 'Depositar'),
  saque('SAQUE', 'Saque', 'Sacar'),
  transferencia('TRANSFERENCIA', 'Transferência', 'Transferir');

  const TipoOperacao(this.codigo, this.nome, this.acao);

  final String codigo;
  final String nome;
  final String acao;

  bool get entrada => this == TipoOperacao.deposito;

  static TipoOperacao doCodigo(String? codigo) =>
      TipoOperacao.values.firstWhere(
        (tipo) => tipo.codigo == codigo,
        orElse: () => TipoOperacao.deposito,
      );
}

/// Situação local de uma operação. O servidor não conhece este campo.
enum EstadoOperacao {
  /// Gravada no aparelho; ainda precisa ser enviada.
  pendente('pendente', 'Na fila'),

  /// Sendo enviada agora.
  sincronizando('sincronizando', 'Enviando'),

  /// A agência recusou (conflito de vetor, saldo, conta inexistente...).
  /// Fica parada até o usuário revisar ou descartar.
  revisar('revisar', 'Revisar');

  const EstadoOperacao(this.codigo, this.rotulo);

  final String codigo;
  final String rotulo;

  static EstadoOperacao doCodigo(String? codigo) =>
      EstadoOperacao.values.firstWhere(
        (estado) => estado.codigo == codigo,
        orElse: () => EstadoOperacao.pendente,
      );
}

/// Uma linha da OUTBOX do aparelho.
///
/// A fila é processada em ordem de criação: se uma operação falha por falta
/// de rede, as seguintes esperam. É isso que mantém o relógio vetorial
/// coerente com a agência.
class OperacaoLocal {
  const OperacaoLocal({
    required this.operacaoId,
    required this.idConta,
    required this.tipo,
    required this.valor,
    required this.vetorConhecido,
    required this.criadaEm,
    this.idDestino,
    this.estado = EstadoOperacao.pendente,
    this.erro,
    this.tentativas = 0,
  });

  final String operacaoId;
  final int idConta;
  final TipoOperacao tipo;
  final double valor;
  final int? idDestino;
  final List<int> vetorConhecido;
  final int criadaEm;

  final EstadoOperacao estado;
  final String? erro;
  final int tentativas;

  /// Efeito no saldo provisório: depósito soma; saque e transferência subtraem.
  double get efeito => tipo.entrada ? valor : -valor;

  /// Só operações "na fila" entram na previsão de saldo. Uma operação em
  /// revisão não é aplicada porque a agência recusou (ou o estado mudou).
  bool get contaNaPrevisao => estado != EstadoOperacao.revisar;

  OperacaoLocal copyWith({
    EstadoOperacao? estado,
    String? erro,
    int? tentativas,
    List<int>? vetorConhecido,
  }) => OperacaoLocal(
    operacaoId: operacaoId,
    idConta: idConta,
    tipo: tipo,
    valor: valor,
    idDestino: idDestino,
    vetorConhecido: vetorConhecido ?? this.vetorConhecido,
    criadaEm: criadaEm,
    estado: estado ?? this.estado,
    erro: erro ?? this.erro,
    tentativas: tentativas ?? this.tentativas,
  );

  Map<String, dynamic> toJson() => {
    'operacaoId': operacaoId,
    'idConta': idConta,
    'tipo': tipo.codigo,
    'valor': valor,
    if (idDestino != null) 'idDestino': idDestino,
    'vetorConhecido': vetorConhecido,
    'estado': estado.codigo,
    if (erro != null) 'erro': erro,
    'tentativas': tentativas,
    'criadaEm': criadaEm,
  };

  factory OperacaoLocal.fromJson(Map<String, dynamic> json) => OperacaoLocal(
    operacaoId: json['operacaoId'] as String? ?? '',
    idConta: (json['idConta'] as num?)?.toInt() ?? 0,
    tipo: TipoOperacao.doCodigo(json['tipo'] as String?),
    valor: (json['valor'] as num?)?.toDouble() ?? 0,
    idDestino: (json['idDestino'] as num?)?.toInt(),
    vetorConhecido: (json['vetorConhecido'] as List? ?? const [])
        .map((e) => (e as num).toInt())
        .toList(),
    estado: EstadoOperacao.doCodigo(json['estado'] as String?),
    erro: json['erro'] as String?,
    tentativas: (json['tentativas'] as num?)?.toInt() ?? 0,
    criadaEm:
        (json['criadaEm'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch,
  );

  /// Corpo exato esperado por `SincronizacaoController`.
  Map<String, dynamic> corpoSincronizacao() => {
    'operacaoId': operacaoId,
    'tipo': tipo.codigo,
    'valor': valor,
    'vetorConhecido': vetorConhecido,
    if (tipo == TipoOperacao.transferencia) 'idDestino': idDestino,
  };

  @override
  String toString() =>
      '${tipo.codigo} ${valor.toStringAsFixed(2)} (${estado.codigo})';
}
