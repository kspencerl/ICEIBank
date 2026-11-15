import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/conta.dart';
import '../models/identidade.dart';
import '../models/operacao.dart';

/// Tudo que este aparelho guarda para um usuário: a última conta confirmada
/// e a fila de operações que ainda não chegaram à agência.
class SessaoLocal {
  const SessaoLocal({this.conta, this.fila = const []});

  final Conta? conta;
  final List<OperacaoLocal> fila;
}

/// Persistência local em `shared_preferences` (JSON).
///
/// A gravação é uma única string: conta e fila sempre são salvas juntas,
/// como uma "transação" — fechar o app no meio nunca deixa uma sem a outra.
///
/// As chaves são separadas por usuário, conta e URLs das agências. Também
/// lemos o formato antigo (`iceibank:<urls>:<usuario>:<conta>`) para não
/// perder filas criadas por versões anteriores do app.
class LocalStore {
  LocalStore(this._prefs, {List<String>? agencias})
    : _agencias = agencias ?? Config.agencias;

  final SharedPreferences _prefs;
  final List<String> _agencias;

  String get _base => 'iceibank:v2:${_agencias.join(',')}';

  String _chave(Identidade identidade) =>
      '$_base:${identidade.usuario}:${identidade.contaId}';

  String _chaveLegada(Identidade identidade) =>
      'iceibank:${_agencias.join(',')}:${identidade.usuario}:${identidade.contaId}';

  Identidade? ultimaIdentidade() {
    final bruto =
        _prefs.getString('$_base:ultima') ??
        _prefs.getString('ultima-conta:${_agencias.join(',')}');
    if (bruto == null) return null;
    try {
      return Identidade.fromJson(
        Map<String, dynamic>.from(jsonDecode(bruto) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> guardarIdentidade(Identidade identidade) async {
    final ok = await _prefs.setString(
      '$_base:ultima',
      jsonEncode(identidade.toJson()),
    );
    if (!ok) {
      throw StateError('Não foi possível guardar a conta neste aparelho.');
    }
  }

  SessaoLocal carregar(Identidade identidade) {
    final bruto =
        _prefs.getString(_chave(identidade)) ??
        _prefs.getString(_chaveLegada(identidade));
    if (bruto == null) return const SessaoLocal();
    try {
      final dados = Map<String, dynamic>.from(jsonDecode(bruto) as Map);
      final conta = dados['conta'];
      final fila = dados['fila'] as List? ?? const [];
      return SessaoLocal(
        conta: conta is Map
            ? Conta.fromJson(Map<String, dynamic>.from(conta))
            : null,
        fila: fila
            .whereType<Map>()
            .map(
              (item) => OperacaoLocal.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
      );
    } catch (_) {
      // Cache corrompido não pode impedir o app de abrir.
      return const SessaoLocal();
    }
  }

  Future<void> salvar(Identidade identidade, SessaoLocal sessao) async {
    final ok = await _prefs.setString(
      _chave(identidade),
      jsonEncode({
        'versao': 2,
        'conta': sessao.conta?.toJson(),
        'fila': sessao.fila.map((op) => op.toJson()).toList(),
      }),
    );
    if (!ok) {
      throw StateError('Não foi possível salvar a operação no dispositivo.');
    }
  }
}
