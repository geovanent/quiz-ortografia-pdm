import 'progress.dart';

/// Os dois recortes do ranking semanal.
enum RankingScope {
  classroom('class', 'Turma'),
  global('global', 'Global');

  const RankingScope(this.key, this.label);

  /// Como a API chama este recorte.
  final String key;
  final String label;
}

class RankingEntry {
  const RankingEntry({
    required this.id,
    required this.position,
    required this.name,
    required this.avatar,
    required this.frame,
    required this.level,
    required this.insignias,
    required this.xp,
    required this.me,
  });

  /// Identificador público, para abrir o perfil do jogador.
  final String id;
  final int position;
  final String name;
  final String avatar;

  /// Moldura em uso, se houver.
  final String? frame;
  final int level;

  /// Insígnias de chefão já conquistadas.
  final int insignias;

  /// XP ganho desde segunda-feira.
  final int xp;
  final bool me;

  factory RankingEntry.fromJson(Map<String, dynamic> json) => RankingEntry(
    id: json['id'] as String,
    position: json['position'] as int,
    name: json['name'] as String,
    avatar: json['avatar'] as String,
    frame: json['frame'] as String?,
    level: json['level'] as int? ?? 1,
    insignias: json['badges'] as int? ?? 0,
    xp: json['xp'] as int,
    me: json['me'] as bool,
  );
}

/// Ranking semanal de XP: o global ou o da turma do jogador.
class Ranking {
  const Ranking({
    required this.scope,
    required this.classCode,
    required this.daysLeft,
    required this.entries,
  });

  final RankingScope scope;

  /// Turma do jogador; nulo se ele ainda não entrou em uma.
  final String? classCode;

  /// Dias até o ranking recomeçar (1 = termina hoje).
  final int daysLeft;

  /// Vazio no ranking da turma de quem não tem turma.
  final List<RankingEntry> entries;

  factory Ranking.fromJson(Map<String, dynamic> json) => Ranking(
    scope: RankingScope.values.firstWhere(
      (scope) => scope.key == json['scope'],
      orElse: () => RankingScope.global,
    ),
    classCode: json['classCode'] as String?,
    daysLeft: (json['daysLeft'] as num).round(),
    entries: (json['entries'] as List)
        .map((item) => RankingEntry.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

/// O perfil de um jogador como os outros o veem.
class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.name,
    required this.avatar,
    required this.frame,
    required this.title,
    required this.level,
    required this.xp,
    required this.weekXp,
    required this.stars,
    required this.maxStars,
    required this.streakDays,
    required this.bestStreak,
    required this.insignias,
    required this.achievements,
    required this.achievementsTotal,
    required this.me,
  });

  final String id;
  final String name;
  final String avatar;
  final String? frame;

  /// O título em uso: o comprado na loja ou o do nível.
  final String title;
  final int level;
  final int xp;
  final int weekXp;
  final int stars;
  final int maxStars;
  final int streakDays;
  final int bestStreak;
  final List<Insignia> insignias;

  /// Só as conquistas já desbloqueadas.
  final List<Achievement> achievements;
  final int achievementsTotal;
  final bool me;

  factory PlayerProfile.fromJson(Map<String, dynamic> json) {
    final equipped = json['equipped'] as Map?;
    final streak = json['streak'] as Map;
    return PlayerProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      avatar: json['avatar'] as String,
      frame: equipped?['frame'] as String?,
      title: equipped?['title'] as String? ?? json['levelTitle'] as String,
      level: json['level'] as int,
      xp: json['xp'] as int,
      weekXp: json['weekXp'] as int,
      stars: json['stars'] as int,
      maxStars: json['maxStars'] as int,
      streakDays: streak['days'] as int,
      bestStreak: streak['best'] as int,
      insignias: (json['badges'] as List)
          .map((item) => Insignia.fromJson(item as Map<String, dynamic>))
          .toList(),
      achievements: (json['achievements'] as List)
          .map((item) => Achievement.fromJson(item as Map<String, dynamic>))
          .toList(),
      achievementsTotal: json['achievementsTotal'] as int,
      me: json['me'] as bool,
    );
  }
}
