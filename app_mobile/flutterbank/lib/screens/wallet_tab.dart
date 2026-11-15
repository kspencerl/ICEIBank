import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../repository/bank_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';
import '../widgets/balance_card.dart';
import '../widgets/operation_tile.dart';
import '../widgets/quick_actions.dart';
import '../widgets/soft_card.dart';
import '../widgets/sync_banner.dart';

/// Aba inicial: cabeçalho, cartão de saldo, ações rápidas e últimas operações.
class WalletTab extends StatelessWidget {
  const WalletTab({
    super.key,
    required this.repository,
    required this.onOperar,
    required this.onEntrar,
    required this.onFila,
    required this.onConta,
    required this.onAtualizar,
  });

  final BankRepository repository;
  final ValueChanged<TipoOperacao> onOperar;
  final VoidCallback onEntrar;
  final VoidCallback onFila;
  final VoidCallback onConta;
  final Future<void> Function() onAtualizar;

  @override
  Widget build(BuildContext context) {
    final repo = repository;
    final nome = repo.conta?.nomeAluno.trim().isNotEmpty == true
        ? repo.conta!.nomeAluno.trim()
        : repo.identidade?.usuario ?? 'visitante';
    final primeiro = nome.split(RegExp(r'\s+')).first;
    final recentes = repo.fila.take(4).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.blue,
        onRefresh: onAtualizar,
        child: ListView(
          key: const Key('lista-inicio'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        saudacao(DateTime.now()),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        primeiro,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                _BotaoTopo(
                  key: const Key('abrir-fila'),
                  icone: Icons.cloud_sync_outlined,
                  contador: repo.fila.length,
                  alerta: repo.emRevisao > 0,
                  onTap: onFila,
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  key: const Key('abrir-conta'),
                  onTap: onConta,
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4C8DFF), Color(0xFF0A5BEF)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33204E9E),
                          blurRadius: 14,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      iniciais(nome),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            BalanceCard(
              confirmado: repo.saldoConfirmado,
              provisorio: repo.saldoProvisorio,
              pendentes: repo.pendentes,
              emRevisao: repo.emRevisao,
              online: repo.online,
              sincronizando: repo.sincronizando,
              temSessao: repo.temSessao,
              agencia: repo.agencia,
              lider: repo.lider,
            ),
            const SizedBox(height: 14),
            SyncBanner(
              temSessao: repo.temSessao,
              online: repo.online,
              sincronizando: repo.sincronizando,
              sessaoExpirada: repo.sessaoExpirada,
              pendentes: repo.pendentes,
              emRevisao: repo.emRevisao,
              onEntrar: onEntrar,
              onFila: onFila,
              onTentar: () => repo.sincronizarAgora(),
            ),
            const SizedBox(height: 22),
            const SectionTitle(title: 'Atalhos'),
            const SizedBox(height: 12),
            QuickActions(
              onSelecionar: onOperar,
              habilitado: repo.conta != null && !repo.entrando,
            ),
            const SizedBox(height: 26),
            SectionTitle(
              title: 'Atividade',
              subtitle: repo.fila.isEmpty
                  ? 'Nenhuma operação aguardando envio.'
                  : '${repo.fila.length} ${repo.fila.length == 1 ? 'operação local' : 'operações locais'} · mais recente primeiro',
              actionLabel: repo.fila.isEmpty ? null : 'Ver fila',
              onAction: onFila,
            ),
            const SizedBox(height: 12),
            if (recentes.isEmpty)
              SoftCard(
                radius: 22,
                child: _TudoEmDia(ultima: repo.ultimaSincronizacao),
              )
            else
              for (final op in recentes) ...[
                OperationTile(
                  operacao: op,
                  compacto: true,
                  onDescartar: op.estado == EstadoOperacao.revisar
                      ? () async {
                          final erro = await repo.descartar(op);
                          if (erro != null && context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(erro)));
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _TudoEmDia extends StatelessWidget {
  const _TudoEmDia({this.ultima});

  final DateTime? ultima;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.mintSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.check_rounded,
            color: AppColors.mint,
            size: 25,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tudo sincronizado',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ultima == null
                    ? 'Nenhuma operação pendente neste aparelho.'
                    : 'Última confirmação às ${horarioCurto(ultima!.millisecondsSinceEpoch)}.',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            ],
          ),
        ),
        const Icon(Icons.verified_rounded, color: AppColors.mint, size: 20),
      ],
    );
  }
}

class _BotaoTopo extends StatelessWidget {
  const _BotaoTopo({
    super.key,
    required this.icone,
    required this.contador,
    required this.alerta,
    required this.onTap,
  });

  final IconData icone;
  final int contador;
  final bool alerta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icone, color: AppColors.ink, size: 23),
              if (contador > 0)
                Positioned(
                  top: 7,
                  right: 7,
                  child: Container(
                    width: 15,
                    height: 15,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: alerta ? AppColors.red : AppColors.amber,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      contador > 9 ? '9+' : '$contador',
                      style: const TextStyle(
                        fontSize: 7.5,
                        height: 1,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
