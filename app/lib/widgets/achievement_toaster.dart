import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../state/session.dart';
import '../theme.dart';

/// Mostra uma notificação com troféu no topo da tela sempre que o jogador
/// desbloqueia uma conquista. Várias conquistas aparecem uma após a outra.
class AchievementToaster extends StatefulWidget {
  const AchievementToaster({super.key, required this.child});

  final Widget child;

  @override
  State<AchievementToaster> createState() => _AchievementToasterState();
}

class _AchievementToasterState extends State<AchievementToaster>
    with SingleTickerProviderStateMixin {
  /// Entra, fica visível e sai: a animação inteira dura este tempo.
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  late final _slide = TweenSequence<Offset>([
    TweenSequenceItem(
      tween: Tween(
        begin: const Offset(0, -1.6),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 12,
    ),
    TweenSequenceItem(tween: ConstantTween(Offset.zero), weight: 78),
    TweenSequenceItem(
      tween: Tween(
        begin: Offset.zero,
        end: const Offset(0, -1.6),
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 10,
    ),
  ]).animate(_controller);

  final _queue = <Achievement>[];
  Achievement? _current;
  late final StreamSubscription<Achievement> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = context.read<Session>().unlockedAchievements.listen((
      achievement,
    ) {
      _queue.add(achievement);
      if (_current == null) _showNext();
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) _showNext();
    });
  }

  void _showNext() {
    setState(() => _current = _queue.isEmpty ? null : _queue.removeAt(0));
    if (_current != null) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return Stack(
      children: [
        widget.child,
        if (current != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: SlideTransition(
                position: _slide,
                child: _Toast(achievement: current, onTap: _showNext),
              ),
            ),
          ),
      ],
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({required this.achievement, required this.onTap});

  final Achievement achievement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Semantics(
        liveRegion: true,
        child: Material(
          elevation: 8,
          color: theme.colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: GameColors.star,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conquista desbloqueada!',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: GameColors.star,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          achievement.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onInverseSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
