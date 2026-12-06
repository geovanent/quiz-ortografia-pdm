import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../state/session.dart';
import '../theme.dart';
import 'chest_dialog.dart';

/// Metas do dia na trilha: cumprir todas rende um baú. Também é aqui que o
/// jogador abre os baús guardados e vê quantas revisões estão prontas.
class DailyMissionsCard extends StatelessWidget {
  const DailyMissionsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Session>().progress;
    if (progress == null || progress.missions.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chestTint = chestColor(progress.dailyChest);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Missões de hoje',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Icon(
                  progress.dailyChestEarned
                      ? Icons.check_circle_rounded
                      : Icons.inventory_2_rounded,
                  size: 20,
                  color: progress.dailyChestEarned
                      ? GameColors.success
                      : chestTint,
                ),
                const SizedBox(width: 4),
                Text(
                  progress.dailyChestEarned
                      ? 'Baú conquistado!'
                      : 'Prêmio: ${progress.dailyChest.title.toLowerCase()}',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final mission in progress.missions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      mission.done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: mission.done ? GameColors.success : colors.outline,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mission.title,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: mission.progress / mission.goal,
                              minHeight: 6,
                              color: mission.done ? GameColors.success : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${mission.progress}/${mission.goal}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            for (final kind in ChestKind.values)
              if ((progress.chests[kind] ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: chestColor(kind),
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () => showChestDialog(context, kind),
                    icon: const Icon(Icons.inventory_2_rounded),
                    label: Text(
                      progress.chests[kind] == 1
                          ? 'Abrir ${kind.title.toLowerCase()}'
                          : 'Abrir ${kind.title.toLowerCase()} '
                                '(${progress.chests[kind]})',
                    ),
                  ),
                ),
            if (progress.reviewsDue > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.event_repeat_rounded,
                    size: 18,
                    color: GameColors.success,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      progress.reviewsDue == 1
                          ? '1 lição pronta para revisão: ela voltou a '
                                'render cristais.'
                          : '${progress.reviewsDue} lições prontas para '
                                'revisão: elas voltaram a render cristais.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
