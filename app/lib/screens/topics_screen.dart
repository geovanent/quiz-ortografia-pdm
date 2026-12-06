import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/topic.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../widgets/lazy_loader.dart';
import '../widgets/boss_tile.dart';
import '../widgets/daily_missions_card.dart';
import '../widgets/player_header.dart';
import '../widgets/topic_tile.dart';

/// A trilha: cada tópico é uma fase, agrupada por categoria, e cada categoria
/// termina em um chefão. É pública; as missões e os chefões são de quem joga.
class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key});

  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  @override
  void initState() {
    super.initState();
    // Missões, revisões e esperas mudam com o relógio: atualiza ao abrir.
    context.read<Session>().refreshProgress();
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Session>().progress;
    final api = context.read<ApiClient>();
    // A trilha vem do servidor aos poucos: a próxima página é buscada quando a
    // rolagem chega perto do fim.
    return LazyLoader<TopicSummary>(
      fetch: (offset, limit) => api.getTopicsPage(offset: offset, limit: limit),
      keyOf: (topic) => topic.id,
      builder: (context, topics, hasMore, footer) {
        final byCategory = <String, List<TopicSummary>>{};
        for (final topic in topics) {
          byCategory.putIfAbsent(topic.category, () => []).add(topic);
        }
        // A categoria do fim da lista pode ainda estar incompleta; o chefão
        // dela só aparece quando todos os seus tópicos chegaram.
        final lastCategory = byCategory.keys.isEmpty ? null : byCategory.keys.last;
        // As fases são numeradas na ordem em que aparecem na tela.
        var number = 0;

        return ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const PlayerHeader(),
            const DailyMissionsCard(),
            for (final entry in byCategory.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Text(
                  entry.key.toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              for (final topic in entry.value)
                TopicTile(topic: topic, number: ++number),
              if (!(hasMore && entry.key == lastCategory))
                if (progress?.bossOf(entry.key) case final boss?)
                  BossTile(boss: boss),
            ],
            footer,
          ],
        );
      },
    );
  }
}
