import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/quiz.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../widgets/async_loader.dart';
import '../widgets/lazy_loader.dart';
import '../widgets/login_required.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select<Session, String?>(
      (session) => session.user?.id,
    );
    if (user == null) {
      return const LoginRequired(
        message: 'Entre para ver o histórico dos seus quizzes.',
      );
    }

    final api = context.read<ApiClient>();
    return LazyLoader<QuizResult>(
      // Recarrega se outra pessoa entrar na mesma instalação.
      key: ValueKey(user),
      fetch: (offset, limit) => api.getHistoryPage(offset: offset, limit: limit),
      keyOf: (result) => result.id,
      builder: (context, results, hasMore, footer) {
        if (results.isEmpty) {
          return const MessageView(
            icon: Icons.history,
            message:
                'Nenhum quiz respondido ainda.\n'
                'Abra uma fase na trilha e toque em "Jogar fase".',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          // Um item a mais para o indicador de "carregando mais".
          itemCount: results.length + 1,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) => index == results.length
              ? footer
              : _ResultTile(result: results[index]),
        );
      },
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result});

  final QuizResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final passed = result.score * 2 >= result.total;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: passed
            ? colors.primaryContainer
            : colors.errorContainer,
        foregroundColor: passed
            ? colors.onPrimaryContainer
            : colors.onErrorContainer,
        child: Text('${result.score}/${result.total}'),
      ),
      title: Text(result.topicTitle),
      subtitle: Text(formatDateTime(result.answeredAt)),
    );
  }
}

/// Ex.: 05/03/2026 às 09:07.
String formatDateTime(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} '
      'às ${two(date.hour)}:${two(date.minute)}';
}
