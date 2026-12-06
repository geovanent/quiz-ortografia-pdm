import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/ranking.dart';
import '../services/api_client.dart';
import '../theme.dart';
import '../widgets/async_loader.dart';
import '../widgets/character_avatar.dart';
import '../widgets/insignia.dart';
import '../widgets/stat_card.dart';
import 'achievements_screen.dart';

/// A vitrine de um jogador, aberta a partir do ranking: nível, números,
/// insígnias de chefão e conquistas já desbloqueadas.
class PlayerProfileScreen extends StatelessWidget {
  const PlayerProfileScreen({
    super.key,
    required this.playerId,
    required this.name,
  });

  final String playerId;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: AsyncLoader<PlayerProfile>(
        load: () => context.read<ApiClient>().getPlayer(playerId),
        builder: (context, profile) => _Body(profile: profile),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.profile});

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final character = characterById(profile.avatar);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CharacterAvatar(
            character: character,
            size: 120,
            frame: profile.frame,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          profile.me ? '${profile.name} (você)' : profile.name,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Nível ${profile.level} · ${profile.title}',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            StatCard(
              icon: Icons.bolt_rounded,
              color: theme.colorScheme.primary,
              value: '${profile.xp}',
              label: 'XP (${profile.weekXp} na semana)',
            ),
            StatCard(
              icon: Icons.star_rounded,
              color: GameColors.star,
              value: '${profile.stars}/${profile.maxStars}',
              label: 'Estrelas',
            ),
          ],
        ),
        Row(
          children: [
            StatCard(
              icon: Icons.local_fire_department_rounded,
              color: GameColors.flame,
              value: '${profile.streakDays}',
              label: 'Ofensiva (recorde ${profile.bestStreak})',
            ),
            StatCard(
              icon: Icons.emoji_events_rounded,
              color: GameColors.success,
              value:
                  '${profile.achievements.length}/${profile.achievementsTotal}',
              label: 'Conquistas',
            ),
          ],
        ),
        const SizedBox(height: 8),
        InsigniaShelf(insignias: profile.insignias),
        const SizedBox(height: 20),
        Text('Conquistas', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (profile.achievements.isEmpty)
          const Text('Nenhuma conquista ainda.')
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.74,
            ),
            itemCount: profile.achievements.length,
            itemBuilder: (context, index) => AchievementCard(
              achievement: profile.achievements[index],
              character: character,
            ),
          ),
      ],
    );
  }
}
