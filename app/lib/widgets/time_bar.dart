import 'dart:async';

import 'package:flutter/material.dart';

import '../models/quiz.dart';
import '../theme.dart';

/// O relógio de um chefão: uma barra que esvazia até o tempo acabar e chama
/// [onExpired] uma única vez. Trocar o [timer] (a API mandou outro) recomeça
/// a contagem a partir dele.
class TimeBar extends StatefulWidget {
  const TimeBar({super.key, required this.timer, required this.onExpired});

  final LessonTimer timer;
  final VoidCallback onExpired;

  @override
  State<TimeBar> createState() => _TimeBarState();
}

class _TimeBarState extends State<TimeBar> {
  /// Abaixo disto a barra fica vermelha.
  static const _hurrySeconds = 30;

  Timer? _ticker;
  late DateTime _deadline;
  late int _ticksLeft;

  /// Vale o menor entre o relógio do aparelho (que segue contando com o app
  /// em segundo plano) e os segundos contados aqui.
  int get _secondsLeft {
    final byClock = (_deadline.difference(DateTime.now()).inMilliseconds / 1000)
        .ceil();
    return (byClock < _ticksLeft ? byClock : _ticksLeft).clamp(
      0,
      widget.timer.totalSeconds,
    );
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(TimeBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.timer, widget.timer)) _start();
  }

  void _start() {
    _ticksLeft = widget.timer.secondsLeft;
    _deadline = DateTime.now().add(Duration(seconds: _ticksLeft));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _ticksLeft--);
      if (_secondsLeft > 0) return;
      _ticker?.cancel();
      widget.onExpired();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = _secondsLeft;
    final hurry = left <= _hurrySeconds;
    final color = hurry ? theme.colorScheme.error : GameColors.flame;
    final label = '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}';

    return Semantics(
      label: 'Tempo restante: $label',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(Icons.timer_outlined, size: 20, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                minHeight: 10,
                value: left / widget.timer.totalSeconds,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
