import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/character.dart';
import '../models/privacy.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/character_avatar.dart';
import '../widgets/insignia.dart';
import '../widgets/level_path_sheet.dart';
import '../widgets/login_required.dart';
import '../widgets/stat_card.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';
import 'my_data_screen.dart';
import 'privacy_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _changeCharacter(
    BuildContext context,
    String current,
    List<String> owned,
  ) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Escolha seu personagem',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              CharacterPicker(
                selectedId: current,
                availableIds: owned,
                onSelected: (id) => Navigator.of(sheetContext).pop(id),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || chosen == current) return;
    try {
      await session.changeAvatar(chosen);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _resetProgress(BuildContext context) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('Resetar progresso?'),
        content: const Text(
          'Isso apaga todo o seu histórico: XP, nível, estrelas, ofensiva, '
          'conquistas, favoritos, cristais e tudo o que você comprou na loja. '
          'Você começa um jogo novo e não dá para desfazer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Apagar tudo'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await session.resetProgress();
      messenger.showSnackBar(
        const SnackBar(content: Text('Progresso resetado. Bom jogo novo!')),
      );
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _rename(BuildContext context, String current) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(current: current),
    );
    if (name == null || name == current) return;
    try {
      await session.rename(name);
      messenger.showSnackBar(const SnackBar(content: Text('Nome alterado.')));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  /// A conta não some na hora: fica agendada, e dá para voltar atrás.
  Future<void> _deleteAccount(BuildContext context) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final policy = await context.read<ApiClient>().getPrivacy();
      if (!context.mounted) return;
      final typed = await showDialog<String>(
        context: context,
        builder: (_) => _DeleteAccountDialog(policy: policy),
      );
      if (typed == null) return;
      await session.requestDeletion(typed);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final user = session.user;
    if (user == null) {
      return const LoginRequired(
        message:
            'Você está navegando como visitante.\n'
            'Entre para jogar as fases, ganhar XP e desbloquear conquistas.',
      );
    }

    final theme = Theme.of(context);
    final progress = session.progress;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: CharacterAvatar(
            character: characterById(user.avatar),
            size: 132,
            frame: progress?.frame,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        Text(
          user.email,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (progress != null) ...[
          const SizedBox(height: 8),
          Center(
            child: ActionChip(
              avatar: Icon(
                Icons.route_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              label: Text('Nível ${progress.level} · ${progress.displayTitle}'),
              labelStyle: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
              tooltip: 'Ver a trilha de níveis',
              onPressed: () => showLevelPath(context, progress),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              StatCard(
                icon: Icons.bolt_rounded,
                color: theme.colorScheme.primary,
                value: '${progress.xp}',
                label: 'XP',
              ),
              StatCard(
                icon: Icons.star_rounded,
                color: GameColors.star,
                value: '${progress.stars}/${progress.maxStars}',
                label: 'Estrelas',
              ),
            ],
          ),
          Row(
            children: [
              StatCard(
                icon: Icons.local_fire_department_rounded,
                color: GameColors.flame,
                value: '${progress.streakDays}',
                label: 'Ofensiva (recorde ${progress.bestStreak})',
              ),
              StatCard(
                icon: Icons.emoji_events_rounded,
                color: GameColors.success,
                value:
                    '${progress.unlockedAchievements}/'
                    '${progress.achievements.length}',
                label: 'Conquistas',
              ),
            ],
          ),
        ],
        if (progress != null) ...[
          if (progress.insignias.isNotEmpty) ...[
            const SizedBox(height: 4),
            InsigniaShelf(insignias: progress.insignias),
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Chip(
                avatar: Icon(
                  Icons.shield_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                label: Text(
                  'Escudos: ${progress.shields}/${progress.maxShields}',
                ),
              ),
              Chip(
                avatar: const Icon(
                  Icons.favorite_rounded,
                  size: 18,
                  color: GameColors.heart,
                ),
                label: Text(
                  'Corações extras: '
                  '${progress.extraHearts}/${progress.maxExtraHearts}',
                ),
              ),
              Chip(
                avatar: const Icon(
                  Icons.inventory_2_rounded,
                  size: 18,
                  color: GameColors.star,
                ),
                label: Text('Baús: ${progress.chestCount}'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        FilledButton.tonalIcon(
          onPressed: () => _changeCharacter(
            context,
            user.avatar,
            progress?.ownedAvatars ?? [user.avatar],
          ),
          icon: const Icon(Icons.switch_account_outlined),
          label: const Text('Trocar personagem'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => _rename(context, user.name),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar nome'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Histórico')),
                body: const HistoryScreen(),
              ),
            ),
          ),
          icon: const Icon(Icons.history),
          label: const Text('Ver histórico'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Favoritos')),
                body: const FavoritesScreen(),
              ),
            ),
          ),
          icon: const Icon(Icons.favorite_outline),
          label: const Text('Meus favoritos'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: session.logout,
          icon: const Icon(Icons.logout),
          label: const Text('Sair'),
        ),
        const SizedBox(height: 24),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          onPressed: () => _resetProgress(context),
          icon: const Icon(Icons.restart_alt_rounded),
          label: const Text('Resetar progresso'),
        ),
        const Divider(height: 40),
        Text(
          'Privacidade e dados',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PrivacyPolicyScreen(),
            ),
          ),
          icon: const Icon(Icons.privacy_tip_outlined),
          label: const Text('Política de Privacidade'),
        ),
        TextButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const MyDataScreen())),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Ver meus dados'),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          onPressed: () => _deleteAccount(context),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Apagar conta e dados'),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.current});

  final String current;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar nome'),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Nome',
          helperText: 'É o nome que os outros veem no ranking.',
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_name.text.trim()),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Pede a exclusão da conta: só libera com a frase digitada por inteiro.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.policy});

  final PrivacyPolicy policy;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final policy = widget.policy;
    return AlertDialog(
      icon: const Icon(Icons.delete_forever_rounded),
      iconColor: theme.colorScheme.error,
      title: const Text('Apagar conta e dados?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sua conta sai do ranking agora e é apagada de vez em '
              '${policy.graceDays} dias, com tudo o que está nela: nome, '
              'e-mail, progresso, conquistas, insígnias, cristais e compras.',
            ),
            const SizedBox(height: 8),
            Text(
              'Se mudar de ideia nesse prazo, é só entrar na conta e cancelar '
              'a exclusão. Depois dele, não dá para recuperar nada.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Para confirmar, digite:', style: theme.textTheme.labelLarge),
            Text(
              policy.confirmation,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _typed,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Confirmação',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: policy.confirms(_typed.text)
              ? () => Navigator.of(context).pop(_typed.text)
              : null,
          child: const Text('Apagar minha conta'),
        ),
      ],
    );
  }
}
