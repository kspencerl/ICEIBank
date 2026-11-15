/// Quem está usando o app neste aparelho.
///
/// A fila e o cache são separados por usuário + conta + endereços das
/// agências: trocar de conta nunca mistura operações.
class Identidade {
  const Identidade({required this.usuario, required this.contaId});

  final String usuario;
  final int contaId;

  Map<String, dynamic> toJson() => {'usuario': usuario, 'id': contaId};

  factory Identidade.fromJson(Map<String, dynamic> json) => Identidade(
    usuario: json['usuario'] as String? ?? '',
    contaId: (json['id'] as num?)?.toInt() ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      other is Identidade &&
      other.usuario == usuario &&
      other.contaId == contaId;

  @override
  int get hashCode => Object.hash(usuario, contaId);
}
