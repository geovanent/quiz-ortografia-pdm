import 'dart:ui' show Color;

import 'crystals.dart';

/// Os tipos de baú, do mais comum ao mais raro.
enum ChestKind {
  common('Baú comum'),
  rare('Baú raro');

  const ChestKind(this.title);

  final String title;
}

/// Uma meta do dia. Cumprir todas rende um baú.
class Mission {
  const Mission({
    required this.id,
    required this.title,
    required this.progress,
    required this.goal,
    required this.done,
  });

  final String id;
  final String title;
  final int progress;
  final int goal;
  final bool done;

  factory Mission.fromJson(Map<String, dynamic> json) => Mission(
    id: json['id'] as String,
    title: json['title'] as String,
    progress: json['progress'] as int,
    goal: json['goal'] as int,
    done: json['done'] as bool,
  );
}

/// Uma lição da trilha ou o chefão de uma categoria.
class StageProgress {
  const StageProgress({
    required this.topicId,
    required this.stars,
    required this.bestScore,
    required this.total,
    required this.attempts,
    required this.failures,
    required this.reward,
    required this.reviewDue,
    required this.locked,
    this.title,
    this.category,
    this.chest,
    required this.unlockPrice,
    required this.cooldownUntil,
  });

  final String topicId;
  final int stars;
  final int bestScore;
  final int total;
  final int attempts;

  /// Quantas vezes o jogador ficou sem corações nesta lição.
  final int failures;

  /// O máximo que concluir agora rende (primeira vez ou revisão vencida);
  /// vazio quando repetir não paga cristais.
  final Crystals reward;

  /// Lição já concluída que voltou a pagar (revisão espaçada).
  final bool reviewDue;

  /// Só nos chefões: o título, a categoria e o baú da primeira vitória.
  final String? title;
  final String? category;
  final ChestKind? chest;

  bool get completed => attempts > 0;

  /// Lição ainda não comprada; [unlockPrice] é quanto custa liberar.
  final bool locked;
  final Crystals unlockPrice;

  /// Fim da espera depois de uma derrota, se ainda não passou.
  final DateTime? cooldownUntil;

  bool get coolingDown =>
      cooldownUntil != null && cooldownUntil!.isAfter(DateTime.now());

  factory StageProgress.fromJson(Map<String, dynamic> json) => StageProgress(
    topicId: json['topicId'] as String,
    stars: json['stars'] as int,
    bestScore: json['bestScore'] as int,
    total: json['total'] as int,
    attempts: json['attempts'] as int,
    failures: json['failures'] as int? ?? 0,
    reward: Crystals.fromJson(json['reward'] as Map<String, dynamic>?),
    reviewDue: json['reviewDue'] as bool? ?? false,
    title: json['title'] as String?,
    category: json['category'] as String?,
    chest: json['chest'] == null
        ? null
        : ChestKind.values.byName(json['chest'] as String),
    locked: json['locked'] as bool? ?? false,
    unlockPrice: Crystals.fromJson(
      json['unlockPrice'] as Map<String, dynamic>?,
    ),
    cooldownUntil: json['cooldownUntil'] == null
        ? null
        : DateTime.parse(json['cooldownUntil'] as String),
  );
}

/// O desenho de uma insígnia: as letras e a cor do escudo.
class InsigniaStyle {
  const InsigniaStyle({required this.symbol, required this.color});

  final String symbol;
  final Color color;

  factory InsigniaStyle.fromJson(Map<String, dynamic> json) => InsigniaStyle(
    symbol: json['symbol'] as String,
    // "#RRGGBB" → cor opaca.
    color: Color(
      0xFF000000 | int.parse((json['color'] as String).substring(1), radix: 16),
    ),
  );
}

/// Insígnia de uma categoria, ganha ao vencer o chefão dela.
class Insignia {
  const Insignia({
    required this.id,
    required this.title,
    required this.category,
    required this.style,
    required this.earned,
  });

  final String id;
  final String title;
  final String category;
  final InsigniaStyle style;
  final bool earned;

  factory Insignia.fromJson(Map<String, dynamic> json) => Insignia(
    id: json['id'] as String,
    title: json['title'] as String,
    category: json['category'] as String,
    style: InsigniaStyle.fromJson(json),
    earned: json['earned'] as bool,
  );
}

class Achievement {
  const Achievement({
    required this.id,
    required this.image,
    required this.title,
    required this.description,
    required this.unlocked,
    this.insignia,
    this.exclusive = false,
  });

  final String id;

  /// Número da ilustração no pacote do personagem (ver `GameCharacter`);
  /// nulo nas conquistas de chefão, que mostram a [insignia].
  final int? image;
  final InsigniaStyle? insignia;
  final String title;
  final String description;
  final bool unlocked;

  /// Só pode ser obtida na loja.
  final bool exclusive;

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
    id: json['id'] as String,
    image: json['image'] as int?,
    insignia: json['badge'] == null
        ? null
        : InsigniaStyle.fromJson(json['badge'] as Map<String, dynamic>),
    title: json['title'] as String,
    description: json['description'] as String,
    unlocked: json['unlocked'] as bool,
    exclusive: json['exclusive'] as bool? ?? false,
  );
}

/// Um degrau da trilha de níveis mostrada no perfil.
class LevelStep {
  const LevelStep({
    required this.level,
    required this.title,
    required this.xpRequired,
    required this.cooldownMinutes,
  });

  final int level;
  final String title;

  /// XP total necessário para chegar a este nível.
  final int xpRequired;

  /// Espera depois de uma derrota para quem está neste nível.
  final int cooldownMinutes;

  factory LevelStep.fromJson(Map<String, dynamic> json) => LevelStep(
    level: json['level'] as int,
    title: json['title'] as String,
    xpRequired: json['xpRequired'] as int,
    cooldownMinutes: json['cooldownMinutes'] as int,
  );
}

/// O caminho dos níveis: o que cada um pede e como se ganha XP.
class LevelPath {
  const LevelPath({
    this.xpPerCorrect = 0,
    this.xpPerfectBonus = 0,
    this.levelUpReward = const Crystals(),
    this.steps = const [],
  });

  final int xpPerCorrect;
  final int xpPerfectBonus;

  /// Prêmio pago a cada nível alcançado.
  final Crystals levelUpReward;
  final List<LevelStep> steps;

  factory LevelPath.fromJson(Map<String, dynamic>? json) => json == null
      ? const LevelPath()
      : LevelPath(
          xpPerCorrect: json['xpPerCorrect'] as int,
          xpPerfectBonus: json['xpPerfectBonus'] as int,
          levelUpReward: Crystals.fromJson(
            json['levelUpReward'] as Map<String, dynamic>?,
          ),
          steps: (json['steps'] as List)
              .map((item) => LevelStep.fromJson(item as Map<String, dynamic>))
              .toList(),
        );
}

/// Progresso do jogador, calculado pela API a partir do histórico.
class Progress {
  const Progress({
    required this.xp,
    required this.level,
    required this.levelTitle,
    required this.xpInLevel,
    required this.xpPerLevel,
    required this.levelPath,
    required this.quizzes,
    required this.stars,
    required this.maxStars,
    required this.streakDays,
    required this.bestStreak,
    required this.lessonsToday,
    required this.wallet,
    required this.shields,
    required this.maxShields,
    required this.ownedAvatars,
    required this.skipCooldownPrice,
    required this.chests,
    required this.missions,
    required this.dailyChest,
    required this.dailyChestEarned,
    required this.extraHearts,
    required this.maxExtraHearts,
    required this.xpBoostUntil,
    required this.frame,
    required this.title,
    required this.nextLessonId,
    required this.bosses,
    required this.stages,
    required this.insignias,
    required this.achievements,
  });

  final int xp;
  final int level;
  final String levelTitle;
  final int xpInLevel;
  final int xpPerLevel;
  final LevelPath levelPath;
  final int quizzes;
  final int stars;
  final int maxStars;

  /// Ofensiva: dias seguidos com pelo menos uma lição concluída.
  final int streakDays;
  final int bestStreak;
  final int lessonsToday;

  final Crystals wallet;

  /// Escudos de ofensiva guardados.
  final int shields;
  final int maxShields;

  /// Ids dos personagens que o jogador pode usar.
  final List<String> ownedAvatars;

  /// Quanto custa jogar de novo sem esperar depois de uma derrota.
  final Crystals skipCooldownPrice;

  /// Baús guardados, por abrir.
  final Map<ChestKind, int> chests;
  final List<Mission> missions;

  /// Baú das missões do dia, e se ele já foi entregue hoje.
  final ChestKind dailyChest;
  final bool dailyChestEarned;

  final int extraHearts;
  final int maxExtraHearts;

  /// Até quando o XP em dobro vale; nulo se não está ativo.
  final DateTime? xpBoostUntil;

  /// Cosméticos em uso: a moldura do personagem e o título do perfil.
  final String? frame;
  final String? title;

  /// A próxima missão da trilha; nulo se todas foram concluídas.
  final String? nextLessonId;
  final List<StageProgress> bosses;
  final List<StageProgress> stages;

  /// Uma insígnia por chefão, ganha ou não.
  final List<Insignia> insignias;
  final List<Achievement> achievements;

  int get unlockedAchievements =>
      achievements.where((achievement) => achievement.unlocked).length;

  /// A fase conta como concluída depois de uma lição terminada com corações.
  bool isCompleted(String topicId) => (stageFor(topicId)?.attempts ?? 0) > 0;

  /// O título comprado na loja, se houver; senão, o do nível.
  String get displayTitle => title ?? levelTitle;

  int get chestCount => chests.values.fold(0, (sum, count) => sum + count);

  bool get xpBoostActive => xpBoostUntil?.isAfter(DateTime.now()) ?? false;

  /// Lições já concluídas cuja revisão voltou a pagar.
  int get reviewsDue => stages.where((stage) => stage.reviewDue).length;

  /// Procura entre as lições e os chefões.
  StageProgress? stageFor(String topicId) {
    for (final stage in [...stages, ...bosses]) {
      if (stage.topicId == topicId) return stage;
    }
    return null;
  }

  StageProgress? bossOf(String category) {
    for (final boss in bosses) {
      if (boss.category == category) return boss;
    }
    return null;
  }

  int starsFor(String topicId) => stageFor(topicId)?.stars ?? 0;

  factory Progress.fromJson(Map<String, dynamic> json) => Progress(
    xp: json['xp'] as int,
    level: json['level'] as int,
    levelTitle: json['levelTitle'] as String,
    xpInLevel: json['xpInLevel'] as int,
    xpPerLevel: json['xpPerLevel'] as int,
    levelPath: LevelPath.fromJson(json['levelPath'] as Map<String, dynamic>?),
    quizzes: json['quizzes'] as int,
    stars: json['stars'] as int,
    maxStars: json['maxStars'] as int,
    streakDays: (json['streak'] as Map)['days'] as int,
    bestStreak: (json['streak'] as Map)['best'] as int,
    lessonsToday: (json['streak'] as Map)['lessonsToday'] as int,
    wallet: Crystals.fromJson(json['wallet'] as Map<String, dynamic>?),
    shields: json['shields'] as int? ?? 0,
    maxShields: json['maxShields'] as int? ?? 0,
    ownedAvatars: ((json['ownedAvatars'] as List?) ?? const []).cast<String>(),
    skipCooldownPrice: Crystals.fromJson(
      json['skipCooldownPrice'] as Map<String, dynamic>?,
    ),
    chests: {
      for (final kind in ChestKind.values)
        kind: (json['chests'] as Map?)?[kind.name] as int? ?? 0,
    },
    missions: ((json['missions'] as List?) ?? const [])
        .map((item) => Mission.fromJson(item as Map<String, dynamic>))
        .toList(),
    dailyChest: ChestKind.values.byName(
      json['dailyChest'] as String? ?? 'common',
    ),
    dailyChestEarned: json['dailyChestEarned'] as bool? ?? false,
    extraHearts: json['extraHearts'] as int? ?? 0,
    maxExtraHearts: json['maxExtraHearts'] as int? ?? 0,
    xpBoostUntil: json['xpBoostUntil'] == null
        ? null
        : DateTime.parse(json['xpBoostUntil'] as String),
    frame: (json['equipped'] as Map?)?['frame'] as String?,
    title: (json['equipped'] as Map?)?['title'] as String?,
    nextLessonId: json['nextLessonId'] as String?,
    bosses: ((json['bosses'] as List?) ?? const [])
        .map((item) => StageProgress.fromJson(item as Map<String, dynamic>))
        .toList(),
    stages: (json['stages'] as List)
        .map((item) => StageProgress.fromJson(item as Map<String, dynamic>))
        .toList(),
    insignias: ((json['badges'] as List?) ?? const [])
        .map((item) => Insignia.fromJson(item as Map<String, dynamic>))
        .toList(),
    achievements: (json['achievements'] as List)
        .map((item) => Achievement.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}
