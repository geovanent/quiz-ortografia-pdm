import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/crystals.dart';
import '../models/progress.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../theme.dart';
import 'crystal.dart';

/// Cor de cada tipo de baú.
Color chestColor(ChestKind kind) => switch (kind) {
  ChestKind.common => const Color(0xFFB7791F),
  ChestKind.rare => const Color(0xFF7C3AED),
};

/// Abre um baú guardado: ele balança, o jogador toca em "Abrir" e o prêmio
/// sorteado pelo servidor aparece.
Future<void> showChestDialog(BuildContext context, ChestKind kind) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ChestDialog(kind: kind),
  );
}

class _ChestDialog extends StatefulWidget {
  const _ChestDialog({required this.kind});

  final ChestKind kind;

  @override
  State<_ChestDialog> createState() => _ChestDialogState();
}

class _ChestDialogState extends State<_ChestDialog>
    with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  Crystals? _prize;
  String? _error;
  bool _opening = false;

  Future<void> _open() async {
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final prize = await context.read<Session>().openChest(widget.kind);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      _shake.stop();
      setState(() => _prize = prize);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = chestColor(widget.kind);
    final prize = _prize;

    return AlertDialog(
      title: Text(
        prize == null ? widget.kind.title : 'Você ganhou!',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (prize == null)
            AnimatedBuilder(
              animation: _shake,
              builder: (context, child) => Transform.rotate(
                // Balança de um lado para o outro, com uma pausa no meio.
                angle:
                    math.sin(_shake.value * math.pi * 4) *
                    0.12 *
                    (_shake.value < 0.5 ? 1 : 0),
                child: child,
              ),
              child: Icon(Icons.inventory_2_rounded, size: 96, color: color),
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 450),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Column(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 56,
                    color: GameColors.star,
                  ),
                  const SizedBox(height: 12),
                  CrystalRow(prize, size: 32, prefix: '+'),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Text(
            prize == null
                ? 'O que será que tem dentro?'
                : '${prize.describe()} para a sua carteira.',
            textAlign: TextAlign.center,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (prize == null) ...[
          TextButton(
            onPressed: _opening ? null : () => Navigator.of(context).pop(),
            child: const Text('Depois'),
          ),
          FilledButton(
            onPressed: _opening ? null : _open,
            child: const Text('Abrir'),
          ),
        ] else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Legal!'),
          ),
      ],
    );
  }
}
