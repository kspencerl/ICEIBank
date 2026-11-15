import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models/operacao.dart';
import '../repository/bank_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/transaction_sheet.dart';
import 'account_tab.dart';
import 'login_screen.dart';
import 'queue_tab.dart';
import 'wallet_tab.dart';

/// Casca principal com as três abas e o ciclo de sincronização automática.
///
/// O ciclo roda a cada [Config.atualizacao]: atualiza a liderança e, se houver
/// sessão, tenta esvaziar a fila. Ao voltar para o app (onResume), tenta na hora.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.repository});

  final BankRepository repository;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _aba = 0;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  BankRepository get repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _ciclo);
    _timer = Timer.periodic(Config.atualizacao, (_) => _ciclo());
    WidgetsBinding.instance.addPostFrameCallback((_) => _ciclo());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _ciclo() {
    if (!mounted) return;
    repo.atualizarLider();
    if (repo.temSessao) {
      repo.sincronizarAgora();
    }
  }

  Future<void> _atualizarTudo() async {
    await repo.atualizarLider();
    await repo.sincronizarAgora();
  }

  Future<void> _abrirLogin() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: repo, primeiroAcesso: false),
      ),
    );
  }

  Future<void> _abrirOperacao(TipoOperacao tipo) async {
    if (repo.conta == null) {
      _avisar('Entre e carregue a conta antes de operar.');
      return;
    }
    final rascunho = await abrirNovaOperacao(
      context,
      inicial: tipo,
      saldoDisponivel: repo.saldoProvisorio,
    );
    if (rascunho == null || !mounted) return;

    final erro = await repo.registrar(
      tipo: rascunho.tipo,
      valor: rascunho.valor,
      idDestino: rascunho.idDestino,
    );
    if (!mounted) return;
    if (erro != null) {
      _avisar(erro);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${rascunho.tipo.nome} registrado. O saldo previsto já foi atualizado.',
        ),
      ),
    );
  }

  void _avisar(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: repo,
      builder: (context, _) {
        final paginas = [
          WalletTab(
            repository: repo,
            onOperar: _abrirOperacao,
            onEntrar: _abrirLogin,
            onFila: () => setState(() => _aba = 1),
            onConta: () => setState(() => _aba = 2),
            onAtualizar: _atualizarTudo,
          ),
          QueueTab(
            repository: repo,
            onEntrar: _abrirLogin,
            onAtualizar: _atualizarTudo,
          ),
          AccountTab(repository: repo, onEntrar: _abrirLogin),
        ];

        return Scaffold(
          extendBody: true,
          body: IndexedStack(index: _aba, children: paginas),
          bottomNavigationBar: _BarraInferior(
            aba: _aba,
            pendentes: repo.fila.length,
            revisao: repo.emRevisao,
            onMudar: (aba) => setState(() => _aba = aba),
          ),
        );
      },
    );
  }
}

class _BarraInferior extends StatelessWidget {
  const _BarraInferior({
    required this.aba,
    required this.pendentes,
    required this.revisao,
    required this.onMudar,
  });

  final int aba;
  final int pendentes;
  final int revisao;
  final ValueChanged<int> onMudar;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A101828),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            _ItemBarra(
              key: const Key('aba-inicio'),
              icone: Icons.account_balance_wallet_outlined,
              iconeAtivo: Icons.account_balance_wallet_rounded,
              rotulo: 'Início',
              ativo: aba == 0,
              onTap: () => onMudar(0),
            ),
            _ItemBarra(
              key: const Key('aba-fila'),
              icone: Icons.swap_vert_circle_outlined,
              iconeAtivo: Icons.swap_vert_circle_rounded,
              rotulo: 'Fila',
              ativo: aba == 1,
              contador: pendentes,
              alerta: revisao > 0,
              onTap: () => onMudar(1),
            ),
            _ItemBarra(
              key: const Key('aba-conta'),
              icone: Icons.person_outline_rounded,
              iconeAtivo: Icons.person_rounded,
              rotulo: 'Conta',
              ativo: aba == 2,
              onTap: () => onMudar(2),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemBarra extends StatelessWidget {
  const _ItemBarra({
    super.key,
    required this.icone,
    required this.iconeAtivo,
    required this.rotulo,
    required this.ativo,
    required this.onTap,
    this.contador = 0,
    this.alerta = false,
  });

  final IconData icone;
  final IconData iconeAtivo;
  final String rotulo;
  final bool ativo;
  final VoidCallback onTap;
  final int contador;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: ativo ? AppColors.blueSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    ativo ? iconeAtivo : icone,
                    size: 23,
                    color: ativo ? AppColors.blue : AppColors.inkSoft,
                  ),
                  if (contador > 0)
                    Positioned(
                      top: -5,
                      right: -9,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: alerta ? AppColors.red : AppColors.amber,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white, width: 1.4),
                        ),
                        child: Text(
                          contador > 9 ? '9+' : '$contador',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            height: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                rotulo,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: ativo ? FontWeight.w700 : FontWeight.w500,
                  color: ativo ? AppColors.blue : AppColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
