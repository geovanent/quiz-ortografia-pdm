import 'package:flutter/material.dart';

import '../models/character.dart';

/// Cores das molduras vendidas na loja, pela chave que a API devolve.
const frameColors = <String, List<Color>>{
  'bronze': [Color(0xFFE0A070), Color(0xFF9C5A2B)],
  'prata': [Color(0xFFF2F4F7), Color(0xFF8E99A8)],
  'ouro': [Color(0xFFFFE082), Color(0xFFE08A00)],
};

/// Retrato de um personagem em um quadrado de cantos arredondados, com a
/// moldura [frame] em volta quando o jogador usa uma.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    super.key,
    required this.character,
    this.size = 64,
    this.frame,
  });

  final GameCharacter character;
  final double size;

  /// Chave da moldura (`bronze`, `prata`, `ouro`); nulo para sem moldura.
  final String? frame;

  @override
  Widget build(BuildContext context) {
    final colors = frameColors[frame];
    final border = colors == null ? 0.0 : size * 0.07;
    final portrait = ClipRRect(
      borderRadius: BorderRadius.circular((size - 2 * border) * 0.28),
      child: Image.asset(
        character.portrait,
        width: size - 2 * border,
        height: size - 2 * border,
        fit: BoxFit.cover,
        semanticLabel: character.name,
      ),
    );
    if (colors == null) return portrait;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(border),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: portrait,
    );
  }
}

/// Os quatro personagens lado a lado, para escolher um. Os que não estão em
/// [availableIds] aparecem com cadeado: são vendidos na loja.
class CharacterPicker extends StatelessWidget {
  const CharacterPicker({
    super.key,
    required this.selectedId,
    required this.availableIds,
    required this.onSelected,
  });

  final String selectedId;
  final List<String> availableIds;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        for (final character in characters)
          Expanded(
            child: Semantics(
              button: true,
              selected: character.id == selectedId,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: availableIds.contains(character.id)
                    ? () => onSelected(character.id)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            width: 3,
                            color: character.id == selectedId
                                ? colors.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Opacity(
                              opacity: character.id == selectedId ? 1 : 0.55,
                              child: CharacterAvatar(character: character),
                            ),
                            if (!availableIds.contains(character.id))
                              const CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.black54,
                                child: Icon(
                                  Icons.lock_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        availableIds.contains(character.id)
                            ? character.name
                            : 'Na loja',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: character.id == selectedId
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: character.id == selectedId
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
