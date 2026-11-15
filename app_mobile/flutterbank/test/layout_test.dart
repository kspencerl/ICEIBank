import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  testWidgets('As três abas cabem em uma tela estreita de 360 dp', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // 720 px físicos / 2.0 = 360 dp de largura, como um celular comum.
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final client = MockClient((req) async {
      final rota = req.url.path;
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-teste'});
      }
      if (rota == '/bully/lider') {
        return respostaJson({'idAgencia': 0, 'liderAtual': 2});
      }
      return respostaJson(contaJson(100));
    });

    await http.runWithClient(() async {
      await abrirApp(tester);
      expect(tester.takeException(), isNull, reason: 'tela de login');

      await entrar(tester);
      expect(tester.takeException(), isNull, reason: 'aba Início');

      await tester.tap(find.byKey(const Key('aba-fila')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'aba Fila');
      expect(find.byKey(const Key('botao-sincronizar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('aba-conta')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'aba Conta');
      expect(textoDoWidget(tester, 'lider-atual'), 'Agência 2');

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
