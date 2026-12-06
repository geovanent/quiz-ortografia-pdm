import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/crystals.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import 'crystal.dart';

/// Confirma um gasto de cristais e o executa. Devolve `true` se o gasto foi
/// feito. O botão fica desabilitado quando o saldo não cobre o preço.
Future<bool> confirmSpend(
  BuildContext context, {
  required String title,
  required String message,
  required Crystals price,
  required Future<void> Function() onConfirm,
  String confirmLabel = 'Comprar',
  String cancelLabel = 'Cancelar',
}) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _SpendDialog(
      title: title,
      message: message,
      price: price,
      onConfirm: onConfirm,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
  return done ?? false;
}

class _SpendDialog extends StatefulWidget {
  const _SpendDialog({
    required this.title,
    required this.message,
    required this.price,
    required this.onConfirm,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String message;
  final Crystals price;
  final Future<void> Function() onConfirm;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_SpendDialog> createState() => _SpendDialogState();
}

class _SpendDialogState extends State<_SpendDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallet =
        context.watch<Session>().progress?.wallet ?? const Crystals();
    final affordable = wallet.covers(widget.price);

    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          // Wrap: com letras grandes a quantia desce para a linha de baixo.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [const Text('Preço: '), CrystalRow(widget.price)],
          ),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Você tem: '),
              CrystalRow(wallet, showZeros: true),
            ],
          ),
          if (!affordable || _error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error ?? 'Você ainda não tem cristais suficientes.',
              style: TextStyle(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: affordable && !_busy ? _confirm : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
