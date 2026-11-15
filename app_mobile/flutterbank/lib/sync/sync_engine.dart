import 'dart:async';
import 'dart:math';

import '../config.dart';
import '../data/api.dart';
import '../data/erros.dart';
import '../models/conta.dart';
import '../models/identidade.dart';
import '../models/operacao.dart';

/// O que o [SyncEngine] precisa saber e alterar no repositório.
///
/// Todas as mutações passam pelo repositório: é ele que mantém o estado
/// otimista e grava conta + fila juntas no aparelho.
abstract class SyncBackend {
  Identidade? get identidade;
  Conta? get conta;
  List<OperacaoLocal> get fila;

  /// A agência confirmou: tira a operação da fila, atualiza o saldo
  /// confirmado e rebaseia as operações criadas sobre o mesmo vetor.
  Future<void> operacaoConcluida(
    String operacaoId,
    Conta? conta,
    List<int> vetorAtual,
  );

  /// A agência recusou (4xx): a operação fica em "revisar" e a fila para.
  Future<void> operacaoRecusada(String operacaoId, String erro, Conta? conta);

  /// Falha de rede: conta mais uma tentativa e mantém a operação na fila.
  Future<void> tentativaFalhou(String operacaoId);

  Future<void> contaAtualizada(Conta conta);

  /// Falha de rede: guarda a mensagem para a faixa de status.
  void avisar(String mensagem);

  /// HTTP 401: a sessão expirou; nada foi perdido.
  Future<void> tratarSessaoExpirada();
}

/// Esvazia a outbox (PUSH) e depois baixa o saldo confirmado (PULL).
///
/// Regras centrais do offline-first:
///  * a fila é enviada em ordem; um erro de rede interrompe o envio;
///  * uma recusa do servidor não é reenviada: vira "revisar";
///  * sem rede, tenta de novo com backoff exponencial (2s, 4s, 8s... 60s).
class SyncEngine {
  SyncEngine({required this.api, required this.backend, this.onMudou});

  final BankApi api;
  final SyncBackend backend;
  final void Function()? onMudou;

  static const Duration _base = Duration(seconds: 2);
  static const Duration _maximo = Duration(seconds: 60);

  bool online = true;
  bool sincronizando = false;

  bool _repetir = false;
  bool _descartado = false;
  int _falhas = 0;
  Timer? _retry;

  int get tentativaAtual => _falhas;
  Duration get proximaEspera => _espera(_falhas + 1);

  Future<void> sincronizar() async {
    final ident = backend.identidade;
    if (ident == null || api.token == null) return;

    if (sincronizando) {
      _repetir = true;
      return;
    }

    sincronizando = true;
    onMudou?.call();

    try {
      await _push(ident);
      await _pull(ident);
      online = true;
      _falhas = 0;
      _retry?.cancel();
      _retry = null;
    } on RejectedException catch (e) {
      // 401 já foi tratado no backend; outros 4xx já ficaram em "revisar".
      if (e.sessaoExpirada) {
        await backend.tratarSessaoExpirada();
      } else {
        backend.avisar(e.message);
      }
    } on OfflineException catch (e) {
      online = false;
      backend.avisar(e.message);
      _agendar();
    } finally {
      sincronizando = false;
      onMudou?.call();
    }

    if (_repetir && !_descartado) {
      _repetir = false;
      await sincronizar();
    }
  }

  Future<void> _push(Identidade ident) async {
    final agencia = ident.contaId % Config.agencias.length;
    while (backend.fila.isNotEmpty &&
        backend.fila.first.estado == EstadoOperacao.pendente) {
      final op = backend.fila.first;
      try {
        final resultado = await api.sincronizar(agencia, op);
        await backend.operacaoConcluida(
          op.operacaoId,
          resultado.conta,
          resultado.vetorAtual,
        );
      } on RejectedException catch (e) {
        if (e.sessaoExpirada) rethrow;
        final bruto = e.dados['contaAtual'];
        await backend.operacaoRecusada(
          op.operacaoId,
          e.message,
          bruto is Map
              ? Conta.fromJson(Map<String, dynamic>.from(bruto))
              : null,
        );
        backend.avisar('Operação recusada: ${e.message}');
        return; // conflito bloqueia a fila até o usuário revisar
      } on OfflineException {
        await backend.tentativaFalhou(op.operacaoId);
        rethrow; // não envia as próximas fora de ordem
      }
    }
  }

  Future<void> _pull(Identidade ident) async {
    final agencia = ident.contaId % Config.agencias.length;
    final conta = await api.consultarConta(agencia, ident.contaId);
    await backend.contaAtualizada(conta);
  }

  Duration _espera(int falhas) {
    if (falhas <= 0) return Duration.zero;
    final ms = _base.inMilliseconds * pow(2, min(falhas - 1, 10)).toInt();
    return Duration(milliseconds: min(ms, _maximo.inMilliseconds));
  }

  void _agendar() {
    _falhas++;
    _retry?.cancel();
    _retry = Timer(_espera(_falhas), () {
      if (!_descartado) sincronizar();
    });
  }

  /// Chamado no login: começa uma sessão de sincronização limpa.
  void reiniciar() {
    _falhas = 0;
    _retry?.cancel();
    _retry = null;
    _repetir = false;
    online = true;
  }

  void dispose() {
    _descartado = true;
    _retry?.cancel();
    _retry = null;
  }
}
