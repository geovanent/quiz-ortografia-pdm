import 'package:flutter/material.dart';

import '../format.dart';
import '../models/crystals.dart';
import '../models/progress.dart';
import '../theme.dart';
import 'crystal.dart';

/// Abre a trilha de níveis: onde o jogador está, o que cada nível pede e o
/// que muda ao chegar lá.
Future<void> showLevelPath(BuildContext context, Progress progress) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) =>
          _LevelPath(progress: progress, controller: controller),
    ),
  );
}

class _LevelPath extends StatelessWidget {
  const _LevelPath({required this.progress, required this.controller});

  final Progress progress;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final path = progress.levelPath;
    final missing = progress.xpPerLevel - progress.xpInLevel;

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          'Trilha de níveis',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Faltam $missing XP para o nível ${progress.level + 1}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress.xpInLevel / progress.xpPerLevel,
            minHeight: 12,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: colors.onSecondaryContainer),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Como ganhar XP',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text('• ${path.xpPerCorrect} XP por resposta certa'),
                Text('• +${path.xpPerfectBonus} XP por lição sem nenhum erro'),
                const Text(
                  '• Repetir a mesma lição no mesmo dia rende menos XP',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (final (index, step) in path.steps.indexed)
          _LevelStepRow(
            step: step,
            progress: progress,
            reward: path.levelUpReward,
            isLast: index == path.steps.length - 1,
          ),
      ],
    );
  }
}

/// Um nível da trilha, ligado ao próximo por uma linha vertical.
class _LevelStepRow extends StatelessWidget {
  const _LevelStepRow({
    required this.step,
    required this.progress,
    required this.reward,
    required this.isLast,
  });

  final LevelStep step;
  final Progress progress;
  final Crystals reward;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reached = step.level < progress.level;
    final current = step.level == progress.level;
    final accent = reached
        ? GameColors.success
        : (current ? colors.primary : colors.outlineVariant);
    final missing = step.xpRequired - progress.xp;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
                child: reached
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : Text(
                        '${step.level}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: current
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                        ),
                      ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 4,
                    color: reached ? GameColors.success : colors.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nível ${step.level} · ${step.title}',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    current
                        ? 'Você está aqui'
                        : (reached
                              ? 'Alcançado'
                              : '${step.xpRequired} XP no total · '
                                    'faltam $missing XP'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: current ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: current ? FontWeight.w700 : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.hourglass_top_rounded,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          step.cooldownMinutes == 0
                              ? 'Sem espera ao perder os corações'
                              : 'Espera ao perder os corações: '
                                    '${formatMinutes(step.cooldownMinutes)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  if (step.level > 1 && !reward.isEmpty)
                    Row(
                      children: [
                        Text(
                          reached || current ? 'Prêmio recebido: ' : 'Prêmio: ',
                          style: theme.textTheme.bodySmall,
                        ),
                        CrystalRow(reward, prefix: '+'),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
