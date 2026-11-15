import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterbank/data/local_store.dart';
import 'package:flutterbank/models/conta.dart';
import 'package:flutterbank/models/identidade.dart';
import 'package:flutterbank/models/operacao.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _agencias = ['http://a', 'http://b', 'http://c'];
const _identidade = Identidade(usuario: 'teste', contaId: 300);
const _conta = Conta(
  id: 300,
  nomeAluno: 'Aluno Teste',
  saldo: 123.45,
  vetorAtual: [2, 1, 0],
);
const _operacao = OperacaoLocal(
  operacaoId: 'op-1',
  idConta: 300,
  tipo: TipoOperacao.deposito,
  valor: 10,
  vetorConhecido: [1, 0, 0],
  criadaEm: 1000,
  tentativas: 2,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('salva e lê conta + fila juntas', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs, agencias: _agencias);

    await store.guardarIdentidade(_identidade);
    await store.salvar(
      _identidade,
      const SessaoLocal(conta: _conta, fila: [_operacao]),
    );

    final relido = LocalStore(prefs, agencias: _agencias);
    expect(relido.ultimaIdentidade(), _identidade);

    final sessao = relido.carregar(_identidade);
    expect(sessao.conta, isNotNull);
    expect(sessao.conta!.saldo, 123.45);
    expect(sessao.conta!.vetorAtual, [2, 1, 0]);
    expect(sessao.fila, hasLength(1));
    expect(sessao.fila.single.operacaoId, 'op-1');
    expect(sessao.fila.single.valor, 10);
    expect(sessao.fila.single.tentativas, 2);
  });

  test('migra a fila salva no formato antigo', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final chaveAntiga = 'iceibank:${_agencias.join(',')}:teste:300';
    await prefs.setString(
      chaveAntiga,
      jsonEncode({
        'conta': _conta.toJson(),
        'fila': [_operacao.toJson()],
      }),
    );

    final sessao = LocalStore(prefs, agencias: _agencias).carregar(_identidade);
    expect(sessao.conta!.id, 300);
    expect(sessao.fila.single.operacaoId, 'op-1');
  });

  test('cache corrompido não impede o app de abrir', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs, agencias: _agencias);
    await prefs.setString(
      'iceibank:v2:${_agencias.join(',')}:teste:300',
      'isto não é json',
    );

    final sessao = store.carregar(_identidade);
    expect(sessao.conta, isNull);
    expect(sessao.fila, isEmpty);
  });
}
