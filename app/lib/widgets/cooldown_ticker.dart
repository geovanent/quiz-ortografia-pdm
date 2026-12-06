import 'dart:async';

import 'package:flutter/material.dart';

/// Reconstrói [builder] a cada segundo enquanto [until] não chega, para que a
/// contagem regressiva de uma espera ande sozinha e suma quando acabar.
/// [waiting] diz se a espera ainda está valendo.
class CooldownTicker extends StatefulWidget {
  const CooldownTicker({super.key, required this.until, required this.builder});

  final DateTime? until;
  final Widget Function(BuildContext context, bool waiting) builder;

  @override
  State<CooldownTicker> createState() => _CooldownTickerState();
}

class _CooldownTickerState extends State<CooldownTicker> {
  Timer? _timer;

  bool get _waiting => widget.until?.isAfter(DateTime.now()) ?? false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(CooldownTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  /// Mantém o relógio ligado só enquanto há espera.
  void _sync() {
    if (!_waiting) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        setState(_sync);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _waiting);
}
