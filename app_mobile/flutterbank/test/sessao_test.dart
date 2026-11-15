import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  testWidgets('401: encerra a sessão sem perder a fila e permite reentrar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var expirado = true;
    var aplicacoes = 0;
    var saldo = 100.0;

    final client = MockClient((req) async {
      final rota = req.url.path;
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-novo'});
      }
      if (rota == '/bully/lider') {
        return respostaJson({'idAgencia': 0, 'liderAtual': 2});
      }
      if (rota.endsWith('/sincronizar')) {
        if (expirado) {
          return respostaJson({'erro': 'Sessão expirada.'}, 401);
        }
        aplicacoes++;
        saldo = 110;
        return respostaJson({
          'operacaoId': 'op',
          'vetorAtual': [2, 0, 0],
          'contaAtual': contaJson(110, vetor: const [2, 0, 0]),
        });
      }
      return respostaJson(contaJson(saldo));
    });

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);

      await depositar(tester, '10');
      await tester.pumpAndSettle();

      expect(aplicacoes, 0);
      expect(find.textContaining('Sua sessão expirou'), findsOneWidget);
      expect(find.text('Sem sessão'), findsOneWidget);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');
      expect(textoDoWidget(tester, 'saldo-provisorio'), 'Previsto R\$ 110,00');

      await tester.tap(find.byKey(const Key('aba-fila')));
      await tester.pumpAndSettle();
      expect(textoDoWidget(tester, 'fila-contador'), '1');

      expirado = false;
      await tester.tap(find.byKey(const Key('aba-inicio')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      await entrar(tester);

      expect(aplicacoes, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 110,00');
      expect(find.byKey(const Key('saldo-provisorio')), findsNothing);
      expect(find.textContaining('Sua sessão expirou'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
