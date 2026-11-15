import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../theme/app_theme.dart';
import 'tipos_operacao.dart';

/// Três atalhos grandes, no estilo de "ações rápidas" do iOS.
class QuickActions extends StatelessWidget {
  const QuickActions({
    super.key,
    required this.onSelecionar,
    this.habilitado = true,
  });

  final ValueChanged<TipoOperacao> onSelecionar;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final tipo in TipoOperacao.values) ...[
          if (tipo != TipoOperacao.values.first) const SizedBox(width: 10),
          Expanded(
            child: _Acao(
              tipo: tipo,
              habilitado: habilitado,
              onTap: () => onSelecionar(tipo),
            ),
          ),
        ],
      ],
    );
  }
}

class _Acao extends StatelessWidget {
  const _Acao({
    required this.tipo,
    required this.habilitado,
    required this.onTap,
  });

  final TipoOperacao tipo;
  final bool habilitado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cor = corDoTipo(tipo);
    final fundo = fundoDoTipo(tipo);
    return Opacity(
      opacity: habilitado ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('acao-${tipo.codigo.toLowerCase()}'),
          borderRadius: BorderRadius.circular(20),
          onTap: habilitado ? onTap : null,
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A101828),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: fundo,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(iconeDoTipo(tipo), color: cor, size: 22),
                ),
                const SizedBox(height: 9),
                Text(
                  tipo.acao,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
