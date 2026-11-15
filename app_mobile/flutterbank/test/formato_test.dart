import 'package:flutter_test/flutter_test.dart';
import 'package:flutterbank/utils/formato.dart';

void main() {
  test('formata moeda no padrão brasileiro', () {
    expect(formatarMoeda(0), 'R\$ 0,00');
    expect(formatarMoeda(10), 'R\$ 10,00');
    expect(formatarMoeda(1234.56), 'R\$ 1.234,56');
    expect(formatarMoeda(1234567.8), 'R\$ 1.234.567,80');
    expect(formatarMoeda(-45.5), '-R\$ 45,50');
  });

  test('lê valores com vírgula ou ponto', () {
    expect(lerValor('10'), 10);
    expect(lerValor('10,50'), 10.5);
    expect(lerValor('1.234,56'), 1234.56);
    expect(lerValor('1234.56'), 1234.56);
    expect(lerValor('R\$ 25,00'), 25);
    expect(lerValor(''), isNull);
    expect(lerValor('abc'), isNull);
  });

  test('iniciais e horário curto', () {
    expect(iniciais('Ana Beatriz'), 'AB');
    expect(iniciais('Ana'), 'A');
    expect(iniciais('  '), '?');

    final agora = DateTime(2026, 11, 14, 18, 30);
    expect(
      horarioCurto(
        DateTime(2026, 11, 14, 14, 5).millisecondsSinceEpoch,
        agora: agora,
      ),
      '14:05',
    );
    expect(
      horarioCurto(
        DateTime(2026, 10, 2, 9, 7).millisecondsSinceEpoch,
        agora: agora,
      ),
      '02/10 · 09:07',
    );
  });
}
