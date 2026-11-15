import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formato.dart';

/// O cartão principal do app: saldo confirmado, previsão com pendências,
/// estado da conexão e a agência líder.
class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.confirmado,
    required this.provisorio,
    required this.pendentes,
    required this.emRevisao,
    required this.online,
    required this.sincronizando,
    required this.temSessao,
    required this.agencia,
    required this.lider,
  });

  final double confirmado;
  final double provisorio;
  final int pendentes;
  final int emRevisao;
  final bool online;
  final bool sincronizando;
  final bool temSessao;
  final int agencia;
  final int? lider;

  @override
  Widget build(BuildContext context) {
    final statusLabel = !temSessao
        ? 'Sem sessão'
        : !online
        ? 'Offline'
        : sincronizando
        ? 'Sincronizando'
        : 'Online';
    final statusColor = !temSessao
        ? AppColors.amber
        : !online
        ? AppColors.amber
        : sincronizando
        ? const Color(0xFFCFE4FF)
        : const Color(0xFF7CF5CE);

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.balanceGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33204E9E),
            blurRadius: 32,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Brilhos decorativos (dão profundidade sem imagens).
            Positioned(
              top: -70,
              right: -50,
              child: _Brilho(
                tamanho: 210,
                cor: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            Positioned(
              bottom: -90,
              left: -40,
              child: _Brilho(
                tamanho: 220,
                cor: const Color(0xFF12E6C0).withValues(alpha: 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white70,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Saldo confirmado',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      _SeloStatus(label: statusLabel, cor: statusColor),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    formatarMoeda(confirmado),
                    key: const Key('saldo-confirmado'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.4,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (pendentes > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFFFD60A),
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Previsto ${formatarMoeda(provisorio)}',
                          key: const Key('saldo-provisorio'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '($pendentes ${pendentes == 1 ? 'pendente' : 'pendentes'})',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (emRevisao > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFFFB4AB),
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$emRevisao ${emRevisao == 1 ? 'operação precisa' : 'operações precisam'} de revisão',
                          style: const TextStyle(
                            color: Color(0xFFFFDAD6),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniInfo(
                          icone: Icons.account_balance_rounded,
                          titulo: 'Agência',
                          valor: '$agencia',
                        ),
                      ),
                      Expanded(
                        child: _MiniInfo(
                          icone: Icons.hub_rounded,
                          titulo: 'Líder',
                          valor: lider == null
                              ? '—'
                              : lider! < 0
                              ? 'eleição'
                              : 'agência $lider',
                        ),
                      ),
                      Expanded(
                        child: _MiniInfo(
                          icone: Icons.receipt_long_rounded,
                          titulo: 'Na fila',
                          valor: '$pendentes',
                          chave: 'fila-resumo',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Brilho extends StatelessWidget {
  const _Brilho({required this.tamanho, required this.cor});

  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
  );
}

class _SeloStatus extends StatelessWidget {
  const _SeloStatus({required this.label, required this.cor});

  final String label;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({
    required this.icone,
    required this.titulo,
    required this.valor,
    this.chave,
  });

  final IconData icone;
  final String titulo;
  final String valor;
  final String? chave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, color: Colors.white54, size: 13),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          valor,
          key: chave == null ? null : Key(chave!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
