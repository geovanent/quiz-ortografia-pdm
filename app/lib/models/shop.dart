import 'crystals.dart';

enum ShopItemType {
  shield,
  extraHeart,
  xpBoost,
  avatar,
  cosmetic,
  achievement,
  exchange,
}

class ShopItem {
  const ShopItem({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.price,
    required this.gives,
    required this.avatar,
    required this.achievementId,
    required this.slot,
    required this.value,
    required this.equipped,
    required this.owned,
    required this.maxOwned,
    required this.canBuy,
  });

  final String id;
  final ShopItemType type;
  final String title;
  final String description;
  final Crystals price;

  /// O que uma troca na forja entrega (vazio nos outros itens).
  final Crystals gives;
  final String? avatar;
  final String? achievementId;

  /// Cosméticos: onde o item aparece (`frame` ou `title`) e o seu valor.
  final String? slot;
  final String? value;

  /// Cosmético em uso no perfil.
  final bool equipped;

  /// Quantos o jogador tem e o máximo permitido (nulo = sem limite).
  final int owned;
  final int? maxOwned;

  /// Falso se já atingiu o máximo ou se faltam cristais.
  final bool canBuy;

  bool get soldOut => maxOwned != null && owned >= maxOwned!;

  factory ShopItem.fromJson(Map<String, dynamic> json) => ShopItem(
    id: json['id'] as String,
    type: ShopItemType.values.byName(json['type'] as String),
    title: json['title'] as String,
    description: json['description'] as String,
    price: Crystals.fromJson(json['price'] as Map<String, dynamic>?),
    gives: Crystals.fromJson(json['gives'] as Map<String, dynamic>?),
    avatar: json['avatar'] as String?,
    achievementId: json['achievementId'] as String?,
    slot: json['slot'] as String?,
    value: json['value'] as String?,
    equipped: json['equipped'] as bool? ?? false,
    owned: json['owned'] as int,
    maxOwned: json['maxOwned'] as int?,
    canBuy: json['canBuy'] as bool,
  );
}
