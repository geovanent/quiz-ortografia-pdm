class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.avatar,
    this.privacyAccepted = true,
    this.deletionAt,
  });

  final String id;
  final String name;
  final String email;

  /// Id do personagem escolhido (ver `characters`).
  final String avatar;

  /// Falso para quem ainda não aceitou a versão atual da política.
  final bool privacyAccepted;

  /// Quando a conta será apagada, se o jogador pediu a exclusão.
  final DateTime? deletionAt;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    avatar: json['avatar'] as String? ?? 'cecilia',
    privacyAccepted: json['privacyAccepted'] as bool? ?? true,
    deletionAt: json['deletionAt'] == null
        ? null
        : DateTime.parse(json['deletionAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar': avatar,
    'privacyAccepted': privacyAccepted,
    'deletionAt': deletionAt?.toIso8601String(),
  };
}
