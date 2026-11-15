import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data/api.dart';
import '../data/erros.dart';
import '../data/local_store.dart';
import '../models/conta.dart';
import '../models/identidade.dart';
import '../models/lideranca.dart';
import '../models/operacao.dart';
import '../sync/sync_engine.dart';

/// Ponto único de acesso aos dados para as telas.
///
/// Repare no fluxo de [registrar]:
///  1. a fila em memória muda e a tela é notificada (UI otimista);
///  2. conta + operação são gravadas no aparelho (sobrevive a fechar o app);
///  3. a sincronização roda em segundo plano (sem travar o toque).
class BankRepository extends ChangeNotifier implements SyncBackend {
  BankRepository({
    required SharedPreferences prefs,
    required this.api,
    List<String>? agencias,
  }) : _store = LocalStore(prefs, agencias: agencias ?? Config.agencias) {
    _sync = SyncEngine(api: api, backend: this, onMudou: _notificar);
  }

  final BankApi api;
  final LocalStore _store;
  late final SyncEngine _sync;

  Identidade? _identidade;
  Conta? _conta;
  List<OperacaoLocal> _fila = const [];

  bool _vivo = true;
  bool _entrando = false;
  bool _sessaoExpirada = false;
  bool _liderCarregando = false;
  int? _lider;
  List<TransicaoLideranca> _historicoLideres = const [];
  String? _erroLogin;
  String? _mensagemRede;
  DateTime? _ultimaSincronizacao;
  Future<void> _cadeiaPersistencia = Future<void>.value();

  // ---------------------------------------------------------------- estado

  @override
  Identidade? get identidade => _identidade;
  @override
  Conta? get conta => _conta;

  @override
  List<OperacaoLocal> get fila => List.unmodifiable(_fila);

  /// Saldo que a agência confirmou.
  double get saldoConfirmado => _conta?.saldo ?? 0;

  /// Saldo confirmado + operações ainda na fila. Nunca inclui operações
  /// em "revisar": elas foram recusadas e não devem enganar o usuário.
  double get saldoProvisorio => _fila
      .where((op) => op.contaNaPrevisao)
      .fold(saldoConfirmado, (total, op) => total + op.efeito);

  int get pendentes =>
      _fila.where((op) => op.estado == EstadoOperacao.pendente).length;

  int get emRevisao =>
      _fila.where((op) => op.estado == EstadoOperacao.revisar).length;

  bool get temSessao => api.token != null;
  bool get online => _sync.online;
  bool get sincronizando => _sync.sincronizando;
  bool get entrando => _entrando;
  bool get sessaoExpirada => _sessaoExpirada;
  bool get liderCarregando => _liderCarregando;
  int? get lider => _lider;
  List<TransicaoLideranca> get historicoLideres =>
      List.unmodifiable(_historicoLideres);
  String? get erroLogin => _erroLogin;
  String? get mensagemRede => _mensagemRede;
  DateTime? get ultimaSincronizacao => _ultimaSincronizacao;
  int get tentativaAtual => _sync.tentativaAtual;

  int get agencia => (_identidade?.contaId ?? 0) % Config.agencias.length;

  /// "Tudo em dia": com sessão, sem fila e com a última sincronização ok.
  bool get tudoSincronizado =>
      temSessao && _fila.isEmpty && online && !sincronizando;

  // ------------------------------------------------------------- ciclo de vida

  Future<void> init() async {
    final salva = _store.ultimaIdentidade();
    if (salva != null) {
      _identidade = salva;
      _carregarCache(salva);
    }
    _notificar();
  }

  void _carregarCache(Identidade identidade) {
    final sessao = _store.carregar(identidade);
    _conta = sessao.conta;
    _fila = sessao.fila;
  }

  Future<bool> entrar({
    required String usuario,
    required String senha,
    required int contaId,
  }) async {
    if (_entrando) return false;
    _entrando = true;
    _erroLogin = null;
    _notificar();

    try {
      await api.entrar(
        agencia: contaId % Config.agencias.length,
        usuario: usuario.trim(),
        senha: senha,
      );
      final identidade = Identidade(usuario: usuario.trim(), contaId: contaId);
      _identidade = identidade;
      _sessaoExpirada = false;
      _mensagemRede = null;
      _erroLogin = null;
      await _store.guardarIdentidade(identidade);
      _carregarCache(identidade);
      _sync.reiniciar();
      _notificar();

      unawaited(_sincronizarNoLogin());
      return true;
    } on OfflineException catch (e) {
      _erroLogin = e.message;
      return false;
    } on RejectedException catch (e) {
      _erroLogin = e.message;
      return false;
    } finally {
      _entrando = false;
      _notificar();
    }
  }

  Future<void> _sincronizarNoLogin() async {
    await _sync.sincronizar();
    await atualizarLider();
  }

  /// Encerra a sessão, mas preserva cache e fila do usuário.
  void sair() {
    api.token = null;
    _sessaoExpirada = false;
    _mensagemRede = null;
    _notificar();
  }

  Future<void> sincronizarAgora() async {
    if (!temSessao) {
      _mensagemRede = 'Entre na sua conta para sincronizar.';
      _notificar();
      return;
    }
    await _sync.sincronizar();
  }

  Future<void> atualizarLider() async {
    if (_liderCarregando) return;
    _liderCarregando = true;
    _notificar();
    try {
      final estado = await api.lider();
      _lider = estado?.liderId;
      if (estado != null) _historicoLideres = estado.historico;
    } finally {
      _liderCarregando = false;
      _notificar();
    }
  }

  // ------------------------------------------------------------- operações

  /// Valida e enfileira uma operação. Devolve a mensagem de erro, ou null.
  Future<String?> registrar({
    required TipoOperacao tipo,
    required double valor,
    int? idDestino,
  }) async {
    final identidade = _identidade;
    final atual = _conta;
    if (identidade == null || atual == null) {
      return 'Entre e carregue a conta antes de operar.';
    }
    if (!valor.isFinite || valor <= 0) {
      return 'Informe um valor positivo.';
    }
    if (tipo == TipoOperacao.transferencia &&
        (idDestino == null ||
            idDestino < 0 ||
            idDestino == identidade.contaId)) {
      return 'Informe uma conta de destino válida.';
    }
    if (tipo != TipoOperacao.deposito && valor > saldoProvisorio) {
      return 'Saldo insuficiente para esta operação.';
    }

    final agora = DateTime.now();
    final operacao = OperacaoLocal(
      operacaoId:
          '${agora.microsecondsSinceEpoch}-${identidade.contaId}-${_fila.length}',
      idConta: identidade.contaId,
      tipo: tipo,
      valor: valor,
      idDestino: tipo == TipoOperacao.transferencia ? idDestino : null,
      vetorConhecido: List<int>.of(atual.vetorAtual),
      criadaEm: agora.millisecondsSinceEpoch,
    );

    final anterior = _fila;
    _fila = [..._fila, operacao];
    _notificar(); // 1. UI otimista: o saldo previsto muda agora

    try {
      await _persistir(); // 2. dado + fila no aparelho
    } catch (_) {
      _fila = anterior;
      _notificar();
      return 'Não foi possível salvar a operação no dispositivo.';
    }

    unawaited(_sync.sincronizar()); // 3. servidor, quando der
    return null;
  }

  /// Remove uma operação em revisão. Nunca reaplica conflitos sozinho.
  Future<String?> descartar(OperacaoLocal operacao) async {
    final anterior = _fila;
    _fila = _fila.where((op) => op.operacaoId != operacao.operacaoId).toList();
    _notificar();
    try {
      await _persistir();
    } catch (_) {
      _fila = anterior;
      _notificar();
      return 'Não foi possível descartar a operação.';
    }
    unawaited(_sync.sincronizar());
    return null;
  }

  // ---------------------------------------------------------- SyncBackend

  @override
  Future<void> operacaoConcluida(
    String operacaoId,
    Conta? conta,
    List<int> vetorAtual,
  ) async {
    final concluida = _fila
        .where((op) => op.operacaoId == operacaoId)
        .firstOrNull;
    final vetorAntigo = concluida?.vetorConhecido;

    _fila = _fila
        .where((op) => op.operacaoId != operacaoId)
        .map(
          (op) =>
              vetorAntigo != null && listEquals(op.vetorConhecido, vetorAntigo)
              ? op.copyWith(vetorConhecido: vetorAtual)
              : op,
        )
        .toList();
    if (conta != null) _conta = conta;
    _ultimaSincronizacao = DateTime.now();
    _mensagemRede = null;
    _sessaoExpirada = false;
    _notificar();
    await _persistir();
  }

  @override
  Future<void> operacaoRecusada(
    String operacaoId,
    String erro,
    Conta? conta,
  ) async {
    _fila = _fila
        .map(
          (op) => op.operacaoId == operacaoId
              ? op.copyWith(
                  estado: EstadoOperacao.revisar,
                  erro: erro,
                  tentativas: op.tentativas + 1,
                )
              : op,
        )
        .toList();
    if (conta != null) _conta = conta;
    _notificar();
    await _persistir();
  }

  @override
  Future<void> tentativaFalhou(String operacaoId) async {
    _fila = _fila
        .map(
          (op) => op.operacaoId == operacaoId
              ? op.copyWith(tentativas: op.tentativas + 1)
              : op,
        )
        .toList();
    _notificar();
    await _persistir();
  }

  @override
  Future<void> contaAtualizada(Conta nova) async {
    _conta = nova;
    _ultimaSincronizacao = DateTime.now();
    _mensagemRede = null;
    _sessaoExpirada = false;
    _notificar();
    await _persistir();
  }

  @override
  void avisar(String mensagem) {
    if (_mensagemRede == mensagem) return;
    _mensagemRede = mensagem;
    _notificar();
  }

  @override
  Future<void> tratarSessaoExpirada() async {
    api.token = null;
    _sessaoExpirada = true;
    _mensagemRede = 'Sua sessão expirou. A fila foi preservada.';
    _notificar();
  }

  // ---------------------------------------------------------------- interna

  /// Serializa as gravações e sempre fotografa o estado mais recente no
  /// momento em que a gravação roda. Duas alterações seguidas não se perdem.
  Future<void> _persistir() {
    final proximo = _cadeiaPersistencia.then((_) async {
      final identidade = _identidade;
      if (identidade == null) return;
      await _store.salvar(
        identidade,
        SessaoLocal(conta: _conta, fila: List<OperacaoLocal>.of(_fila)),
      );
    });
    _cadeiaPersistencia = proximo.then((_) {}, onError: (_) {});
    return proximo;
  }

  void _notificar() {
    if (_vivo) notifyListeners();
  }

  @override
  void dispose() {
    _vivo = false;
    _sync.dispose();
    super.dispose();
  }
}

/// `firstOrNull` sem depender de `package:collection`.
extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
