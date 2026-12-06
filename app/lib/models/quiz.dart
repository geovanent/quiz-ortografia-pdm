import 'crystals.dart';
import 'progress.dart';

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.statement,
    required this.options,
    this.eliminated = const [],
  });

  final String id;
  final String statement;

  /// Embaralhadas pelo servidor a cada tentativa.
  final List<String> options;

  /// Posições de opções erradas já eliminadas por dica.
  final List<int> eliminated;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
    id: json['id'] as String,
    statement: json['statement'] as String,
    options: (json['options'] as List).cast<String>(),
    eliminated: ((json['eliminated'] as List?) ?? const []).cast<int>(),
  );
}

/// Dicas da tentativa em andamento: quantas já foram usadas, o preço da
/// próxima e as pistas já reveladas.
class LessonHints {
  const LessonHints({
    this.used = 0,
    this.max = 0,
    this.price = const Crystals(),
    this.clues = const [],
  });

  final int used;
  final int max;
  final Crystals price;
  final List<String> clues;

  bool get hasMore => used < max;

  factory LessonHints.fromJson(Map<String, dynamic>? json) => json == null
      ? const LessonHints()
      : LessonHints(
          used: json['used'] as int,
          max: json['max'] as int,
          price: Crystals.fromJson(json['price'] as Map<String, dynamic>?),
          clues: (json['clues'] as List).cast<String>(),
        );
}

/// O que uma dica comprada trouxe para a pergunta atual.
class HintPurchase {
  const HintPurchase({
    required this.eliminated,
    required this.clue,
    required this.hints,
    required this.progress,
  });

  /// Opções erradas eliminadas na pergunta atual.
  final List<int> eliminated;

  /// Pista revelada agora, quando a dica não eliminou uma opção.
  final String? clue;
  final LessonHints hints;
  final Progress progress;

  factory HintPurchase.fromJson(Map<String, dynamic> json) => HintPurchase(
    eliminated: (json['eliminated'] as List).cast<int>(),
    clue: json['clue'] as String?,
    hints: LessonHints.fromJson(json['hints'] as Map<String, dynamic>),
    progress: Progress.fromJson(json['progress'] as Map<String, dynamic>),
  );
}

/// O relógio de uma tentativa com tempo limitado (só os chefões têm).
class LessonTimer {
  const LessonTimer({required this.totalSeconds, required this.secondsLeft});

  final int totalSeconds;

  /// Calculado pela API, para não depender do relógio do aparelho.
  final int secondsLeft;

  static LessonTimer? fromJson(Map<String, dynamic>? json) => json == null
      ? null
      : LessonTimer(
          totalSeconds: json['totalSeconds'] as int,
          secondsLeft: json['secondsLeft'] as int,
        );
}

/// Uma tentativa de lição, nova ou retomada de onde o jogador parou.
class Quiz {
  const Quiz({
    required this.topicId,
    required this.topicTitle,
    required this.questions,
    required this.answered,
    required this.heartsLeft,
    this.boss = false,
    this.hints = const LessonHints(),
    this.timer,
  });

  final String topicId;
  final String topicTitle;

  /// Lição de chefão: mais perguntas, misturando uma categoria inteira.
  final bool boss;
  final List<QuizQuestion> questions;

  /// Quantas perguntas já foram respondidas nesta tentativa.
  final int answered;
  final int heartsLeft;
  final LessonHints hints;

  /// Tempo para terminar; nulo nas lições comuns.
  final LessonTimer? timer;

  factory Quiz.fromJson(Map<String, dynamic> json) => Quiz(
    topicId: json['topicId'] as String,
    topicTitle: json['topicTitle'] as String,
    boss: json['boss'] as bool? ?? false,
    questions: (json['questions'] as List)
        .map((item) => QuizQuestion.fromJson(item as Map<String, dynamic>))
        .toList(),
    answered: json['answered'] as int,
    heartsLeft: json['heartsLeft'] as int,
    hints: LessonHints.fromJson(json['hints'] as Map<String, dynamic>?),
    timer: LessonTimer.fromJson(json['timer'] as Map<String, dynamic>?),
  );
}

/// O que a derrota custou: cristais perdidos e a espera para jogar de novo.
class QuizFailure {
  const QuizFailure({
    required this.penalty,
    required this.cooldownUntil,
    required this.skipPrice,
    this.timedOut = false,
  });

  final Crystals penalty;

  /// Nulo quando o nível do jogador ainda não tem espera.
  final DateTime? cooldownUntil;

  /// Preço para jogar de novo sem esperar.
  final Crystals skipPrice;

  /// A derrota veio do relógio do chefão, não dos corações.
  final bool timedOut;

  factory QuizFailure.fromJson(Map<String, dynamic> json) => QuizFailure(
    penalty: Crystals.fromJson(json['penalty'] as Map<String, dynamic>?),
    cooldownUntil: json['cooldownUntil'] == null
        ? null
        : DateTime.parse(json['cooldownUntil'] as String),
    skipPrice: Crystals.fromJson(json['skipPrice'] as Map<String, dynamic>?),
    timedOut: json['timedOut'] as bool? ?? false,
  );
}

/// Resposta da API ao aviso de que o relógio do chefão zerou.
class TimeoutOutcome {
  const TimeoutOutcome({this.timer, this.failure, this.progress});

  /// O relógio segundo a API, quando para ela ainda resta tempo.
  final LessonTimer? timer;

  /// Preenchido quando o tempo acabou mesmo e a tentativa foi perdida.
  final QuizFailure? failure;
  final Progress? progress;

  factory TimeoutOutcome.fromJson(Map<String, dynamic> json) => TimeoutOutcome(
    timer: LessonTimer.fromJson(json['timer'] as Map<String, dynamic>?),
    failure: json['failure'] == null
        ? null
        : QuizFailure.fromJson(json['failure'] as Map<String, dynamic>),
    progress: json['progress'] == null
        ? null
        : Progress.fromJson(json['progress'] as Map<String, dynamic>),
  );
}

/// Resposta da API a cada pergunta respondida. É o servidor quem conta os
/// corações e decide quando a lição acabou.
class AnswerOutcome {
  const AnswerOutcome({
    required this.correct,
    required this.correctIndex,
    required this.explanation,
    required this.heartsLeft,
    required this.extraHeartUsed,
    required this.failure,
    required this.result,
    required this.progress,
  });

  final bool correct;
  final int correctIndex;
  final String explanation;
  final int heartsLeft;

  /// Um coração extra da loja evitou a derrota nesta resposta.
  final bool extraHeartUsed;

  /// Preenchido quando os corações (ou o tempo do chefão) acabaram.
  final QuizFailure? failure;

  /// Preenchido quando a lição foi concluída.
  final QuizResult? result;

  /// Progresso atualizado, quando a tentativa termina.
  final Progress? progress;

  factory AnswerOutcome.fromJson(Map<String, dynamic> json) => AnswerOutcome(
    correct: json['correct'] as bool,
    correctIndex: json['correctIndex'] as int,
    explanation: json['explanation'] as String,
    heartsLeft: json['heartsLeft'] as int,
    extraHeartUsed: json['extraHeartUsed'] as bool? ?? false,
    failure: json['failure'] == null
        ? null
        : QuizFailure.fromJson(json['failure'] as Map<String, dynamic>),
    result: json['result'] == null
        ? null
        : QuizResult.fromJson(json['result'] as Map<String, dynamic>),
    progress: json['progress'] == null
        ? null
        : Progress.fromJson(json['progress'] as Map<String, dynamic>),
  );
}

class Correction {
  const Correction({
    required this.statement,
    required this.options,
    required this.selectedIndex,
    required this.correctIndex,
    required this.correct,
    required this.explanation,
  });

  final String statement;
  final List<String> options;
  final int selectedIndex;
  final int correctIndex;
  final bool correct;
  final String explanation;

  factory Correction.fromJson(Map<String, dynamic> json) => Correction(
    statement: json['statement'] as String,
    options: (json['options'] as List).cast<String>(),
    selectedIndex: json['selectedIndex'] as int,
    correctIndex: json['correctIndex'] as int,
    correct: json['correct'] as bool,
    explanation: json['explanation'] as String,
  );
}

/// Como uma conclusão foi paga: primeira vez, revisão vencida ou repetição
/// (que não rende cristais).
enum RewardKind { first, review, replay }

/// Resultado de um quiz. A correção e as recompensas só vêm preenchidas logo
/// após o envio; os itens do histórico trazem apenas a pontuação.
class QuizResult {
  const QuizResult({
    required this.id,
    required this.topicId,
    required this.topicTitle,
    required this.score,
    required this.total,
    required this.answeredAt,
    this.corrections = const [],
    this.xpEarned = 0,
    this.crystalsEarned = const Crystals(),
    this.kind = RewardKind.first,
    this.xpBoosted = false,
    this.chestsEarned = const [],
    this.nextLessonId,
    this.stars = 0,
    this.leveledUp = false,
    this.streakExtended = false,
    this.newAchievements = const [],
  });

  final String id;
  final String topicId;
  final String topicTitle;
  final int score;
  final int total;
  final DateTime answeredAt;
  final List<Correction> corrections;
  final int xpEarned;
  final Crystals crystalsEarned;
  final RewardKind kind;

  /// O XP veio em dobro por causa do item da loja.
  final bool xpBoosted;

  /// Baús ganhos com esta lição.
  final List<ChestKind> chestsEarned;

  /// A próxima lição da trilha, para seguir jogando.
  final String? nextLessonId;
  final int stars;
  final bool leveledUp;

  /// Verdadeiro na primeira lição do dia, que mantém ou inicia a ofensiva.
  final bool streakExtended;
  final List<Achievement> newAchievements;

  factory QuizResult.fromJson(Map<String, dynamic> json) => QuizResult(
    id: json['id'] as String,
    topicId: json['topicId'] as String,
    topicTitle: json['topicTitle'] as String,
    score: json['score'] as int,
    total: json['total'] as int,
    answeredAt: DateTime.parse(json['answeredAt'] as String),
    corrections: ((json['corrections'] as List?) ?? const [])
        .map((item) => Correction.fromJson(item as Map<String, dynamic>))
        .toList(),
    xpEarned: json['xpEarned'] as int? ?? 0,
    crystalsEarned: Crystals.fromJson(
      json['crystalsEarned'] as Map<String, dynamic>?,
    ),
    kind: RewardKind.values.byName(json['kind'] as String? ?? 'first'),
    xpBoosted: json['xpBoosted'] as bool? ?? false,
    chestsEarned: ((json['chestsEarned'] as List?) ?? const [])
        .map((item) => ChestKind.values.byName(item as String))
        .toList(),
    nextLessonId: json['nextLessonId'] as String?,
    stars: json['stars'] as int? ?? 0,
    leveledUp: json['leveledUp'] as bool? ?? false,
    streakExtended: json['streakExtended'] as bool? ?? false,
    newAchievements: ((json['newAchievements'] as List?) ?? const [])
        .map((item) => Achievement.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}
