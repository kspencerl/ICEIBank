import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

MockClient _clienteConflito({
  required int status,
  required Map<String, dynamic> corpoErro,
  required double Function() saldo,
  required void Function() aposConflito,
}) {
  return MockClient((req) async {
    final rota = req.url.path;
    if (rota == '/auth/login') {
      return respostaJson({'token': 'token-teste'});
    }
    if (rota == '/bully/lider') {
      return respostaJson({'idAgencia': 0, 'liderAtual': 2});
    }
    if (rota.endsWith('/sincronizar')) {
      aposConflito();
      return respostaJson(corpoErro, status);
    }
    return respostaJson(contaJson(saldo()));
  });
}

void main() {
  testWidgets('409: mostra o saldo real, para a fila e exige revisão', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var saldo = 100.0;
    var tentativas = 0;
    final client = _clienteConflito(
      status: 409,
      corpoErro: {
        'erro': 'Conflito: o estado da agência mudou. Revise a operação.',
        'vetorAtual': [2, 0, 0],
        'contaAtual': contaJson(150, vetor: const [2, 0, 0]),
      },
      saldo: () => saldo,
      aposConflito: () {
        tentativas++;
        saldo = 150;
      },
    );

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');

      await depositar(tester, '10');
      await tester.pumpAndSettle();

      expect(tentativas, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 150,00');
      expect(find.byKey(const Key('saldo-provisorio')), findsNothing);
      expect(find.textContaining('precisa de revisão'), findsWidgets);

      // O ciclo automático continua, mas a fila em revisão não é reenviada.
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(tentativas, 1);

      await tester.tap(find.byKey(const Key('aba-fila')));
      await tester.pumpAndSettle();
      expect(textoDoWidget(tester, 'fila-contador'), '1');
      expect(find.text('Depósito'), findsOneWidget);
      expect(find.textContaining('Revisar'), findsWidgets);

      await tester.tap(find.byKey(const Key('filtro-revisar')));
      await tester.pumpAndSettle();
      expect(find.text('Depósito'), findsOneWidget);

      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sairá do aparelho'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirmar-descarte')));
      await tester.pumpAndSettle();

      expect(tentativas, 1);
      expect(textoDoWidget(tester, 'fila-contador'), '0');
      expect(find.text('Nada neste filtro'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });

  testWidgets('400: recusa vira revisão e também bloqueia a fila', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var saldo = 100.0;
    var tentativas = 0;
    final client = _clienteConflito(
      status: 400,
      corpoErro: {'erro': 'Saldo insuficiente na agência.'},
      saldo: () => saldo,
      aposConflito: () => tentativas++,
    );

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);

      await depositar(tester, '10');
      await tester.pumpAndSettle();

      expect(tentativas, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');
      expect(find.textContaining('precisa de revisão'), findsWidgets);
      expect(
        find.textContaining('Saldo insuficiente na agência'),
        findsWidgets,
      );

      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(tentativas, 1);

      await tester.tap(find.byKey(const Key('aba-fila')));
      await tester.pumpAndSettle();
      expect(textoDoWidget(tester, 'fila-contador'), '1');
      expect(find.text('Depósito'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
