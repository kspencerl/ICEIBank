import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';
import 'soft_card.dart';
import 'tipos_operacao.dart';

/// Uma operação local, com valor, estado e (em conflito) o motivo da recusa.
class OperationTile extends StatelessWidget {
  const OperationTile({
    super.key,
    required this.operacao,
    this.onDescartar,
    this.compacto = false,
  });

  final OperacaoLocal operacao;
  final VoidCallback? onDescartar;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final tipo = operacao.tipo;
    final (cor, fundo) = coresDoEstado(operacao.estado);
    final revisar = operacao.estado == EstadoOperacao.revisar;

    return SoftCard(
      key: Key('operacao-${operacao.operacaoId}'),
      padding: EdgeInsets.all(compacto ? 14 : 16),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compacto ? 38 : 44,
                height: compacto ? 38 : 44,
                decoration: BoxDecoration(
                  color: fundoDoTipo(tipo),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  iconeDoTipo(tipo),
                  color: corDoTipo(tipo),
                  size: compacto ? 19 : 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tipo.nome +
                          (tipo == TipoOperacao.transferencia &&
                                  operacao.idDestino != null
                              ? ' · conta ${operacao.idDestino}'
                              : ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        horarioCurto(operacao.criadaEm),
                        operacao.estado.rotulo,
                        if (operacao.tentativas > 0)
                          '${operacao.tentativas} tentativa${operacao.tentativas == 1 ? '' : 's'}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${tipo.entrada ? '+' : '-'} ${formatarMoeda(operacao.valor)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: tipo.entrada ? AppColors.mint : AppColors.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  StatusPill(
                    label: operacao.estado.rotulo,
                    color: cor,
                    icon: iconeDoEstado(operacao.estado),
                  ),
                ],
              ),
            ],
          ),
          if (revisar) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: AppColors.redSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.red,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      operacao.erro ?? 'A agência recusou esta operação. Revise antes de continuar.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Color(0xFF8F1D17),
                      ),
                    ),
                  ),
                  if (onDescartar != null)
                    TextButton(
                      key: Key('descartar-${operacao.operacaoId}'),
                      onPressed: onDescartar,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.red,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: const Text('Descartar'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
