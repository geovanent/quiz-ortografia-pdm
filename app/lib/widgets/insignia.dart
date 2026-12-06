import 'package:flutter/material.dart';

import '../models/progress.dart';

/// O escudo de uma insígnia. Apagado e com cadeado enquanto [earned] é falso.
class InsigniaEmblem extends StatelessWidget {
  const InsigniaEmblem({
    super.key,
    required this.style,
    this.size = 56,
    this.earned = true,
  });

  final InsigniaStyle style;
  final double size;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.shield_rounded,
            size: size,
            color: earned ? style.color : colors.outlineVariant,
          ),
          Icon(
            Icons.shield_outlined,
            size: size,
            color: earned ? Colors.white54 : colors.outline,
          ),
          if (earned)
            Padding(
              padding: EdgeInsets.only(bottom: size * 0.06),
              child: SizedBox(
                width: size * 0.5,
                height: size * 0.36,
                child: FittedBox(
                  child: Text(
                    style.symbol,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            )
          else
            Icon(Icons.lock_rounded, size: size * 0.32, color: colors.outline),
        ],
      ),
    );
  }
}

/// A coleção de insígnias de um jogador. Tocar em uma explica o que ela é.
class InsigniaShelf extends StatelessWidget {
  const InsigniaShelf({super.key, required this.insignias});

  final List<Insignia> insignias;

  void _explain(BuildContext context, Insignia insignia) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: InsigniaEmblem(
          style: insignia.style,
          size: 88,
          earned: insignia.earned,
        ),
        title: Text(insignia.title, textAlign: TextAlign.center),
        content: Text(
          insignia.earned
              ? 'Conquistada ao vencer o chefão de "${insignia.category}".'
              : 'Vença o chefão de "${insignia.category}" para ganhar '
                    'esta insígnia.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final earned = insignias.where((insignia) => insignia.earned).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Insígnias · $earned de ${insignias.length}',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              'Uma para cada chefão derrotado.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final insignia in insignias)
                  Semantics(
                    container: true,
                    button: true,
                    label: insignia.earned
                        ? insignia.title
                        : '${insignia.title}, bloqueada',
                    excludeSemantics: true,
                    child: InkResponse(
                      onTap: () => _explain(context, insignia),
                      radius: 34,
                      child: InsigniaEmblem(
                        style: insignia.style,
                        earned: insignia.earned,
                      ),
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
