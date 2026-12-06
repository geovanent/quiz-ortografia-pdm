import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/topic.dart';
import '../screens/topic_detail_screen.dart';
import '../state/session.dart';
import '../theme.dart';
import 'cooldown_ticker.dart';
import 'crystal.dart';
import 'star_row.dart';

/// Um tópico apresentado como fase do jogo: verde se já foi concluída, com
/// cadeado e preço se ainda precisa ser comprada, com ampulheta se está em
/// espera depois de uma derrota.
class TopicTile extends StatelessWidget {
  const TopicTile({super.key, required this.topic, this.number});

  final TopicSummary topic;

  /// Número da fase na trilha; omitido fora dela (ex.: favoritos).
  final int? number;

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<Session>().progress?.stageFor(topic.id);
    return CooldownTicker(until: stage?.cooldownUntil, builder: _build);
  }

  Widget _build(BuildContext context, bool coolingDown) {
    final session = context.watch<Session>();
    final isFavorite = session.isFavorite(topic.id);
    final stage = session.progress?.stageFor(topic.id);
    final completed = (stage?.attempts ?? 0) > 0;
    final locked = stage?.locked ?? false;
    final failures = stage?.failures ?? 0;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final accent = locked
        ? colors.outline
        : (coolingDown
              ? GameColors.flame
              : (completed ? GameColors.success : colors.primary));

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      color: locked
          ? colors.surfaceContainerHighest
          : (completed
                ? Color.alphaBlend(
                    GameColors.success.withValues(alpha: 0.14),
                    colors.surface,
                  )
                : null),
      shape: completed && !locked
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: GameColors.success, width: 2),
            )
          : null,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                TopicDetailScreen(topicId: topic.id, title: topic.title),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              if (number != null) ...[
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                  ),
                  child: locked
                      ? const Icon(Icons.lock_rounded, color: Colors.white)
                      : (completed
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                              )
                            : Text(
                                '$number',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: colors.onPrimary,
                                ),
                              )),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(topic.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      topic.summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (locked)
                      Row(
                        children: [
                          Text('Liberar: ', style: theme.textTheme.labelLarge),
                          CrystalRow(stage!.unlockPrice),
                        ],
                      )
                    else if (coolingDown)
                      Text(
                        'Em espera: volta em '
                        '${formatWait(stage!.cooldownUntil!)}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: GameColors.flame,
                        ),
                      )
                    else
                      Row(
                        children: [
                          StarRow(stars: stage?.stars ?? 0),
                          if (isFavorite) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.favorite, size: 16, color: colors.error),
                          ],
                        ],
                      ),
                    if (!(stage?.reward.isEmpty ?? true)) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (stage!.reviewDue) ...[
                            const Icon(
                              Icons.event_repeat_rounded,
                              size: 16,
                              color: GameColors.success,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            stage.reviewDue
                                ? 'Revisão pronta: até '
                                : 'Recompensa: até ',
                            style: theme.textTheme.labelMedium,
                          ),
                          CrystalRow(stage.reward, size: 15),
                        ],
                      ),
                    ],
                    if (failures > 0 && !locked) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.heart_broken_rounded,
                            size: 16,
                            color: colors.error,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            failures == 1
                                ? '1 tentativa'
                                : '$failures tentativas',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                locked
                    ? Icons.lock_outline_rounded
                    : (coolingDown
                          ? Icons.hourglass_top_rounded
                          : Icons.play_circle_fill),
                size: 34,
                color: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
