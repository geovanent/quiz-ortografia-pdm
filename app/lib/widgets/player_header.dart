import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/progress.dart';
import '../screens/login_screen.dart';
import '../state/session.dart';
import '../theme.dart';
import 'character_avatar.dart';

/// Cartão no topo da trilha: personagem, nível e XP do jogador — ou um
/// convite para criar a conta, no caso de visitantes.
class PlayerHeader extends StatelessWidget {
  const PlayerHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final user = session.user;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: GameColors.headerGradient,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: user == null
            ? const _GuestInvite()
            : _PlayerStatus(
                name: user.name,
                character: characterById(user.avatar),
                progress: session.progress,
              ),
      ),
    );
  }
}

class _GuestInvite extends StatelessWidget {
  const _GuestInvite();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const CharacterAvatar(character: hostCharacter, size: 84),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bora jogar?',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Escolha seu personagem, ganhe XP e desbloqueie conquistas.',
              ),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: GameColors.headerGradient.first,
                  minimumSize: const Size(0, 40),
                ),
                onPressed: () => ensureLoggedIn(context),
                child: const Text('Começar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayerStatus extends StatelessWidget {
  const _PlayerStatus({
    required this.name,
    required this.character,
    required this.progress,
  });

  final String name;
  final GameCharacter character;
  final Progress? progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = this.progress;

    final status = Row(
      children: [
        CharacterAvatar(character: character, size: 84, frame: progress?.frame),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Olá, $name!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              if (progress != null) ...[
                Text('Nível ${progress.level} · ${progress.displayTitle}'),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress.xpInLevel / progress.xpPerLevel,
                    minHeight: 10,
                    backgroundColor: Colors.white24,
                    color: GameColors.star,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${progress.xpInLevel}/${progress.xpPerLevel} XP',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: GameColors.star,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${progress.stars}/${progress.maxStars}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (progress == null) return status;

    final playedToday = progress.lessonsToday > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        status,
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _Pill(
                icon: Icons.local_fire_department_rounded,
                // A chama só "acende" depois da primeira lição do dia.
                iconColor: playedToday ? GameColors.flame : Colors.white54,
                value: '${progress.streakDays}',
                label: progress.streakDays == 1
                    ? 'dia seguido'
                    : 'dias seguidos',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Pill(
                icon: Icons.task_alt_rounded,
                iconColor: playedToday ? GameColors.star : Colors.white54,
                value: '${progress.lessonsToday}',
                label: progress.lessonsToday == 1
                    ? 'lição hoje'
                    : 'lições hoje',
              ),
            ),
          ],
        ),
        if (!playedToday) ...[
          const SizedBox(height: 10),
          Text(
            progress.streakDays > 0
                ? 'Faça uma lição hoje para não perder sua ofensiva!'
                : 'Faça uma lição hoje e comece uma ofensiva!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}

/// Número em destaque com ícone e legenda (ofensiva, lições do dia).
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 30),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              style: const TextStyle(fontSize: 12, height: 1.1),
            ),
          ),
        ],
      ),
    );
  }
}
