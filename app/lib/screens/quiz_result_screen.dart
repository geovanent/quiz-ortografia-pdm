import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../game_rules.dart';
import '../models/character.dart';
import '../models/progress.dart';
import '../models/quiz.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/chest_dialog.dart';
import '../widgets/crystal.dart';
import 'achievements_screen.dart';
import 'lesson_gate.dart';
import 'topic_detail_screen.dart';

/// Fim da lição: estrelas, XP, ofensiva, subida de nível e conquistas.
class QuizResultScreen extends StatelessWidget {
  const QuizResultScreen({super.key, required this.result});

  final QuizResult result;

  String get _headline => switch (result.stars) {
    maxStars => 'Perfeito!',
    4 => 'Muito bem!',
    _ => 'Lição concluída!',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final character = characterById(
      context.select<Session, String>((s) => s.user?.avatar ?? ''),
    );
    final progress = context.watch<Session>().progress;
    // Seguir jogando: a próxima missão da trilha, se não for esta mesma.
    final nextLessonId = result.nextLessonId == result.topicId
        ? null
        : result.nextLessonId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultado'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              result.topicTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            _AnimatedStars(stars: result.stars),
            const SizedBox(height: 8),
            Text(
              _headline,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              '${result.score} de ${result.total} respostas certas',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Center(
              child: Chip(
                avatar: Icon(
                  Icons.bolt_rounded,
                  color: theme.colorScheme.onPrimary,
                ),
                label: Text('+${result.xpEarned} XP'),
                labelStyle: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onPrimary,
                ),
                backgroundColor: theme.colorScheme.primary,
                side: BorderSide.none,
              ),
            ),
            if (!result.crystalsEarned.isEmpty) ...[
              const SizedBox(height: 4),
              Center(
                child: Chip(
                  label: CrystalRow(result.crystalsEarned, prefix: '+'),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
            ],
            if (result.xpBoosted) ...[
              const SizedBox(height: 4),
              Text(
                'XP em dobro ativo!',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
            if (result.kind == RewardKind.replay) ...[
              const SizedBox(height: 4),
              Text(
                'Repetir uma lição fora do dia de revisão não rende '
                'cristais. Ela volta a pagar quando a revisão vencer.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (result.kind == RewardKind.review) ...[
              const SizedBox(height: 12),
              const _Banner(
                icon: Icons.event_repeat_rounded,
                color: GameColors.success,
                title: 'Revisão em dia!',
                subtitle: 'Esta lição volta para revisão daqui a alguns dias.',
              ),
            ],
            for (final chest in result.chestsEarned) ...[
              const SizedBox(height: 12),
              _ChestBanner(kind: chest),
            ],
            if (result.streakExtended && progress != null) ...[
              const SizedBox(height: 12),
              _Banner(
                icon: Icons.local_fire_department_rounded,
                color: GameColors.flame,
                title: progress.streakDays == 1
                    ? 'Ofensiva de 1 dia!'
                    : 'Ofensiva de ${progress.streakDays} dias!',
                subtitle: 'Volte amanhã para manter a chama acesa.',
              ),
            ],
            if (result.leveledUp && progress != null) ...[
              const SizedBox(height: 12),
              _Banner(
                icon: Icons.arrow_circle_up_rounded,
                color: GameColors.star,
                title: 'Subiu para o nível ${progress.level}!',
                subtitle: progress.displayTitle,
              ),
            ],
            for (final achievement in result.newAchievements) ...[
              const SizedBox(height: 12),
              _NewAchievement(achievement: achievement, character: character),
            ],
            const SizedBox(height: 16),
            if (result.corrections.isNotEmpty)
              Card(
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  shape: const Border(),
                  title: const Text('Rever respostas'),
                  children: [
                    for (final (index, correction)
                        in result.corrections.indexed)
                      _CorrectionTile(
                        number: index + 1,
                        correction: correction,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            if (nextLessonId != null) ...[
              FilledButton.icon(
                // Abre a explicação da próxima lição logo acima da trilha:
                // voltar dali não passa pela lição que acabou.
                onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute<void>(
                    builder: (_) => TopicDetailScreen(topicId: nextLessonId),
                  ),
                  (route) => route.isFirst,
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Próxima lição'),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.tonal(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Voltar à trilha'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () =>
                  startLesson(context, result.topicId, replace: true),
              icon: const Icon(Icons.replay_rounded),
              label: Text(
                result.stars == maxStars
                    ? 'Jogar de novo'
                    : 'Tentar as $maxStars estrelas',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um baú ganho nesta lição, com o botão para abrir na hora.
class _ChestBanner extends StatelessWidget {
  const _ChestBanner({required this.kind});

  final ChestKind kind;

  @override
  Widget build(BuildContext context) {
    final left = context.select<Session, int>(
      (session) => session.progress?.chests[kind] ?? 0,
    );
    final color = chestColor(kind);
    return Card(
      color: color.withValues(alpha: 0.12),
      child: ListTile(
        leading: Icon(Icons.inventory_2_rounded, color: color, size: 36),
        title: Text('Você ganhou um ${kind.title.toLowerCase()}!'),
        subtitle: Text(
          left > 0 ? 'Abra agora ou guarde para depois.' : 'Baú aberto.',
        ),
        trailing: left > 0
            ? FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  minimumSize: const Size(0, 40),
                ),
                onPressed: () => showChestDialog(context, kind),
                child: const Text('Abrir'),
              )
            : null,
      ),
    );
  }
}

/// As estrelas surgem uma de cada vez, em arco, com um pequeno "salto".
class _AnimatedStars extends StatelessWidget {
  const _AnimatedStars({required this.stars});

  final int stars;

  /// 0 nas pontas, crescendo até o centro.
  static double _lift(int index) {
    const center = (maxStars - 1) / 2;
    return (center - (index - center).abs()) * 8;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$stars de $maxStars estrelas',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < maxStars; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 350 + i * 180),
              curve: Interval(
                i * 180 / (350 + i * 180),
                1,
                curve: Curves.elasticOut,
              ),
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Padding(
                // Quanto mais perto do meio, maior e mais alta a estrela.
                padding: EdgeInsets.only(bottom: _lift(i)),
                child: Icon(
                  i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 44 + _lift(i),
                  color: i < stars
                      ? GameColors.star
                      : Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(subtitle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewAchievement extends StatelessWidget {
  const _NewAchievement({required this.achievement, required this.character});

  final Achievement achievement;
  final GameCharacter character;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 96,
            child: AchievementArt(
              achievement: achievement,
              character: character,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NOVA CONQUISTA',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(achievement.title, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrectionTile extends StatelessWidget {
  const _CorrectionTile({required this.number, required this.correction});

  final int number;
  final Correction correction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        correction.correct ? Icons.check_circle : Icons.cancel,
        color: correction.correct ? GameColors.success : colors.error,
      ),
      title: Text('$number. ${correction.statement}'),
      subtitle: Text(
        correction.correct
            ? 'Resposta: ${correction.options[correction.correctIndex]}'
            : 'Você marcou "${correction.options[correction.selectedIndex]}". '
                  'O certo é "${correction.options[correction.correctIndex]}".',
      ),
    );
  }
}
