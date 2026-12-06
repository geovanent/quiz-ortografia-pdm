import 'package:flutter/material.dart';

import '../models/quiz.dart';
import '../theme.dart';
import 'crystal.dart';

/// Mostra as pistas já reveladas nesta tentativa. Devolve `true` se o jogador
/// pediu outra dica ([canBuy] diz se ainda dá para comprar).
Future<bool?> showHints(
  BuildContext context,
  LessonHints hints, {
  required bool canBuy,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pistas desta lição',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              for (final clue in hints.clues)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lightbulb_rounded,
                          color: GameColors.star,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(clue)),
                      ],
                    ),
                  ),
                ),
              if (canBuy) ...[
                const SizedBox(height: 4),
                FilledButton.tonal(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        const Text('Usar outra dica'),
                        const SizedBox(width: 10),
                        CrystalRow(hints.price),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Voltar à lição'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
