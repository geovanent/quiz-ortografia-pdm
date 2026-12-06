import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/crystals.dart';
import '../state/session.dart';
import 'crystal_guide_sheet.dart';

/// Desenho de um cristal. O dourado, mais raro, vem dentro de um medalhão
/// para não se confundir com o amarelo.
class CrystalIcon extends StatelessWidget {
  const CrystalIcon(this.kind, {super.key, this.size = 20});

  final CrystalKind kind;
  final double size;

  static const yellow = Color(0xFFFFCB05);
  static const blue = Color(0xFF2F8CFF);
  static const _goldenGradient = [Color(0xFFFFE082), Color(0xFFE08A00)];

  @override
  Widget build(BuildContext context) {
    return switch (kind) {
      CrystalKind.yellow => Icon(Icons.diamond, size: size, color: yellow),
      CrystalKind.blue => Icon(Icons.diamond, size: size, color: blue),
      CrystalKind.golden => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _goldenGradient,
          ),
        ),
        child: Icon(Icons.diamond, size: size * 0.62, color: Colors.white),
      ),
    };
  }
}

/// Quantia de cristais em linha: "20 ◆ 2 ◆". Mostra só os tipos com valor,
/// a menos que [showZeros] peça os três (caso da carteira).
class CrystalRow extends StatelessWidget {
  const CrystalRow(
    this.crystals, {
    super.key,
    this.size = 18,
    this.showZeros = false,
    this.prefix = '',
    this.style,
  });

  final Crystals crystals;
  final double size;
  final bool showZeros;

  /// Texto antes de cada número, como "+" ou "-".
  final String prefix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final parts = showZeros
        ? [for (final kind in CrystalKind.values) (kind, crystals.of(kind))]
        : crystals.parts;
    final textStyle = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: size * 0.85,
    ).merge(style);

    return Semantics(
      label: showZeros
          ? [
              for (final (kind, amount) in parts)
                '$amount ${kind.label(amount)}',
            ].join(', ')
          : crystals.describe(),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, (kind, amount)) in parts.indexed) ...[
            if (index > 0) SizedBox(width: size * 0.55),
            CrystalIcon(kind, size: size),
            SizedBox(width: size * 0.2),
            Text('$prefix$amount', style: textStyle),
          ],
        ],
      ),
    );
  }
}

/// Carteira do jogador na barra superior. Some para visitantes.
class WalletBar extends StatelessWidget {
  const WalletBar({super.key});

  @override
  Widget build(BuildContext context) {
    final wallet = context.select<Session, Crystals?>(
      (session) => session.progress?.wallet,
    );
    if (wallet == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showCrystalGuide(context, wallet),
          child: Tooltip(
            message: 'Ver o que são os cristais',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: CrystalRow(
                wallet,
                size: 16,
                showZeros: true,
                style: const TextStyle(color: Color(0xFF1B2A4A)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
