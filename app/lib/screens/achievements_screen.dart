import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/progress.dart';
import '../state/session.dart';
import '../widgets/insignia.dart';
import '../widgets/login_required.dart';

/// Álbum de conquistas, ilustrado com o personagem do jogador.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final user = session.user;
    if (user == null) {
      return const LoginRequired(
        message: 'Entre para desbloquear conquistas com seu personagem.',
      );
    }
    final progress = session.progress;
    if (progress == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final character = characterById(user.avatar);
    final theme = Theme.of(context);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          sliver: SliverToBoxAdapter(
            child: Text(
              '${progress.unlockedAchievements} de '
              '${progress.achievements.length} conquistas',
              style: theme.textTheme.titleLarge,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemCount: progress.achievements.length,
            itemBuilder: (context, index) => AchievementCard(
              achievement: progress.achievements[index],
              character: character,
            ),
          ),
        ),
      ],
    );
  }
}

/// Uma conquista no álbum; tocar abre a descrição.
class AchievementCard extends StatelessWidget {
  const AchievementCard({
    super.key,
    required this.achievement,
    required this.character,
  });

  final Achievement achievement;
  final GameCharacter character;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => _AchievementDialog(
            achievement: achievement,
            character: character,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AchievementArt(
                achievement: achievement,
                character: character,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                achievement.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: achievement.unlocked
                      ? null
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ilustração da conquista; bloqueada, aparece apagada e com cadeado.
class AchievementArt extends StatelessWidget {
  const AchievementArt({
    super.key,
    required this.achievement,
    required this.character,
  });

  final Achievement achievement;
  final GameCharacter character;

  static const _grayscale = ColorFilter.matrix(<double>[
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0.21, 0.72, 0.07, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final insignia = achievement.insignia;
    if (insignia != null) return _insigniaArt(context, insignia);

    final image = Image.asset(
      character.achievementArt(achievement.image!),
      fit: BoxFit.cover,
      // As artes têm ~900 px; não é preciso decodificar tudo para um cartão.
      cacheWidth: 500,
      excludeFromSemantics: true,
    );
    if (achievement.unlocked) return image;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(colorFilter: _grayscale, child: image),
        const ColoredBox(color: Color(0xB3000000)),
        const Center(
          child: Icon(Icons.lock_rounded, color: Colors.white70, size: 36),
        ),
      ],
    );
  }

  /// Conquistas de chefão não têm ilustração: mostram a insígnia ganha.
  Widget _insigniaArt(BuildContext context, InsigniaStyle insignia) {
    final unlocked = achievement.unlocked;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: unlocked
              ? [
                  Color.lerp(insignia.color, Colors.black, 0.55)!,
                  Color.lerp(insignia.color, Colors.black, 0.15)!,
                ]
              : const [Color(0xFF2A2A33), Color(0xFF4A4A57)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: InsigniaEmblem(
            style: insignia,
            size: constraints.biggest.shortestSide * 0.62,
            earned: unlocked,
          ),
        ),
      ),
    );
  }
}

class _AchievementDialog extends StatelessWidget {
  const _AchievementDialog({
    required this.achievement,
    required this.character,
  });

  final Achievement achievement;
  final GameCharacter character;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: AchievementArt(
                  achievement: achievement,
                  character: character,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  children: [
                    Text(
                      achievement.title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      achievement.unlocked
                          ? 'Desbloqueada! ${achievement.description}'
                          : 'Como desbloquear: ${achievement.description}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Fechar'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
