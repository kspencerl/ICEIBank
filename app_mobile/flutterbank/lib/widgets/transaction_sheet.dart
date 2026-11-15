import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/operacao.dart';
import '../theme/app_theme.dart';
import '../utils/formato.dart';

/// O que a folha devolve quando a pessoa confirma.
class NovaOperacao {
  const NovaOperacao({required this.tipo, required this.valor, this.idDestino});

  final TipoOperacao tipo;
  final double valor;
  final int? idDestino;
}

/// Folha inferior no estilo iOS para registrar depósito, saque ou
/// transferência. A UI só envia os dados; quem grava é o repositório.
Future<NovaOperacao?> abrirNovaOperacao(
  BuildContext context, {
  TipoOperacao inicial = TipoOperacao.deposito,
  double saldoDisponivel = 0,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<NovaOperacao>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    barrierColor: const Color(0x660A1024),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) {
      return _NovaOperacaoSheet(
        inicial: inicial,
        saldoDisponivel: saldoDisponivel,
      );
    },
  );
}

class _NovaOperacaoSheet extends StatefulWidget {
  const _NovaOperacaoSheet({
    required this.inicial,
    required this.saldoDisponivel,
  });

  final TipoOperacao inicial;
  final double saldoDisponivel;

  @override
  State<_NovaOperacaoSheet> createState() => _NovaOperacaoSheetState();
}

class _NovaOperacaoSheetState extends State<_NovaOperacaoSheet> {
  late TipoOperacao _tipo = widget.inicial;
  final _valor = TextEditingController();
  final _destino = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    _destino.dispose();
    super.dispose();
  }

  double? get _valorLido => lerValor(_valor.text);

  void _confirmar() {
    final valor = _valorLido;
    final destino = int.tryParse(_destino.text.trim());
    String? erro;
    if (valor == null || valor <= 0) {
      erro = 'Informe um valor maior que zero.';
    } else if (_tipo == TipoOperacao.transferencia &&
        (destino == null || destino < 0)) {
      erro = 'Informe a conta de destino.';
    } else if (_tipo != TipoOperacao.deposito &&
        valor > widget.saldoDisponivel) {
      erro =
          'Saldo insuficiente. Disponível: ${formatarMoeda(widget.saldoDisponivel)}.';
    }
    if (erro != null) {
      setState(() => _erro = erro);
      HapticFeedback.mediumImpact();
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.pop(
      context,
      NovaOperacao(
        tipo: _tipo,
        valor: valor!,
        idDestino: _tipo == TipoOperacao.transferencia ? destino : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Nova operação',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'A tela muda na hora. Se a agência não responder, entra na fila.',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
            ),
            const SizedBox(height: 20),
            _SeletorTipo(
              selecionado: _tipo,
              onChanged: (tipo) {
                HapticFeedback.selectionClick();
                setState(() {
                  _tipo = tipo;
                  _erro = null;
                });
              },
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(
                    'R\$',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('campo-valor'),
                    controller: _valor,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    onChanged: (_) => setState(() => _erro = null),
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                      color: AppColors.ink,
                    ),
                    decoration: const InputDecoration(
                      hintText: '0,00',
                      hintStyle: TextStyle(color: AppColors.inkFaint),
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: AppColors.blue,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _tipo == TipoOperacao.deposito
                  ? 'Disponível para depósito'
                  : 'Disponível: ${formatarMoeda(widget.saldoDisponivel)}',
              style: const TextStyle(fontSize: 12, color: AppColors.inkFaint),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: _tipo == TipoOperacao.transferencia
                  ? Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: TextField(
                        key: const Key('campo-destino'),
                        controller: _destino,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Conta de destino',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            if (_erro != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 17,
                    color: AppColors.red,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _erro!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            const SizedBox(height: 6),
            FilledButton(
              key: const Key('confirmar-operacao'),
              onPressed: _confirmar,
              style: FilledButton.styleFrom(
                backgroundColor: _tipo == TipoOperacao.deposito
                    ? AppColors.mint
                    : AppColors.blue,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                _valorLido == null || _valorLido! <= 0
                    ? 'Confirmar ${_tipo.nome.toLowerCase()}'
                    : '${_tipo.acao} ${formatarMoeda(_valorLido!)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeletorTipo extends StatelessWidget {
  const _SeletorTipo({required this.selecionado, required this.onChanged});

  final TipoOperacao selecionado;
  final ValueChanged<TipoOperacao> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F8),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          for (final tipo in TipoOperacao.values)
            Expanded(
              child: GestureDetector(
                key: Key('tipo-${tipo.codigo.toLowerCase()}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(tipo),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selecionado == tipo
                        ? Colors.white
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: selecionado == tipo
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
                    tipo.nome,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selecionado == tipo
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selecionado == tipo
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
