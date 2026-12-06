import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/character.dart';
import '../models/crystals.dart';
import '../models/progress.dart';
import '../models/shop.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/async_loader.dart';
import '../widgets/character_avatar.dart';
import '../widgets/crystal.dart';
import '../widgets/login_required.dart';
import '../widgets/spend_dialog.dart';
import 'achievements_screen.dart';

/// Loja: onde os cristais ganhos nas lições são gastos.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  List<ShopItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (context.read<Session>().isLoggedIn) _load();
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    setState(() => _error = null);
    try {
      final shop = await context.read<ApiClient>().getShop();
      session.applyProgress(shop.progress);
      if (mounted) setState(() => _items = shop.items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _buy(ShopItem item) async {
    final api = context.read<ApiClient>();
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    final bought = await confirmSpend(
      context,
      title: item.title,
      message: item.description,
      price: item.price,
      onConfirm: () async {
        final shop = await api.buyItem(item.id);
        session.applyProgress(shop.progress);
        if (mounted) setState(() => _items = shop.items);
      },
    );
    if (bought) {
      messenger.showSnackBar(
        SnackBar(content: Text('Você comprou: ${item.title}')),
      );
    }
  }

  /// Põe em uso (ou tira) um cosmético que o jogador já tem.
  Future<void> _toggleEquip(ShopItem item) async {
    final session = context.read<Session>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final shop = await context.read<ApiClient>().toggleEquip(item.id);
      session.applyProgress(shop.progress);
      if (mounted) setState(() => _items = shop.items);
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
        message: 'Entre para ganhar cristais nas lições e gastar na loja.',
      );
    }
    final items = _items;
    final progress = session.progress;
    if (_error != null) {
      return MessageView(
        icon: Icons.cloud_off_outlined,
        message: _error!,
        actionLabel: 'Tentar novamente',
        onAction: _load,
      );
    }
    if (items == null || progress == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _Wallet(wallet: progress.wallet),
          const SizedBox(height: 8),
          for (final item in items)
            _ItemCard(
              item: item,
              progress: progress,
              character: characterById(user.avatar),
              onBuy: () => _buy(item),
              onToggleEquip: () => _toggleEquip(item),
            ),
        ],
      ),
    );
  }
}

class _Wallet extends StatelessWidget {
  const _Wallet({required this.wallet});

  final Crystals wallet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Row(
          children: [
            for (final kind in CrystalKind.values)
              Expanded(
                child: Column(
                  children: [
                    CrystalIcon(kind, size: 30),
                    const SizedBox(height: 4),
                    Text(
                      '${wallet.of(kind)}',
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(kind.plural, style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.progress,
    required this.character,
    required this.onBuy,
    required this.onToggleEquip,
  });

  final ShopItem item;
  final Progress progress;
  final GameCharacter character;
  final VoidCallback onBuy;
  final VoidCallback onToggleEquip;

  /// Rótulo de quem já tem o item, ou nulo se ainda dá para comprar mais.
  String? get _ownedLabel => switch (item.type) {
    ShopItemType.shield ||
    ShopItemType.extraHeart => 'Guardados: ${item.owned}/${item.maxOwned}',
    ShopItemType.exchange => null,
    ShopItemType.xpBoost =>
      progress.xpBoostActive
          ? 'Ativo por mais ${formatWait(progress.xpBoostUntil!)}'
          : null,
    ShopItemType.cosmetic =>
      item.soldOut ? (item.equipped ? 'Em uso' : 'Você já tem') : null,
    _ => item.soldOut ? 'Você já tem' : null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ownedLabel = _ownedLabel;

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(dimension: 64, child: _picture(colors)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    item.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (ownedLabel != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      ownedLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: GameColors.success,
                      ),
                    ),
                  ],
                  if (item.type == ShopItemType.cosmetic && item.soldOut) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: onToggleEquip,
                        child: Text(item.equipped ? 'Tirar' : 'Usar'),
                      ),
                    ),
                  ],
                  if (!item.soldOut) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CrystalRow(item.price),
                        if (!item.gives.isEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.arrow_forward_rounded, size: 18),
                          ),
                          CrystalRow(item.gives),
                        ],
                        const Spacer(),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                          ),
                          // Sem saldo o botão continua ativo: o diálogo
                          // mostra quanto falta.
                          onPressed: onBuy,
                          child: Text(
                            item.type == ShopItemType.exchange
                                ? 'Forjar'
                                : 'Comprar',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picture(ColorScheme colors) {
    Widget badge(IconData icon, Color color) => DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Icon(icon, color: color, size: 34),
    );

    switch (item.type) {
      case ShopItemType.shield:
        return badge(Icons.shield_rounded, colors.primary);
      case ShopItemType.extraHeart:
        return badge(Icons.favorite_rounded, GameColors.heart);
      case ShopItemType.xpBoost:
        return badge(Icons.bolt_rounded, GameColors.star);
      case ShopItemType.cosmetic:
        return item.slot == 'frame'
            ? CharacterAvatar(character: character, size: 64, frame: item.value)
            : badge(Icons.workspace_premium_rounded, colors.tertiary);
      case ShopItemType.exchange:
        return badge(Icons.auto_awesome_rounded, GameColors.flame);
      case ShopItemType.avatar:
        return CharacterAvatar(
          character: characterById(item.avatar ?? ''),
          size: 64,
        );
      case ShopItemType.achievement:
        final achievement = progress.achievements
            .where((candidate) => candidate.id == item.achievementId)
            .firstOrNull;
        if (achievement == null) {
          return badge(Icons.emoji_events_rounded, GameColors.star);
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AchievementArt(achievement: achievement, character: character),
        );
    }
  }
}
