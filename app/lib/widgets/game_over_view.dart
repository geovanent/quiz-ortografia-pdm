import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format.dart';
import '../game_rules.dart';
import '../models/character.dart';
import '../models/crystals.dart';
import '../models/quiz.dart';
import '../theme.dart';
import 'character_avatar.dart';
import 'cooldown_ticker.dart';
import 'crystal.dart';

/// Tela de derrota: aparece quando o jogador gasta o último coração ou, no
/// chefão, quando o tempo acaba. O coração pulsa, quebra e, em seguida, surgem o custo da derrota e as
/// saídas: refazer (pagando, se a lição entrou em espera) ou voltar ao menu.
class GameOverView extends StatefulWidget {
  const GameOverView({
    super.key,
    required this.character,
    this.correctAnswer,
    this.explanation = '',
    required this.failure,
    required this.wallet,
    required this.busy,
    required this.onRetryNow,
    required this.onBackToMenu,
  });

  final GameCharacter character;

  /// Resposta certa e explicação da pergunta que custou o último coração;
  /// nulo quando a derrota veio do relógio.
  final String? correctAnswer;
  final String explanation;

  /// Cristais perdidos, espera e preço para jogar de novo já.
  final QuizFailure failure;
  final Crystals wallet;

  final bool busy;
  final VoidCallback onRetryNow;
  final VoidCallback onBackToMenu;

  @override
  State<GameOverView> createState() => _GameOverViewState();
}

class _GameOverViewState extends State<GameOverView>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  /// 0–40%: o coração bate duas vezes. 40%: quebra. 40–60%: treme.
  /// 55–100%: o texto e os botões aparecem.
  static const _breakAt = 0.4;
  late final _content = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.55, 1, curve: Curves.easeOut),
  );

  @override
  void dispose() {
    _content.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canRetryNow = widget.wallet.covers(widget.failure.skipPrice);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        SizedBox(
          height: 170,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final broken = t >= _breakAt;
              // Duas batidas antes de quebrar; depois, um tremor que some.
              final beat = broken
                  ? 1.0
                  : 1 + 0.22 * math.sin(t / _breakAt * 2 * math.pi).abs();
              final shake = broken && t < 0.6
                  ? math.sin((t - _breakAt) * 90) * 0.18 * (0.6 - t) / 0.2
                  : 0.0;

              return Stack(
                alignment: Alignment.center,
                children: [
                  // O personagem "apaga" junto com o coração.
                  Opacity(
                    opacity: broken ? 0.45 : 1,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        broken ? Colors.grey : Colors.transparent,
                        BlendMode.saturation,
                      ),
                      child: CharacterAvatar(
                        character: widget.character,
                        size: 120,
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0.55, 0.9),
                    child: Transform.rotate(
                      angle: shake,
                      child: Transform.scale(
                        scale: beat,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            widget.failure.timedOut
                                ? (broken
                                      ? Icons.timer_off_rounded
                                      : Icons.timer_rounded)
                                : (broken
                                      ? Icons.heart_broken
                                      : Icons.favorite),
                            size: 56,
                            color: broken ? colors.outline : GameColors.heart,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        FadeTransition(
          opacity: _content,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.15),
              end: Offset.zero,
            ).animate(_content),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Text(
                  widget.failure.timedOut
                      ? 'O tempo acabou!'
                      : 'Infelizmente, não foi dessa vez',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.failure.timedOut
                      ? 'O chefão resistiu até o relógio zerar. '
                            'Na próxima, responda mais rápido!'
                      : 'Você perdeu os $maxHearts corações. '
                            'Respire fundo: você consegue na próxima!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (widget.correctAnswer case final correctAnswer?) ...[
                  const SizedBox(height: 20),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Na última pergunta, o certo era '
                            '"$correctAnswer".',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(widget.explanation),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // A contagem anda sozinha; quando a espera acaba, refazer
                // deixa de custar cristais.
                CooldownTicker(
                  until: widget.failure.cooldownUntil,
                  builder: (context, waiting) {
                    final canRetry = !waiting || canRetryNow;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Cost(failure: widget.failure, waiting: waiting),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: canRetry && !widget.busy
                              ? widget.onRetryNow
                              : null,
                          // Encolhe o conteúdo se o texto não couber na largura.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                const Icon(Icons.replay_rounded),
                                const SizedBox(width: 8),
                                Text(
                                  waiting
                                      ? 'Refazer lição agora'
                                      : 'Refazer lição',
                                ),
                                if (waiting) ...[
                                  const SizedBox(width: 10),
                                  CrystalRow(
                                    widget.failure.skipPrice,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (!canRetry) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Você não tem cristais para refazer agora. Jogue '
                            'outra lição ou volte em '
                            '${formatWait(widget.failure.cooldownUntil!)}.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(18)),
                    ),
                  ),
                  onPressed: widget.busy ? null : widget.onBackToMenu,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Voltar ao menu das lições'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// O que a derrota custou: cristais perdidos e tempo de espera.
class _Cost extends StatelessWidget {
  const _Cost({required this.failure, required this.waiting});

  final QuizFailure failure;

  /// Falso quando a espera já acabou.
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.onErrorContainer),
        child: Column(
          children: [
            if (!failure.penalty.isEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Penalidade: '),
                  CrystalRow(
                    failure.penalty,
                    prefix: '-',
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ],
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  waiting
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: colors.onErrorContainer,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    waiting
                        ? 'Esta lição volta em '
                              '${formatWait(failure.cooldownUntil!)}'
                        : (failure.cooldownUntil == null
                              ? 'Sem espera no seu nível: tente de novo'
                              : 'A espera acabou: a lição já voltou'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
