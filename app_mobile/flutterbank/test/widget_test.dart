import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  testWidgets('Primeiro acesso mostra o login, nunca o saldo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);
    await abrirApp(tester);

    expect(find.text('ICEIBank'), findsWidgets);
    expect(find.byKey(const Key('campo-usuario')), findsOneWidget);
    expect(find.byKey(const Key('campo-senha')), findsOneWidget);
    expect(find.byKey(const Key('campo-conta')), findsOneWidget);
    expect(find.byKey(const Key('botao-entrar')), findsOneWidget);
    expect(find.textContaining('Saldo confirmado'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Falha de rede no login mantém a tela e explica o motivo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    final client = MockClient((_) async {
      throw http.ClientException('sem rede');
    });

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);

      expect(find.byKey(const Key('campo-senha')), findsOneWidget);
      expect(find.textContaining('Sem conexão com a agência'), findsOneWidget);
      expect(find.textContaining('Saldo confirmado'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
