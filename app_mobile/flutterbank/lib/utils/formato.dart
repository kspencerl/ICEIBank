/// Formatação de valores, horários e nomes no padrão brasileiro.
///
/// Sem dependência de `intl`: o app inteiro usa estas funções para manter
/// o mesmo formato de moeda em qualquer tela.
String formatarMoeda(double valor, {bool comSimbolo = true}) {
  final negativo = valor < 0;
  final centavos = (valor.abs() * 100).round();
  final inteiros = (centavos ~/ 100).toString();
  final resto = (centavos % 100).toString().padLeft(2, '0');

  final grupos = <String>[];
  var restante = inteiros;
  while (restante.length > 3) {
    grupos.insert(0, restante.substring(restante.length - 3));
    restante = restante.substring(0, restante.length - 3);
  }
  grupos.insert(0, restante);

  final numero = '${grupos.join('.')},$resto';
  final prefixo = comSimbolo ? 'R\$ ' : '';
  return '${negativo ? '-' : ''}$prefixo$numero';
}

/// "Ana Beatriz" -> "AB" (para o avatar do perfil).
String iniciais(String? nome) {
  final partes = (nome ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) return partes.first.characters1;
  return '${partes.first.characters1}${partes.last.characters1}';
}

extension on String {
  String get characters1 => isEmpty ? '' : substring(0, 1).toUpperCase();
}

/// Saudação de acordo com a hora do aparelho.
String saudacao(DateTime agora) {
  if (agora.hour < 12) return 'Bom dia';
  if (agora.hour < 18) return 'Boa tarde';
  return 'Boa noite';
}

/// "14:32" para operações de hoje; "12/11 · 14:32" para as antigas.
String horarioCurto(int millis, {DateTime? agora}) {
  final quando = DateTime.fromMillisecondsSinceEpoch(millis);
  final hoje = agora ?? DateTime.now();
  String dois(int valor) => valor.toString().padLeft(2, '0');
  final hora = '${dois(quando.hour)}:${dois(quando.minute)}';
  final mesmoDia =
      quando.year == hoje.year &&
      quando.month == hoje.month &&
      quando.day == hoje.day;
  if (mesmoDia) return hora;
  return '${dois(quando.day)}/${dois(quando.month)} · $hora';
}

/// Converte "1.234,56", "1234.56" ou "10" em double. Retorna null se inválido.
double? lerValor(String texto) {
  var limpo = texto.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (limpo.isEmpty) return null;
  if (limpo.contains(',')) {
    limpo = limpo.replaceAll('.', '').replaceAll(',', '.');
  }
  final valor = double.tryParse(limpo);
  if (valor == null || !valor.isFinite) return null;
  return valor;
}
