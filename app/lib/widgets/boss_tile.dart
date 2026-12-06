import 'package:flutter/material.dart';

import '../format.dart';
import '../models/progress.dart';
import '../screens/lesson_gate.dart';
import '../theme.dart';
import 'cooldown_ticker.dart';
import 'star_row.dart';

/// O chefão que fecha uma categoria da trilha: uma lição maior, que mistura
/// todas as lições dela e só abre quando todas foram concluídas.
class BossTile extends StatelessWidget {
  const BossTile({super.key, required this.boss});

  final StageProgress boss;

  static const _gradient = [Color(0xFF3B1D6E), Color(0xFF7C3AED)];

  @override
  Widget build(BuildContext context) {
    return CooldownTicker(
      until: boss.cooldownUntil,
      builder: (context, coolingDown) {
        final theme = Theme.of(context);
        final locked = boss.locked;
        final chest = boss.chest;

        final status = locked
            ? 'Conclua todas as lições desta categoria para enfrentar.'
            : (coolingDown
                  ? 'Em espera: volta em ${formatWait(boss.cooldownUntil!)}'
                  : (boss.completed
                        ? 'Derrotado! Jogue de novo para treinar.'
                        : '${boss.total} perguntas misturadas, 3 corações e '
                              'tempo contado.'));

        return Opacity(
          opacity: locked ? 0.6 : 1,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _gradient,
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: locked
                    ? () =>
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(status)))
                    : () => startLesson(context, boss.topicId),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white),
                    child: Row(
                      children: [
                        Icon(
                          locked
                              ? Icons.lock_rounded
                              : (boss.completed
                                    ? Icons.military_tech_rounded
                                    : Icons.local_fire_department_rounded),
                          color: Colors.white,
                          size: 40,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                boss.title ?? 'Chefão',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                status,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (boss.completed)
                                StarRow(stars: boss.stars)
                              else if (chest != null)
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.inventory_2_rounded,
                                      size: 16,
                                      color: GameColors.star,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        'Prêmio da primeira vitória: '
                                        '${chest.title.toLowerCase()} e insígnia',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        if (!locked)
                          Icon(
                            coolingDown
                                ? Icons.hourglass_top_rounded
                                : Icons.play_circle_fill,
                            size: 34,
                            color: Colors.white,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
