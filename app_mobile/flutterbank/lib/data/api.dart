import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/conta.dart';
import '../models/lideranca.dart';
import '../models/operacao.dart';
import 'erros.dart';

/// Resultado de `POST /contas/{id}/sincronizar`.
class ResultadoSincronizacao {
  const ResultadoSincronizacao({this.conta, this.vetorAtual = const []});

  final Conta? conta;
  final List<int> vetorAtual;
}

/// Cliente HTTP das três agências.
///
/// Toda chamada passa por [_enviar], que traduz as falhas do `http` para os
/// dois erros que o resto do app entende:
///  * [OfflineException] -> tentar de novo depois;
///  * [RejectedException] -> revisar/desfazer (4xx).
class BankApi {
  BankApi({this.timeout = Config.timeout});

  /// Preenchido no login. Fica só em memória (nunca vai para o disco).
  String? token;
  final Duration timeout;

  Future<String> entrar({
    required int agencia,
    required String usuario,
    required String senha,
  }) async {
    final dados = await _enviar(
      agencia,
      '/auth/login',
      corpo: {'usuario': usuario, 'senha': senha},
      autenticado: false,
    );
    final recebido = dados['token'] as String? ?? '';
    if (recebido.isEmpty) {
      throw const RejectedException(401, 'Login sem token na resposta.');
    }
    token = recebido;
    return recebido;
  }

  Future<Conta> consultarConta(int agencia, int id) async {
    final dados = await _enviar(agencia, '/contas/$id');
    return Conta.fromJson(dados);
  }

  Future<ResultadoSincronizacao> sincronizar(
    int agencia,
    OperacaoLocal operacao,
  ) async {
    final dados = await _enviar(
      agencia,
      '/contas/${operacao.idConta}/sincronizar',
      corpo: operacao.corpoSincronizacao(),
    );
    final conta = dados['contaAtual'];
    final vetor = dados['vetorAtual'] as List? ?? const [];
    return ResultadoSincronizacao(
      conta: conta is Map
          ? Conta.fromJson(Map<String, dynamic>.from(conta))
          : null,
      vetorAtual: vetor.map((e) => (e as num).toInt()).toList(),
    );
  }

  /// Consulta `/bully/lider` na primeira agência que responder.
  /// Ter rede não garante que a agência esteja de pé: por isso o laço.
  Future<EstadoLideranca?> lider() async {
    for (var agencia = 0; agencia < Config.agencias.length; agencia++) {
      try {
        final dados = await _enviar(
          agencia,
          '/bully/lider',
          autenticado: false,
        );
        final entradas = dados['historico'] as List? ?? const [];
        return EstadoLideranca(
          liderId: (dados['liderAtual'] as num?)?.toInt(),
          historico: entradas
              .whereType<Map>()
              .map(
                (item) => TransicaoLideranca.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList(growable: false),
        );
      } on OfflineException {
        continue;
      } on RejectedException {
        continue;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>> _enviar(
    int agencia,
    String rota, {
    Map<String, dynamic>? corpo,
    bool autenticado = true,
  }) async {
    final uri = Uri.parse('${Config.agencias[agencia]}$rota');
    final headers = {
      'Content-Type': 'application/json',
      if (autenticado && token != null) 'Authorization': 'Bearer $token',
    };

    final http.Response resposta;
    try {
      final pedido = corpo == null
          ? http.get(uri, headers: headers)
          : http.post(uri, headers: headers, body: jsonEncode(corpo));
      resposta = await pedido.timeout(timeout);
    } on TimeoutException {
      throw const OfflineException(
        'A agência demorou demais para responder. A operação continua na fila.',
      );
    } on http.ClientException catch (e) {
      throw OfflineException('Sem conexão com a agência (${e.message}).');
    } catch (_) {
      throw const OfflineException(
        'Sem conexão com a agência. A operação continua na fila.',
      );
    }

    if (resposta.statusCode >= 500) {
      throw OfflineException(
        'Agência indisponível (HTTP ${resposta.statusCode}). '
        'Tentaremos de novo em instantes.',
      );
    }

    Map<String, dynamic> dados;
    try {
      dados = Map<String, dynamic>.from(jsonDecode(resposta.body) as Map);
    } catch (_) {
      dados = {};
    }

    if (resposta.statusCode >= 400) {
      if (resposta.statusCode == 401) token = null;
      throw RejectedException(
        resposta.statusCode,
        _mensagem(resposta.statusCode, dados),
        dados,
      );
    }

    return dados;
  }

  String _mensagem(int status, Map<String, dynamic> dados) {
    if (status == 401) {
      return 'Sessão ausente ou expirada. Entre novamente; a fila foi preservada.';
    }
    final mensagem = dados['erro'] ?? dados['message'];
    if (mensagem is String && mensagem.isNotEmpty) return mensagem;
    return 'Operação recusada pela agência (HTTP $status).';
  }
}
