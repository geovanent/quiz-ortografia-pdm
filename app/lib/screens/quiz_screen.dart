import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../game_rules.dart';
import '../models/character.dart';
import '../models/crystals.dart';
import '../models/quiz.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/async_loader.dart';
import '../widgets/character_avatar.dart';
import '../widgets/game_over_view.dart';
import '../widgets/hints_sheet.dart';
import '../widgets/spend_dialog.dart';
import '../widgets/time_bar.dart';
import 'quiz_result_screen.dart';

/// Uma lição em andamento. Abra sempre por `startLesson`, que cuida de login,
/// desbloqueio e espera.
class QuizScreen extends StatelessWidget {
  const QuizScreen({super.key, required this.topicId});

  final String topicId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fase')),
      body: SafeArea(
        child: AsyncLoader<Quiz>(
          load: () => context.read<ApiClient>().getQuiz(topicId),
          builder: (context, quiz) => _QuizGame(quiz: quiz),
        ),
      ),
    );
  }
}

/// Uma pergunta por vez. Quem conduz o jogo é a API: ela confere cada
/// resposta, conta os corações e avisa quando a lição terminou — concluída
/// ou perdida. Sair no meio não reinicia nada: ao voltar, a mesma tentativa
/// continua de onde parou.
class _QuizGame extends StatefulWidget {
  const _QuizGame({required this.quiz});

  final Quiz quiz;

  @override
  State<_QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends State<_QuizGame> {
  late int _current = widget.quiz.answered;
  late int _hearts = widget.quiz.heartsLeft;
  late LessonHints _hints = widget.quiz.hints;

  /// Opções eliminadas por dica, por pergunta.
  late final Map<String, List<int>> _eliminated = {
    for (final question in widget.quiz.questions)
      question.id: question.eliminated,
  };

  /// Acertos seguidos nesta sessão da lição.
  int _combo = 0;
  int? _selected;

  /// Preenchido depois que a resposta da pergunta atual foi conferida.
  AnswerOutcome? _outcome;
  bool _busy = false;

  /// Preenchido quando a tentativa foi perdida, nos corações ou no relógio.
  QuizFailure? _failure;

  /// O relógio do chefão; nulo nas lições comuns.
  late LessonTimer? _timer = widget.quiz.timer;

  List<QuizQuestion> get _questions => widget.quiz.questions;

  Future<void> _confirm() async {
    final session = context.read<Session>();
    await _run(() async {
      final outcome = await context.read<ApiClient>().answerQuestion(
        widget.quiz.topicId,
        _questions[_current].id,
        _selected!,
      );
      final progress = outcome.progress;
      if (progress != null) session.applyProgress(progress);
      if (!mounted) return;
      // Um toque para o acerto, um mais forte para o erro.
      if (outcome.correct) {
        HapticFeedback.lightImpact();
        SystemSound.play(SystemSoundType.click);
      } else {
        HapticFeedback.heavyImpact();
      }
      setState(() {
        _failure = outcome.failure;
        // Com o tempo esgotado a resposta nem chega a ser conferida.
        if (outcome.failure?.timedOut ?? false) return;
        _outcome = outcome;
        _hearts = outcome.heartsLeft;
        _combo = outcome.correct ? _combo + 1 : 0;
      });
    });
  }

  /// O relógio zerou: a API confirma a derrota ou acerta o relógio do app.
  Future<void> _timeUp() async {
    final session = context.read<Session>();
    final api = context.read<ApiClient>();
    await _run(() async {
      final outcome = await api.reportTimeout(widget.quiz.topicId);
      final progress = outcome.progress;
      if (progress != null) session.applyProgress(progress);
      if (!mounted) return;
      if (outcome.failure != null) HapticFeedback.heavyImpact();
      setState(() {
        _failure = outcome.failure;
        _timer = outcome.timer;
      });
    });
  }

  void _continue() {
    final result = _outcome?.result;
    if (result != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => QuizResultScreen(result: result),
        ),
      );
      return;
    }
    setState(() {
      _current++;
      _selected = null;
      _outcome = null;
    });
  }

  /// Lâmpada de dicas: mostra as pistas já reveladas e vende a próxima dica,
  /// que vale para a pergunta atual — elimina uma opção errada ou revela uma
  /// pista. A explicação depois da resposta continua de graça.
  Future<void> _openHints() async {
    final messenger = ScaffoldMessenger.of(context);
    final canBuy = _hints.hasMore && _outcome == null;
    if (_hints.clues.isNotEmpty) {
      final more = await showHints(context, _hints, canBuy: canBuy);
      if (more != true || !mounted) return;
    } else if (!canBuy) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _hints.hasMore
                ? 'Peça a dica antes de confirmar a resposta.'
                : 'Você já usou as ${_hints.max} dicas desta tentativa.',
          ),
        ),
      );
      return;
    }

    final session = context.read<Session>();
    final api = context.read<ApiClient>();
    final question = _questions[_current];
    HintPurchase? purchase;
    final bought = await confirmSpend(
      context,
      title: 'Usar uma dica?',
      message:
          'A dica vale para esta pergunta: tira uma opção errada ou mostra '
          'uma pista. Dica ${_hints.used + 1} de ${_hints.max} nesta '
          'tentativa.',
      price: _hints.price,
      confirmLabel: 'Usar dica',
      onConfirm: () async {
        final result = purchase = await api.buyHint(widget.quiz.topicId);
        session.applyProgress(result.progress);
        if (!mounted) return;
        setState(() {
          _hints = result.hints;
          _eliminated[question.id] = result.eliminated;
          if (result.eliminated.contains(_selected)) _selected = null;
        });
      },
    );
    if (!bought || !mounted) return;
    if (purchase?.clue != null) {
      await showHints(context, _hints, canBuy: false);
    } else {
      messenger.showSnackBar(
        const SnackBar(content: Text('Uma opção errada foi eliminada.')),
      );
    }
  }

  /// Paga para pular a espera e recomeça a lição.
  Future<void> _retryNow() async {
    final session = context.read<Session>();
    final navigator = Navigator.of(context);
    final topicId = widget.quiz.topicId;
    // Sem espera (nível 1) ou com a espera já vencida, não há o que pagar.
    final waiting = _failure?.cooldownUntil?.isAfter(DateTime.now()) ?? false;
    await _run(() async {
      if (waiting) await session.skipCooldown(topicId);
      await navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => QuizScreen(topicId: topicId)),
      );
    });
  }

  /// Executa uma chamada à API bloqueando os botões e avisando se falhar.
  Future<void> _run(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = _questions[_current];
    final outcome = _outcome;
    final session = context.watch<Session>();
    final character = characterById(session.user?.avatar ?? '');

    final eliminated = _eliminated[question.id] ?? const <int>[];

    final failure = _failure;
    if (failure != null) {
      return GameOverView(
        character: character,
        correctAnswer: outcome == null
            ? null
            : question.options[outcome.correctIndex],
        explanation: outcome?.explanation ?? '',
        failure: failure,
        wallet: session.progress?.wallet ?? const Crystals(),
        busy: _busy,
        onRetryNow: _retryNow,
        onBackToMenu: () =>
            Navigator.of(context).popUntil((route) => route.isFirst),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 12,
                    value:
                        (_current + (outcome == null ? 0 : 1)) /
                        _questions.length,
                  ),
                ),
              ),
              if (_hints.max > 0)
                IconButton(
                  tooltip: 'Dicas',
                  visualDensity: VisualDensity.compact,
                  onPressed: _busy ? null : _openHints,
                  icon: Badge(
                    // Quantas dicas ainda dá para usar nesta tentativa.
                    label: Text('${_hints.max - _hints.used}'),
                    child: const Icon(
                      Icons.lightbulb_rounded,
                      color: GameColors.star,
                    ),
                  ),
                )
              else
                const SizedBox(width: 12),
              _Hearts(hearts: _hearts),
            ],
          ),
        ),
        // O relógio do chefão para quando a última resposta foi conferida.
        if (_timer case final timer? when outcome?.result == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: TimeBar(timer: timer, onExpired: _timeUp),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                '${widget.quiz.topicTitle} · '
                'Pergunta ${_current + 1} de ${_questions.length}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CharacterAvatar(character: character, size: 60),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                        ),
                      ),
                      child: Text(
                        question.statement,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (final (index, option) in question.options.indexed)
                _OptionButton(
                  label: option,
                  state: switch (outcome) {
                    null when eliminated.contains(index) =>
                      _OptionState.eliminated,
                    null =>
                      index == _selected
                          ? _OptionState.selected
                          : _OptionState.idle,
                    _ when index == outcome.correctIndex =>
                      _OptionState.correct,
                    _ when index == _selected => _OptionState.wrong,
                    _ => _OptionState.idle,
                  },
                  onTap: outcome != null || _busy || eliminated.contains(index)
                      ? null
                      : () => setState(() => _selected = index),
                ),
            ],
          ),
        ),
        if (outcome == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilledButton(
              onPressed: _selected == null || _busy ? null : _confirm,
              child: const Text('Confirmar'),
            ),
          )
        else
          _Feedback(
            outcome: outcome,
            combo: _combo,
            actionLabel: outcome.result != null ? 'Ver resultado' : 'Continuar',
            onAction: _continue,
          ),
      ],
    );
  }
}

class _Hearts extends StatelessWidget {
  const _Hearts({required this.hearts});

  final int hearts;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$hearts de $maxHearts corações',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < maxHearts; i++)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(
                i < hearts ? Icons.favorite : Icons.heart_broken_outlined,
                key: ValueKey(i < hearts),
                size: 26,
                color: i < hearts
                    ? GameColors.heart
                    : Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}

enum _OptionState { idle, selected, correct, wrong, eliminated }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (border, background, icon) = switch (state) {
      _OptionState.idle => (colors.outlineVariant, colors.surface, null),
      _OptionState.selected => (
        colors.primary,
        colors.primaryContainer,
        Icons.radio_button_checked,
      ),
      _OptionState.correct => (
        GameColors.success,
        GameColors.success.withValues(alpha: 0.15),
        Icons.check_circle,
      ),
      _OptionState.wrong => (colors.error, colors.errorContainer, Icons.cancel),
      _OptionState.eliminated => (
        colors.outlineVariant,
        colors.surfaceContainerHighest,
        Icons.block,
      ),
    };
    final eliminated = state == _OptionState.eliminated;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: eliminated ? colors.outline : null,
                      decoration: eliminated
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                if (icon != null) Icon(icon, color: border),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Painel que aparece depois de conferir a resposta.
class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.outcome,
    required this.combo,
    required this.actionLabel,
    required this.onAction,
  });

  final AnswerOutcome outcome;

  /// Acertos seguidos, contando este.
  final int combo;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = outcome.correct
        ? GameColors.success
        : theme.colorScheme.error;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border(top: BorderSide(color: color, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                !outcome.correct
                    ? Icons.lightbulb_outline
                    : (combo >= 2
                          ? Icons.local_fire_department_rounded
                          : Icons.celebration),
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  outcome.correct
                      ? (combo >= 2
                            ? 'Combo! $combo acertos seguidos'
                            : 'Mandou bem!')
                      : (outcome.extraHeartUsed
                            ? 'Quase! Seu coração extra salvou a lição'
                            : 'Quase! Você perdeu um coração'),
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(outcome.explanation),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
