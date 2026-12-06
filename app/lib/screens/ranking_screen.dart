import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/ranking.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/async_loader.dart';
import '../widgets/character_avatar.dart';
import '../widgets/login_required.dart';
import 'player_profile_screen.dart';

/// Ranking semanal de XP, em duas abas: a turma (um código combinado com os
/// colegas) e o global, com todos os jogadores. Recomeça toda segunda-feira.
/// Tocar em alguém abre o perfil público dele.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  Ranking? _ranking;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (context.read<Session>().isLoggedIn) _load();
  }

  /// Executa uma chamada que devolve o ranking e mostra o resultado.
  Future<void> _run(Future<Ranking> Function(ApiClient api) call) async {
    final loading = _ranking == null;
    if (loading && _error != null) setState(() => _error = null);
    try {
      final ranking = await call(context.read<ApiClient>());
      if (mounted) setState(() => _ranking = ranking);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (loading) {
        setState(() => _error = error.message);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _load() => _run((api) => api.getRanking());

  Future<void> _show(RankingScope scope) =>
      _run((api) => api.getRanking(scope));

  Future<void> _joinClass() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _ClassCodeDialog(),
    );
    if (code == null || !mounted) return;
    await _run((api) => api.joinClass(code));
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<Session>().isLoggedIn) {
      return const LoginRequired(
        message: 'Entre para disputar o ranking da semana com a sua turma.',
      );
    }
    final ranking = _ranking;
    if (_error != null) {
      return MessageView(
        icon: Icons.cloud_off_outlined,
        message: _error!,
        actionLabel: 'Tentar novamente',
        onAction: _load,
      );
    }
    if (ranking == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final theme = Theme.of(context);
    final classCode = ranking.classCode;
    final inClass = ranking.scope == RankingScope.classroom;
    return RefreshIndicator(
      onRefresh: () => _show(ranking.scope),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          SegmentedButton<RankingScope>(
            segments: [
              for (final scope in RankingScope.values)
                ButtonSegment(
                  value: scope,
                  icon: Icon(
                    scope == RankingScope.classroom
                        ? Icons.groups_rounded
                        : Icons.public_rounded,
                  ),
                  label: Text(scope.label),
                ),
            ],
            selected: {ranking.scope},
            showSelectedIcon: false,
            onSelectionChanged: (selection) => _show(selection.first),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    !inClass
                        ? 'Ranking global'
                        : (classCode == null
                              ? 'Ranking da turma'
                              : 'Turma $classCode'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    inClass && classCode == null
                        ? 'Entre em uma turma para disputar só com os '
                              'seus colegas.'
                        : 'XP ganho nesta semana. '
                              '${ranking.daysLeft <= 1 ? 'Termina hoje' : 'Termina em ${ranking.daysLeft} dias'}'
                              ' e recomeça na segunda-feira.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (inClass) ...[
                    const SizedBox(height: 12),
                    if (classCode == null)
                      FilledButton.tonalIcon(
                        onPressed: _joinClass,
                        icon: const Icon(Icons.group_add_outlined),
                        label: const Text('Entrar em uma turma'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Passe o código $classCode aos colegas.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _run((api) => api.leaveClass()),
                            child: const Text('Sair da turma'),
                          ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final entry in ranking.entries) _EntryTile(entry: entry),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final RankingEntry entry;

  static const _medals = [
    Color(0xFFFFB300),
    Color(0xFF9AA5B1),
    Color(0xFFB7791F),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final medal = entry.position <= _medals.length
        ? _medals[entry.position - 1]
        : null;

    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      color: entry.me ? colors.primaryContainer : null,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PlayerProfileScreen(playerId: entry.id, name: entry.name),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: medal == null
                    ? Text(
                        '${entry.position}º',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      )
                    : Icon(Icons.emoji_events_rounded, color: medal, size: 30),
              ),
              const SizedBox(width: 8),
              CharacterAvatar(
                character: characterById(entry.avatar),
                size: 44,
                frame: entry.frame,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.me ? '${entry.name} (você)' : entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    Row(
                      children: [
                        Text(
                          'Nível ${entry.level}',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (entry.insignias > 0) ...[
                          const SizedBox(width: 8),
                          Icon(
                            Icons.shield_rounded,
                            size: 14,
                            color: colors.primary,
                          ),
                          Text(
                            ' ${entry.insignias}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.bolt_rounded, color: GameColors.star, size: 20),
              Text('${entry.xp} XP', style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pede o código da turma. Quem usa um código primeiro cria a turma.
class _ClassCodeDialog extends StatefulWidget {
  const _ClassCodeDialog();

  @override
  State<_ClassCodeDialog> createState() => _ClassCodeDialogState();
}

class _ClassCodeDialogState extends State<_ClassCodeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void submit() => Navigator.of(context).pop(_controller.text.trim());

    return AlertDialog(
      title: const Text('Entrar em uma turma'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Combine um código com os colegas (3 a 12 letras ou números). '
            'Quem digitar o mesmo código entra no mesmo ranking.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            maxLength: 12,
            decoration: const InputDecoration(
              labelText: 'Código da turma',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: submit, child: const Text('Entrar')),
      ],
    );
  }
}
