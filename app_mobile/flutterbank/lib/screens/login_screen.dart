import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../repository/bank_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';
import '../widgets/soft_card.dart';

/// Login no estilo iOS: cabeçalho em gradiente, cartão branco e foco no
/// primeiro campo. Pode ser a tela raiz (primeiro acesso) ou uma rota
/// aberta a partir do modo sem sessão.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.repository,
    this.primeiroAcesso = false,
  });

  final BankRepository repository;
  final bool primeiroAcesso;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _usuario;
  final _senha = TextEditingController();
  late final TextEditingController _conta;
  final _focoSenha = FocusNode();
  bool _senhaVisivel = false;

  @override
  void initState() {
    super.initState();
    _usuario = TextEditingController(
      text: widget.repository.identidade?.usuario ?? '',
    );
    _conta = TextEditingController(
      text: widget.repository.identidade == null
          ? ''
          : '${widget.repository.identidade!.contaId}',
    );
  }

  @override
  void dispose() {
    _usuario.dispose();
    _senha.dispose();
    _conta.dispose();
    _focoSenha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    final conta = int.tryParse(_conta.text.trim());
    if (conta == null || conta < 0) {
      _avisar('Informe um número de conta válido.');
      return;
    }
    if (_usuario.text.trim().isEmpty || _senha.text.isEmpty) {
      _avisar('Preencha usuário e senha.');
      return;
    }
    final sucesso = await widget.repository.entrar(
      usuario: _usuario.text,
      senha: _senha.text,
      contaId: conta,
    );
    if (!mounted) return;
    if (sucesso) {
      _senha.clear();
      // Na tela raiz, o app troca sozinho para a Home quando a identidade
      // aparece. Quando é uma rota, voltamos para a Home já aberta.
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    }
  }

  void _avisar(String texto) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          // Cabeçalho em gradiente que sangra até o topo da tela.
          Container(
            height: 330,
            decoration: const BoxDecoration(
              gradient: AppColors.balanceGradient,
            ),
          ),
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                shape: BoxShape.circle,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: const Icon(
                            Icons.account_balance_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'ICEIBank',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                        StatusPill(
                          label: repo.online ? 'Rede ICEI' : 'Offline',
                          color: repo.online
                              ? const Color(0xFF7CF5CE)
                              : const Color(0xFFFFD60A),
                          background: Colors.white.withValues(alpha: 0.12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    Text(
                      widget.primeiroAcesso
                          ? 'Bem-vindo ao\nseu banco.'
                          : 'Entre para\nsincronizar.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.primeiroAcesso
                          ? 'Deposite, saque e transfira mesmo quando a agência não responde.'
                          : 'Sua fila local está preservada. O login libera o envio para a agência.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 30),
                    SoftCard(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                      radius: 26,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Acesse sua conta',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'O token fica apenas em memória neste aparelho.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSoft,
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextField(
                            key: const Key('campo-usuario'),
                            controller: _usuario,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Usuário',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('campo-senha'),
                            controller: _senha,
                            focusNode: _focoSenha,
                            obscureText: !_senhaVisivel,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => _entrar(),
                            decoration: InputDecoration(
                              labelText: 'Senha',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _senhaVisivel = !_senhaVisivel,
                                ),
                                icon: Icon(
                                  _senhaVisivel
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('campo-conta'),
                            controller: _conta,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _entrar(),
                            decoration: const InputDecoration(
                              labelText: 'Número da conta',
                              prefixIcon: Icon(
                                Icons.confirmation_number_outlined,
                              ),
                            ),
                          ),
                          if (repo.erroLogin != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.redSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppColors.red,
                                    size: 17,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      repo.erroLogin!,
                                      style: const TextStyle(
                                        color: Color(0xFF8F1D17),
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          GradientButton(
                            key: const Key('botao-entrar'),
                            label: 'Entrar',
                            carregando: repo.entrando,
                            onPressed: repo.entrando ? null : _entrar,
                          ),
                        ],
                      ),
                    ),
                    if (!widget.primeiroAcesso) ...[
                      const SizedBox(height: 16),
                      if (repo.conta != null)
                        SoftCard(
                          padding: const EdgeInsets.all(16),
                          color: const Color(0xFFFBFCFE),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.offline_bolt_outlined,
                                color: AppColors.blue,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Conta ${repo.conta!.id} · ${formatarMoeda(repo.conta!.saldo)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${repo.fila.length} operação(ões) salva(s) neste aparelho',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Continuar'),
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: 24),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: AppColors.inkFaint,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Seus dados ficam neste aparelho; a senha nunca é salva.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.inkFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
