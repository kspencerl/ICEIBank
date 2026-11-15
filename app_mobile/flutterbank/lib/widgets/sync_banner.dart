import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Faixa de contexto acima da lista. Mostra só o que exige ação agora:
/// sessão, conexão, revisão ou envio em andamento.
class SyncBanner extends StatelessWidget {
  const SyncBanner({
    super.key,
    required this.temSessao,
    required this.online,
    required this.sincronizando,
    required this.sessaoExpirada,
    required this.pendentes,
    required this.emRevisao,
    required this.onEntrar,
    required this.onFila,
    required this.onTentar,
  });

  final bool temSessao;
  final bool online;
  final bool sincronizando;
  final bool sessaoExpirada;
  final int pendentes;
  final int emRevisao;
  final VoidCallback onEntrar;
  final VoidCallback onFila;
  final VoidCallback onTentar;

  @override
  Widget build(BuildContext context) {
    final (
      IconData icone,
      String texto,
      Color cor,
      Color fundo,
      String? acao,
      VoidCallback? onAcao,
    ) = _conteudo();

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: texto.isEmpty
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                color: fundo,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: cor.withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  Icon(icone, size: 19, color: cor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      texto,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: cor,
                      ),
                    ),
                  ),
                  if (acao != null)
                    TextButton(
                      onPressed: onAcao,
                      style: TextButton.styleFrom(
                        foregroundColor: cor,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 34),
                      ),
                      child: Text(acao),
                    ),
                ],
              ),
            ),
    );
  }

  (IconData, String, Color, Color, String?, VoidCallback?) _conteudo() {
    if (sessaoExpirada) {
      return (
        Icons.lock_clock_rounded,
        'Sua sessão expirou. A fila e o cache foram preservados.',
        AppColors.red,
        AppColors.redSoft,
        'Entrar',
        onEntrar,
      );
    }
    if (!temSessao) {
      return (
        Icons.lock_outline_rounded,
        'Você está vendo os dados salvos no aparelho. Entre para sincronizar.',
        AppColors.amber,
        AppColors.amberSoft,
        'Entrar',
        onEntrar,
      );
    }
    if (emRevisao > 0) {
      return (
        Icons.error_outline_rounded,
        '$emRevisao ${emRevisao == 1 ? 'operação precisa' : 'operações precisam'} de revisão antes de continuar.',
        AppColors.red,
        AppColors.redSoft,
        'Ver fila',
        onFila,
      );
    }
    if (!online) {
      return (
        Icons.cloud_off_rounded,
        pendentes == 0
            ? 'Sem conexão com a agência. Você pode continuar usando o app.'
            : 'Sem conexão. $pendentes ${pendentes == 1 ? 'operação aguarda' : 'operações aguardam'} na fila.',
        AppColors.amber,
        AppColors.amberSoft,
        'Tentar',
        onTentar,
      );
    }
    if (pendentes > 0) {
      return (
        Icons.sync_rounded,
        sincronizando
            ? 'Sincronizando $pendentes ${pendentes == 1 ? 'operação' : 'operações'}...'
            : '$pendentes ${pendentes == 1 ? 'operação na fila' : 'operações na fila'} para enviar.',
        AppColors.blue,
        AppColors.blueSoft,
        'Ver fila',
        onFila,
      );
    }
    return (
      Icons.check_circle_outline_rounded,
      '',
      AppColors.mint,
      AppColors.mintSoft,
      null,
      null,
    );
  }
}
