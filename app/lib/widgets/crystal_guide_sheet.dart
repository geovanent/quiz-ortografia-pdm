import 'package:flutter/material.dart';

import '../models/crystals.dart';
import 'crystal.dart';

/// Abre a explicação dos três cristais: o que são, como se ganha e para que
/// servem, com o saldo de cada um.
Future<void> showCrystalGuide(BuildContext context, Crystals wallet) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Seus cristais',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'São a moeda do jogo: você ganha jogando e gasta na loja e na '
              'trilha. Do mais comum ao mais raro:',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            for (final kind in CrystalKind.values)
              _CrystalCard(kind: kind, amount: wallet.of(kind)),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendi'),
            ),
          ],
        ),
      ),
    ),
  );
}

const _guide = {
  CrystalKind.yellow: (
    what: 'O cristal do dia a dia, o mais fácil de conseguir.',
    earn:
        'Concluindo lições: quanto mais estrelas, mais cristais. A primeira '
        'lição do dia dá um bônus.',
    use:
        'Liberar novas lições, comprar escudos de ofensiva e refazer uma '
        'lição sem esperar. Perder todos os corações custa alguns.',
  ),
  CrystalKind.blue: (
    what: 'Um cristal raro, que marca o seu avanço.',
    earn:
        'Concluindo uma lição pela primeira vez, tirando 5 estrelas pela '
        'primeira vez e subindo de nível.',
    use: 'Liberar as lições mais avançadas e comprar novos personagens.',
  ),
  CrystalKind.golden: (
    what: 'O cristal mais raro, prêmio das grandes façanhas.',
    earn: 'Desbloqueando conquistas e a cada 7 dias seguidos de ofensiva.',
    use: 'Comprar as conquistas exclusivas da loja.',
  ),
};

class _CrystalCard extends StatelessWidget {
  const _CrystalCard({required this.kind, required this.amount});

  final CrystalKind kind;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final guide = _guide[kind]!;

    Widget line(String label, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            TextSpan(text: text),
          ],
        ),
        style: theme.textTheme.bodySmall,
      ),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CrystalIcon(kind, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Cristal ${kind.singular}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        'Você tem $amount',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  Text(guide.what, style: theme.textTheme.bodySmall),
                  line('Como ganhar:', guide.earn),
                  line('Para que serve:', guide.use),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
