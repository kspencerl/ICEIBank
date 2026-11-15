import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterbank/main.dart';
import 'package:http/http.dart' as http;

/// Dados usados por todos os testes de interface.
const usuarioTeste = 'teste';
const senhaTeste = 'senha';
const contaTeste = 300;

Map<String, dynamic> contaJson(
  double saldo, {
  List<int> vetor = const [1, 0, 0],
}) => {
  'id': contaTeste,
  'nomeAluno': 'Aluno Teste',
  'saldo': saldo,
  'vetorAtual': vetor,
};

http.Response respostaJson(Object corpo, [int status = 200]) => http.Response(
  jsonEncode(corpo),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

/// A tela padrão dos testes (800x600) corta o botão de login e as ações
/// rápidas. Uma tela alta deixa o fluxo inteiro visível e estável.
void usarTelaGrande(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> abrirApp(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
}

Future<void> entrar(
  WidgetTester tester, {
  String usuario = usuarioTeste,
  String senha = senhaTeste,
  int conta = contaTeste,
}) async {
  await tester.enterText(find.byKey(const Key('campo-usuario')), usuario);
  await tester.enterText(find.byKey(const Key('campo-senha')), senha);
  await tester.enterText(find.byKey(const Key('campo-conta')), '$conta');
  await tester.ensureVisible(find.byKey(const Key('botao-entrar')));
  await tester.tap(find.byKey(const Key('botao-entrar')));
  await tester.pumpAndSettle();
}

/// Abre a folha de operação e confirma um depósito.
///
/// Com [aguardar] falso, usa pumps fixos: serve para inspecionar a UI
/// otimista enquanto a requisição ainda está pendente.
Future<void> depositar(
  WidgetTester tester,
  String valor, {
  bool aguardar = true,
}) async {
  await tester.ensureVisible(find.byKey(const Key('acao-deposito')));
  await tester.tap(find.byKey(const Key('acao-deposito')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('campo-valor')), valor);
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('confirmar-operacao')));
  await tester.tap(find.byKey(const Key('confirmar-operacao')));
  if (aguardar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
  }
}

String textoDoWidget(WidgetTester tester, String chave) =>
    tester.widget<Text>(find.byKey(Key(chave))).data ?? '';

String? valorPersistido(Iterable<String> valores, String trecho) {
  for (final valor in valores) {
    if (valor.contains(trecho)) return valor;
  }
  return null;
}
