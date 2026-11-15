import 'package:flutter/material.dart';

import '../config.dart';
import '../repository/bank_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';
import '../widgets/soft_card.dart';

/// Dados da conta e liderança atual das agências.
class AccountTab extends StatelessWidget {
  const AccountTab({
    super.key,
    required this.repository,
    required this.onEntrar,
  });

  final BankRepository repository;
  final VoidCallback onEntrar;

  @override
  Widget build(BuildContext context) {
    final nome = repository.conta?.nomeAluno.trim().isNotEmpty == true
        ? repository.conta!.nomeAluno.trim()
        : repository.identidade?.usuario ?? 'Sem sessão';
    final lider = repository.lider;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const Key('lista-conta'),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
        children: [
          const Text(
            'Conta',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: AppColors.blueSoft,
                  foregroundColor: AppColors.blue,
                  child: Text(
                    iniciais(nome),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Conta ${repository.identidade?.contaId ?? '—'} · Agência ${repository.agencia}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                if (repository.temSessao)
                  const Icon(
                    Icons.verified_rounded,
                    size: 19,
                    color: AppColors.mint,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Liderança',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('atualizar-lider'),
                      tooltip: 'Atualizar liderança',
                      visualDensity: VisualDensity.compact,
                      onPressed: repository.liderCarregando
                          ? null
                          : repository.atualizarLider,
                      icon: repository.liderCarregando
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 19),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        lider == null
                            ? 'Indisponível'
                            : lider < 0
                            ? 'Eleição em andamento'
                            : 'Agência $lider',
                        key: const Key('lider-atual'),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (lider != null && lider >= 0)
                      StatusPill(label: 'Líder atual', color: AppColors.mint),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < Config.agencias.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: i == lider
                                ? AppColors.blueSoft
                                : const Color(0xFFF5F6FA),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: i == lider
                                  ? AppColors.blue.withValues(alpha: .2)
                                  : AppColors.line,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Ag. $i',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: i == lider
                                      ? AppColors.blue
                                      : AppColors.inkSoft,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                i == lider ? 'Líder' : 'Agência',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: i == lider
                                      ? AppColors.blue
                                      : AppColors.inkFaint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (repository.historicoLideres.isNotEmpty) ...[
                  const SizedBox(height: 13),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  const Text(
                    'Últimas lideranças',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 7),
                  for (final transicao in repository.historicoLideres.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.history_rounded,
                            size: 15,
                            color: AppColors.inkFaint,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Agência ${transicao.liderId} assumiu a liderança',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${transicao.ocorreuEm.toLocal().hour.toString().padLeft(2, '0')}:${transicao.ocorreuEm.toLocal().minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (lider == null) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Não foi possível consultar as agências.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (repository.temSessao)
            OutlinedButton.icon(
              key: const Key('botao-sair'),
              onPressed: () {
                repository.sair();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Sessão encerrada. As operações salvas foram mantidas.',
                    ),
                  ),
                );
                onEntrar();
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sair da conta'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AppColors.inkSoft,
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            )
          else
            GradientButton(
              key: const Key('botao-entrar-conta'),
              label: 'Entrar para sincronizar',
              icon: Icons.login_rounded,
              onPressed: onEntrar,
            ),
        ],
      ),
    );
  }
}
