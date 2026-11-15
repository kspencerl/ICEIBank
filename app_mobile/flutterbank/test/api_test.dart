import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterbank/data/api.dart';
import 'package:flutterbank/data/erros.dart';
import 'package:flutterbank/models/operacao.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'ajuda.dart';

OperacaoLocal _operacao({
  TipoOperacao tipo = TipoOperacao.deposito,
  int? idDestino,
}) => OperacaoLocal(
  operacaoId: 'op-1',
  idConta: contaTeste,
  tipo: tipo,
  valor: 25.5,
  idDestino: idDestino,
  vetorConhecido: const [1, 0, 0],
  criadaEm: 1,
);

void main() {
  test('login guarda o token em memória', () async {
    final client = MockClient((req) async {
      expect(req.url.path, '/auth/login');
      expect(jsonDecode(req.body), {'usuario': 'teste', 'senha': 'senha'});
      return respostaJson({'token': 'abc123'});
    });

    await http.runWithClient(() async {
      final api = BankApi();
      final token = await api.entrar(
        agencia: 0,
        usuario: 'teste',
        senha: 'senha',
      );
      expect(token, 'abc123');
      expect(api.token, 'abc123');
    }, () => client);
  });

  test('envia exatamente o contrato esperado pela agência', () async {
    final corpos = <Map<String, dynamic>>[];
    final client = MockClient((req) async {
      corpos.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
      return respostaJson({
        'vetorAtual': [2, 0, 0],
      });
    });

    await http.runWithClient(() async {
      final api = BankApi()..token = 'token';
      await api.sincronizar(0, _operacao());
      await api.sincronizar(
        0,
        _operacao(tipo: TipoOperacao.transferencia, idDestino: 301),
      );
    }, () => client);

    expect(corpos[0], {
      'operacaoId': 'op-1',
      'tipo': 'DEPOSITO',
      'valor': 25.5,
      'vetorConhecido': [1, 0, 0],
    });
    expect(corpos[1]['tipo'], 'TRANSFERENCIA');
    expect(corpos[1]['idDestino'], 301);
  });

  test('409 vira RejectedException com contaAtual para revisão', () async {
    final client = MockClient((req) async {
      return respostaJson({
        'erro': 'Estado alterado',
        'vetorAtual': [2, 0, 0],
        'contaAtual': contaJson(150, vetor: const [2, 0, 0]),
      }, 409);
    });

    await http.runWithClient(() async {
      final api = BankApi()..token = 'token';
      try {
        await api.sincronizar(0, _operacao());
        fail('deveria lancar RejectedException');
      } on RejectedException catch (e) {
        expect(e.status, 409);
        expect(e.conflito, isTrue);
        expect(e.dados['contaAtual'], isA<Map>());
        expect((e.dados['contaAtual'] as Map)['saldo'], 150);
      }
    }, () => client);
  });

  test('401 limpa o token e marca a sessão como expirada', () async {
    final client = MockClient((_) async {
      return respostaJson({'erro': 'Sessão expirada.'}, 401);
    });

    await http.runWithClient(() async {
      final api = BankApi()..token = 'token-antigo';
      try {
        await api.consultarConta(0, contaTeste);
        fail('deveria lancar RejectedException');
      } on RejectedException catch (e) {
        expect(e.sessaoExpirada, isTrue);
        expect(api.token, isNull);
      }
    }, () => client);
  });

  test('5xx vira OfflineException para tentar de novo depois', () async {
    final client = MockClient((_) async {
      return respostaJson({'erro': 'indisponível'}, 503);
    });

    await http.runWithClient(() async {
      final api = BankApi()..token = 'token';
      expect(
        () => api.consultarConta(0, contaTeste),
        throwsA(isA<OfflineException>()),
      );
    }, () => client);
  });
}
