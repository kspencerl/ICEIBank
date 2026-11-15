class Config {
  static final agencias = const String.fromEnvironment(
    'AGENCIAS',
    defaultValue:
        'http://10.0.2.2:4000,http://10.0.2.2:4001,http://10.0.2.2:4002',
  ).split(',').map((url) => url.trim()).toList();
  static const atualizacao = Duration(seconds: 4);
  static const timeout = Duration(seconds: 3);
}
