import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  testWidgets('Consulta a liderança e cai para a próxima agência', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var lider = 2;
    var primeiraCaiu = false;
    var consultouSegunda = false;

    final client = MockClient((req) async {
      final rota = req.url.path;
      if (rota == '/bully/lider') {
        if (primeiraCaiu && req.url.port == 4000) {
          throw http.ClientException('agência 0 fora do ar');
        }
        if (req.url.port == 4001) consultouSegunda = true;
        return respostaJson({
          'idAgencia': 1,
          'liderAtual': lider,
          'historico': [
            {'liderId': lider, 'ocorreuEm': '2026-11-15T17:00:00Z'},
          ],
        });
      }
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-teste'});
      }
      return respostaJson(contaJson(100));
    });

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);

      await tester.tap(find.byKey(const Key('aba-conta')));
      await tester.pumpAndSettle();
      expect(textoDoWidget(tester, 'lider-atual'), 'Agência 2');
      expect(find.text('Últimas lideranças'), findsOneWidget);
      expect(find.text('Agência 2 assumiu a liderança'), findsOneWidget);
      expect(consultouSegunda, isFalse);

      primeiraCaiu = true;
      lider = 1;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(consultouSegunda, isTrue);
      expect(textoDoWidget(tester, 'lider-atual'), 'Agência 1');
      expect(find.text('Agência 1 assumiu a liderança'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
