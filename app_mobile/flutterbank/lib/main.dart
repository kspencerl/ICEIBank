import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/api.dart';
import 'repository/bank_repository.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() => runApp(const MyApp());

/// Raiz do app. Enquanto o `shared_preferences` abre, mostra o splash;
/// depois decide entre login (primeiro acesso) e Home (cache disponível).
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  BankRepository? _repository;

  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    final prefs = await SharedPreferences.getInstance();
    final repository = BankRepository(prefs: prefs, api: BankApi());
    await repository.init();
    if (!mounted) {
      repository.dispose();
      return;
    }
    setState(() => _repository = repository);
  }

  @override
  void dispose() {
    _repository?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ICEIBank',
      theme: AppTheme.light,
      home: repository == null
          ? const _Splash()
          : _Raiz(repository: repository),
    );
  }
}

class _Raiz extends StatelessWidget {
  const _Raiz({required this.repository});

  final BankRepository repository;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeOutCubic,
          child: repository.identidade == null
              ? LoginScreen(
                  key: const ValueKey('login-raiz'),
                  repository: repository,
                  primeiroAcesso: true,
                )
              : HomeShell(
                  key: const ValueKey('home-raiz'),
                  repository: repository,
                ),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.balanceGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.account_balance_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'ICEIBank',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 22),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
