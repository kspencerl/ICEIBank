import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  testWidgets('UI otimista: saldo previsto aparece antes da resposta', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var saldo = 100.0;
    var sincronizacoes = 0;
    Map<String, dynamic>? corpoEnviado;
    final liberar = Completer<void>();

    final client = MockClient((req) async {
      final rota = req.url.path;
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-teste'});
      }
      if (rota == '/bully/lider') {
        return respostaJson({'idAgencia': 0, 'liderAtual': 2});
      }
      if (rota.endsWith('/sincronizar')) {
        sincronizacoes++;
        corpoEnviado = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        await liberar.future;
        saldo = 110;
        return respostaJson({
          'operacaoId': corpoEnviado!['operacaoId'],
          'vetorAtual': [2, 0, 0],
          'contaAtual': contaJson(110, vetor: const [2, 0, 0]),
        });
      }
      return respostaJson(contaJson(saldo));
    });

    await http.runWithClient(() async {
      await abrirApp(tester);
      await entrar(tester);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');

      await depositar(tester, '10', aguardar: false);

      // A agência ainda não respondeu, mas o app já mostra o efeito.
      expect(sincronizacoes, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');
      expect(textoDoWidget(tester, 'saldo-provisorio'), 'Previsto R\$ 110,00');
      expect(find.textContaining('1 operação local'), findsOneWidget);
      expect(corpoEnviado, isNotNull);
      expect(corpoEnviado!['tipo'], 'DEPOSITO');
      expect(corpoEnviado!['valor'], 10.0);
      expect(corpoEnviado!['vetorConhecido'], [1, 0, 0]);

      final prefs = await SharedPreferences.getInstance();
      final persistido = valorPersistido(
        prefs.getKeys().map((chave) => prefs.getString(chave) ?? ''),
        'operacaoId',
      );
      expect(persistido, isNotNull);

      liberar.complete();
      await tester.pumpAndSettle();

      expect(sincronizacoes, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 110,00');
      expect(find.byKey(const Key('saldo-provisorio')), findsNothing);
      expect(find.text('Tudo sincronizado'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });

  testWidgets('Offline: guarda a operação e envia ao reconectar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var conectado = true;
    var saldo = 100.0;
    var aplicacoes = 0;

    final client = MockClient((req) async {
      if (!conectado) {
        throw http.ClientException('sem rede');
      }
      final rota = req.url.path;
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-teste'});
      }
      if (rota == '/bully/lider') {
        return respostaJson({'idAgencia': 0, 'liderAtual': 2});
      }
      if (rota.endsWith('/sincronizar')) {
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
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');

      conectado = false;
      await depositar(tester, '10', aguardar: false);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(aplicacoes, 0);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');
      expect(textoDoWidget(tester, 'saldo-provisorio'), 'Previsto R\$ 110,00');
      expect(find.textContaining('Sem conexão'), findsWidgets);

      await tester.tap(find.byKey(const Key('aba-fila')));
      await tester.pumpAndSettle();
      expect(textoDoWidget(tester, 'fila-contador'), '1');
      expect(find.text('Depósito'), findsOneWidget);

      await tester.tap(find.byKey(const Key('aba-inicio')));
      await tester.pumpAndSettle();

      conectado = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(aplicacoes, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 110,00');
      expect(find.byKey(const Key('saldo-provisorio')), findsNothing);
      expect(find.text('Tudo sincronizado'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });

  testWidgets('Cache: reabre sem sessão e retoma a fila após novo login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usarTelaGrande(tester);

    var conectado = true;
    var saldo = 100.0;
    var aplicacoes = 0;

    final client = MockClient((req) async {
      if (!conectado) {
        throw http.ClientException('sem rede');
      }
      final rota = req.url.path;
      if (rota == '/auth/login') {
        return respostaJson({'token': 'token-teste'});
      }
      if (rota == '/bully/lider') {
        return respostaJson({'idAgencia': 0, 'liderAtual': 2});
      }
      if (rota.endsWith('/sincronizar')) {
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
      conectado = false;
      await depositar(tester, '10', aguardar: false);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Fecha o app: o token fica só na memória, conta e fila ficam no disco.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await abrirApp(tester);

      expect(find.byKey(const Key('campo-senha')), findsNothing);
      expect(find.text('Sem sessão'), findsOneWidget);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 100,00');
      expect(textoDoWidget(tester, 'saldo-provisorio'), 'Previsto R\$ 110,00');
      expect(
        find.textContaining('Você está vendo os dados salvos'),
        findsOneWidget,
      );

      conectado = true;
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('campo-senha')), findsOneWidget);

      await entrar(tester);
      expect(aplicacoes, 1);
      expect(textoDoWidget(tester, 'saldo-confirmado'), 'R\$ 110,00');
      expect(find.byKey(const Key('saldo-provisorio')), findsNothing);

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
