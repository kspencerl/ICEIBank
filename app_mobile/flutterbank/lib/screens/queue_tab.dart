import 'package:flutter/material.dart';

import '../models/operacao.dart';
import '../repository/bank_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';
import '../widgets/operation_tile.dart';
import '../widgets/soft_card.dart';

/// Aba da OUTBOX: tudo que ainda não chegou à agência, com filtro e detalhes.
class QueueTab extends StatefulWidget {
  const QueueTab({
    super.key,
    required this.repository,
    required this.onEntrar,
    required this.onAtualizar,
  });

  final BankRepository repository;
  final VoidCallback onEntrar;
  final Future<void> Function() onAtualizar;

  @override
  State<QueueTab> createState() => _QueueTabState();
}

class _QueueTabState extends State<QueueTab> {
  EstadoOperacao? _filtro;

  Future<void> _descartar(OperacaoLocal op) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Descartar operação?'),
        content: Text(
          'A agência recusou ${op.tipo == TipoOperacao.transferencia ? 'esta' : 'este'} '
          '${op.tipo.nome.toLowerCase()}. O valor não será aplicado e a operação '
          'sairá do aparelho.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Manter'),
          ),
          FilledButton(
            key: const Key('confirmar-descarte'),
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final erro = await widget.repository.descartar(op);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          erro ?? 'Operação descartada. Nada foi aplicado na conta.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    final todas = repo.fila;
    final filtradas = _filtro == null
        ? todas
        : todas.where((op) => op.estado == _filtro).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.blue,
        onRefresh: widget.onAtualizar,
        child: ListView(
          key: const Key('lista-fila'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
          children: [
            const Text(
              'Operações',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Acompanhe o envio e revise operações recusadas.',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
            ),
            const SizedBox(height: 18),
            _Resumo(
              repo: repo,
              onSincronizar: repo.sincronizarAgora,
              onEntrar: widget.onEntrar,
            ),
            if (repo.mensagemRede != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 17,
                      color: AppColors.amber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        repo.mensagemRede!,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Color(0xFF7A4B00),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            _Filtros(
              selecionado: _filtro,
              total: todas.length,
              pendentes: repo.pendentes,
              revisao: repo.emRevisao,
              onChanged: (valor) => setState(() => _filtro = valor),
            ),
            const SizedBox(height: 14),
            if (filtradas.isEmpty)
              SoftCard(
                radius: 22,
                child: EmptyState(
                  icon: _filtro == null
                      ? Icons.cloud_done_outlined
                      : Icons.filter_alt_off_outlined,
                  title: _filtro == null ? 'Fila vazia' : 'Nada neste filtro',
                  message: _filtro == null
                      ? 'Todas as operações registradas neste aparelho já foram confirmadas pela agência.'
                      : 'Troque o filtro para ver as outras operações da fila.',
                ),
              )
            else
              for (final op in filtradas) ...[
                OperationTile(
                  operacao: op,
                  onDescartar: op.estado == EstadoOperacao.revisar
                      ? () => _descartar(op)
                      : null,
                ),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 8),
            const _Explicacao(),
          ],
        ),
      ),
    );
  }
}

class _Resumo extends StatelessWidget {
  const _Resumo({
    required this.repo,
    required this.onSincronizar,
    required this.onEntrar,
  });

  final BankRepository repo;
  final VoidCallback onSincronizar;
  final VoidCallback onEntrar;

  @override
  Widget build(BuildContext context) {
    final (cor, fundo, icone, titulo, detalhe) = _estado();
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: fundo,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icone, color: cor, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalhe,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: repo.online ? 'Online' : 'Offline',
                color: repo.online ? AppColors.mint : AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            children: [
              _Numero(
                valor: '${repo.fila.length}',
                rotulo: 'na fila',
                chave: 'fila-contador',
              ),
              _Numero(valor: '${repo.pendentes}', rotulo: 'pendentes'),
              _Numero(valor: '${repo.emRevisao}', rotulo: 'revisar'),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              key: const Key('botao-sincronizar'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              onPressed: repo.temSessao && !repo.sincronizando
                  ? onSincronizar
                  : (repo.temSessao ? null : onEntrar),
              icon: repo.sincronizando
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      repo.temSessao ? Icons.sync_rounded : Icons.login_rounded,
                    ),
              label: Text(
                repo.sincronizando
                    ? 'Enviando'
                    : repo.temSessao
                    ? 'Sincronizar'
                    : 'Entrar',
              ),
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color, IconData, String, String) _estado() {
    if (!repo.temSessao) {
      return (
        AppColors.amber,
        AppColors.amberSoft,
        Icons.lock_outline_rounded,
        'Sessão necessária',
        'Cache e fila preservados; entre para enviar.',
      );
    }
    if (!repo.online) {
      return (
        AppColors.amber,
        AppColors.amberSoft,
        Icons.cloud_off_rounded,
        'Sem conexão',
        'Tentando de novo com espera crescente (2 s, 4 s, 8 s...).',
      );
    }
    if (repo.emRevisao > 0) {
      return (
        AppColors.red,
        AppColors.redSoft,
        Icons.error_outline_rounded,
        'Revisão pendente',
        'A fila para até você descartar ou refazer a operação.',
      );
    }
    if (repo.sincronizando) {
      return (
        AppColors.blue,
        AppColors.blueSoft,
        Icons.sync_rounded,
        'Sincronizando',
        'Enviando a fila em ordem e atualizando o saldo.',
      );
    }
    return (
      AppColors.mint,
      AppColors.mintSoft,
      Icons.cloud_done_rounded,
      'Tudo em dia',
      repo.ultimaSincronizacao == null
          ? 'Nenhuma operação pendente.'
          : 'Última confirmação às ${horarioCurto(repo.ultimaSincronizacao!.millisecondsSinceEpoch)}.',
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.valor, required this.rotulo, this.chave});

  final String valor;
  final String rotulo;
  final String? chave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            valor,
            key: chave == null ? null : Key(chave!),
            style: const TextStyle(
              fontSize: 20,
              height: 1,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            rotulo,
            style: const TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _Filtros extends StatelessWidget {
  const _Filtros({
    required this.selecionado,
    required this.total,
    required this.pendentes,
    required this.revisao,
    required this.onChanged,
  });

  final EstadoOperacao? selecionado;
  final int total;
  final int pendentes;
  final int revisao;
  final ValueChanged<EstadoOperacao?> onChanged;

  @override
  Widget build(BuildContext context) {
    final itens = <(String, EstadoOperacao?, int, String)>[
      ('Todas', null, total, 'todas'),
      ('Pendentes', EstadoOperacao.pendente, pendentes, 'pendentes'),
      ('Revisar', EstadoOperacao.revisar, revisao, 'revisar'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEFF5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final (rotulo, valor, quantidade, chave) in itens)
            Expanded(
              child: GestureDetector(
                key: Key('filtro-$chave'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(valor),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: selecionado == valor
                        ? Colors.white
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: selecionado == valor
                        ? const [
                            BoxShadow(
                              color: Color(0x14101828),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$rotulo${quantidade > 0 ? ' · $quantidade' : ''}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selecionado == valor
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selecionado == valor
                          ? AppColors.ink
                          : AppColors.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Explicacao extends StatelessWidget {
  const _Explicacao();

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      radius: 20,
      color: const Color(0xFFF9FAFD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.school_outlined, size: 18, color: AppColors.blue),
              SizedBox(width: 8),
              Text(
                'Como o offline-first decide',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _linha(
            'Falha de rede ou 5xx',
            'mantém na fila e tenta de novo com backoff exponencial.',
          ),
          _linha(
            'Recusa 4xx',
            'para a fila e marca a operação como "Revisar".',
          ),
          _linha(
            'Conflito 409',
            'mostra o saldo real da agência e não reaplica sozinho.',
          ),
        ],
      ),
    );
  }

  Widget _linha(String titulo, String texto) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.inkFaint,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$titulo: ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: texto),
                ],
              ),
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
