import { randomUUID } from 'crypto';
import { ContentService } from '../content/content.service';
import {
  GameError, Json, RewardKind, activeCooldown, addCrystals, addDays, badRequest, canAfford,
  computeStreak, conflict, cooldownMinutesFor, dayKey, daysToShield, firstCompletionReward,
  forbidden, isLessonUnlocked, isReviewDue, lessonReward, levelFor, maxMistakes, maxStars,
  nextLesson, notFound, pickLoot, reviewReward, scheduleReview, starsFor, subtractCrystals,
  titleFor, topTitleLevel, unauthorized, weekStart, xpFor, xpPerCorrect, xpPerLevel,
  xpPerfectBonus, xpToReach,
} from './rules';
import { Store } from './store';
import { avatars, classCodePattern, readAvatar, readName } from './validators';

const maxRankingEntries = 30;

/** A conta como o app a vê (sem senha). */
export function toUserJson(content: ContentService, user: Json): Json {
  return {
    id: user.id,
    name: user.name,
    email: user.email,
    avatar: user.avatar ?? avatars[0],
    privacyAccepted: user.privacyVersion === String(content.privacy.version),
    deletionAt: user.deleteAt ?? null,
  };
}
const chestKinds = ['common', 'rare'];

/**
 * As regras do QuizOrtografia: progresso, XP, ofensiva, missões, economia,
 * quiz com corações e dicas, chefões, ranking e dados da conta (LGPD).
 *
 * Trabalha sobre um [Store] já carregado do PostgreSQL (veja `GameService`),
 * por isso é síncrono; quem chama grava o resultado com `store.flush()`.
 */
export class Engine {
  constructor(
    private readonly content: ContentService,
    private readonly store: Store,
    private readonly random: () => number = Math.random,
  ) {}

  private get economy(): Json {
    return this.content.economy;
  }
  private get privacy(): Json {
    return this.content.privacy;
  }
  private get starterAvatars(): string[] {
    return this.economy.starterAvatars;
  }
  private get stageIds(): string[] {
    return this.content.listStageIds();
  }

  // ================================================================ conta

  toUser(user: Json): Json {
    return toUserJson(this.content, user);
  }

  private existing(userId: string): Json {
    return this.store.findUser(userId) ?? this.throwSession();
  }

  private throwSession(): never {
    throw unauthorized('Sessão inválida. Faça login novamente.');
  }

  me(userId: string): Json {
    return this.toUser(this.existing(userId));
  }

  updateUser(userId: string, body: unknown): Json {
    const user = this.existing(userId);
    const changes: Json = body && typeof body === 'object' ? (body as Json) : {};
    if (!('avatar' in changes) && !('name' in changes)) {
      throw badRequest('Informe o que deseja alterar.');
    }
    const name = 'name' in changes ? readName(this.content, body) : user.name;
    if ('avatar' in changes) {
      const avatar = readAvatar(body);
      if (!this.ownsAvatar(userId, avatar, user.avatar)) {
        throw forbidden('Desbloqueie este personagem na loja para usá-lo.');
      }
      user.avatar = avatar;
    }
    user.name = name;
    this.store.saveUser(user);
    return this.toUser(user);
  }

  acceptPrivacy(userId: string): Json {
    const user = this.existing(userId);
    user.privacyVersion = String(this.privacy.version);
    user.privacyAcceptedAt = new Date().toISOString();
    this.store.saveUser(user);
    return this.toUser(user);
  }

  exportData(userId: string): Json {
    const user = this.existing(userId);
    return {
      exportedAt: new Date().toISOString(),
      account: {
        name: user.name,
        email: user.email,
        avatar: user.avatar ?? avatars[0],
        classCode: user.classCode ?? null,
        createdAt: user.createdAt,
        privacy: { version: user.privacyVersion, acceptedAt: user.privacyAcceptedAt },
        deletionAt: user.deleteAt ?? null,
      },
      game: this.store.get(userId),
    };
  }

  requestDeletion(userId: string, body: unknown): Json {
    const user = this.existing(userId);
    const deletion = this.privacy.deletion;
    const confirmation: string = deletion.confirmation;
    const typed = body && typeof body === 'object' ? (body as Json).confirmation : null;
    if (
      typeof typed !== 'string' ||
      typed.trim().replace(/\s+/g, ' ').toUpperCase() !== confirmation
    ) {
      throw badRequest(`Para confirmar, digite exatamente: ${confirmation}`);
    }
    user.deleteAt ??= new Date(Date.now() + deletion.graceDays * 86400000).toISOString();
    this.store.saveUser(user);
    return this.toUser(user);
  }

  cancelDeletion(userId: string): Json {
    const user = this.existing(userId);
    user.deleteAt = null;
    this.store.saveUser(user);
    return this.toUser(user);
  }

  /** Depois de um reset, quem usava um personagem da loja volta a um inicial. */
  private revertToStarterAvatar(userId: string): void {
    const user = this.existing(userId);
    if (!this.starterAvatars.includes(user.avatar ?? '')) {
      user.avatar = this.starterAvatars[0];
      this.store.saveUser(user);
    }
  }

  // ========================================================== progresso

  private today(): string {
    return dayKey(new Date());
  }

  progressOf(userId: string): Json {
    return this.getProgress(userId, this.existing(userId).avatar);
  }

  resetProgress(userId: string): Json {
    this.existing(userId);
    this.store.reset(userId);
    this.revertToStarterAvatar(userId);
    return this.progressOf(userId);
  }

  private getProgress(userId: string, currentAvatar?: string): Json {
    this.settle(userId);

    const economy = this.economy;
    const data = this.store.get(userId);
    const now = new Date();
    const game = this.evaluate(userId);
    const today = dayKey(now);
    const firstReward = firstCompletionReward(economy);
    const boostUntil: string | null = data.xpBoostUntil;
    const boostActive = boostUntil != null && new Date(boostUntil) > now;
    const access = (lessonId: string): Json => ({
      failures: data.failures[lessonId] ?? 0,
      cooldownUntil: activeCooldown(data, lessonId, now),
    });
    const owned: string[] = data.ownedItems;
    const purchasedAvatars: string[] = (economy.shop as Json[])
      .filter((item) => item.type === 'avatar' && owned.includes(item.id))
      .map((item) => item.avatar);
    const level: number = game.level;
    const equipped: Json = data.equipped;
    const stars = (game.stages as Json[]).reduce((sum, stage) => sum + stage.stars, 0);

    return {
      xp: game.xp,
      level,
      levelTitle: titleFor(level),
      xpInLevel: game.xp % xpPerLevel,
      xpPerLevel,
      levelPath: {
        xpPerCorrect,
        xpPerfectBonus,
        levelUpReward: { blue: economy.milestones.levelUpBlue },
        steps: Array.from({ length: Math.max(topTitleLevel, level + 1) }, (_, index) => ({
          level: index + 1,
          title: titleFor(index + 1),
          xpRequired: xpToReach(index + 1),
          cooldownMinutes: cooldownMinutesFor(economy, index + 1),
        })),
      },
      quizzes: data.history.length,
      perfects: game.perfects,
      stars,
      maxStars: game.stages.length * maxStars,
      streak: game.streak,
      wallet: { ...data.wallet },
      shields: data.shields.length,
      maxShields: economy.maxShields,
      ownedAvatars: [
        ...new Set([...this.starterAvatars, ...purchasedAvatars, ...(currentAvatar ? [currentAvatar] : [])]),
      ],
      skipCooldownPrice: economy.failure.skipCooldownPrice,
      chests: { ...data.chests },
      missions: game.missions,
      dailyChest: economy.dailyChest,
      dailyChestEarned: data.dailyChestDay === today,
      extraHearts: data.extraHearts,
      maxExtraHearts: economy.maxExtraHearts,
      xpBoostUntil: boostActive ? boostUntil : null,
      equipped: { frame: equipped.frame ?? null, title: equipped.title ?? null },
      nextLessonId: nextLesson(data, this.stageIds),
      stages: (game.stages as Json[]).map((stage) => {
        const topicId: string = stage.topicId;
        const locked = !isLessonUnlocked(economy, data, topicId, this.stageIds, this.content.bosses);
        const reviewDue = isReviewDue(data, topicId, today);
        const attempts: number = stage.attempts;
        const review = data.reviews[topicId];
        return {
          ...stage,
          ...access(topicId),
          reward: attempts === 0 ? firstReward : reviewDue ? reviewReward(economy) : null,
          reviewDue,
          nextReviewDay: attempts > 0 && !reviewDue ? review.dueDay : null,
          locked,
          unlockPrice: locked ? (economy.lessonUnlocks[topicId] ?? null) : null,
        };
      }),
      bosses: this.content.bosses.map((boss) => {
        const stage = this.stageOf(userId, boss.id);
        const first = stage.attempts === 0;
        return {
          ...stage,
          ...access(boss.id),
          title: boss.title,
          category: boss.category,
          reward: first ? firstReward : null,
          chest: first ? economy.boss.firstVictoryChest : null,
          reviewDue: false,
          nextReviewDay: null,
          locked: !isLessonUnlocked(economy, data, boss.id, this.stageIds, this.content.bosses),
          unlockPrice: null,
        };
      }),
      badges: game.badges,
      achievements: game.achievements,
    };
  }

  /** A vitrine de um jogador, para o ranking e o perfil público. Só lê. */
  private publicSummary(userId: string): Json {
    const data = this.store.get(userId);
    const game = this.evaluate(userId);
    const equipped: Json = data.equipped;
    return {
      xp: game.xp,
      level: game.level,
      levelTitle: titleFor(game.level),
      quizzes: data.history.length,
      perfects: game.perfects,
      stars: (game.stages as Json[]).reduce((sum, stage) => sum + stage.stars, 0),
      maxStars: game.stages.length * maxStars,
      streak: { days: game.streak.days, best: game.streak.best },
      equipped: { frame: equipped.frame ?? null, title: equipped.title ?? null },
      badges: game.badges,
      achievements: game.achievements,
    };
  }

  /**
   * Gasta escudos para salvar a ofensiva, entrega o baú das missões do dia e
   * paga, uma única vez, o prêmio de cada conquista ganha jogando.
   */
  private settle(userId: string): void {
    const data = this.store.get(userId);
    const today = this.today();

    const covered = daysToShield(
      [...this.playedDays(userId), ...(data.protectedDays as string[])],
      today,
      data.shields,
    );
    if (covered.length > 0) {
      this.store.update(userId, (current) => {
        current.shields = [...(current.shields as string[])].sort().slice(covered.length);
        current.protectedDays.push(...covered);
      });
    }

    const game = this.evaluate(userId);
    if ((game.missions as Json[]).every((mission) => mission.done) && data.dailyChestDay !== today) {
      this.store.update(userId, (current) => {
        current.dailyChestDay = today;
        const kind: string = this.economy.dailyChest;
        current.chests[kind] = current.chests[kind] + 1;
      });
    }

    const rewarded: string[] = data.rewardedAchievements;
    const unpaid = this.content.achievements
      .filter(
        (achievement) =>
          achievement.rule.type !== 'purchased' &&
          (game.unlocked as Set<string>).has(achievement.id) &&
          !rewarded.includes(achievement.id),
      )
      .map((achievement) => achievement.id as string);
    if (unpaid.length > 0) {
      const prize: number = this.economy.milestones.achievementGolden;
      this.store.update(userId, (current) => {
        current.rewardedAchievements.push(...unpaid);
        current.wallet = addCrystals(current.wallet, { golden: unpaid.length * prize });
      });
    }
  }

  /** Tudo o que se calcula a partir do histórico. */
  private evaluate(userId: string): Json {
    const data = this.store.get(userId);
    const history: Json[] = data.history;
    const stages = this.stageIds.map((id) => this.stageOf(userId, id));

    const today = this.today();
    const playedToday = history.filter((item) => dayKey(new Date(item.answeredAt)) === today);
    const missions = (this.economy.missions as Json[]).map((mission) => {
      const goal: number = mission.goal;
      const count =
        mission.type === 'lessons'
          ? playedToday.length
          : mission.type === 'perfects'
            ? playedToday.filter((item) => item.score === item.total).length
            : playedToday.reduce((sum, item) => sum + item.score, 0);
      return {
        id: mission.id,
        title: mission.title,
        progress: Math.min(count, goal),
        goal,
        done: count >= goal,
      };
    });

    const xp = history.reduce((sum, item) => sum + this.xpOf(item), 0);
    const level = levelFor(xp);
    const perfects = history.filter((item) => item.score === item.total).length;
    const streak = computeStreak(this.playedDays(userId), today, data.protectedDays);

    const isUnlocked = (id: string, rule: Json): boolean => {
      switch (rule.type) {
        case 'registered': return true;
        case 'purchased': return (data.ownedItems as string[]).includes(`conquista:${id}`);
        case 'quizzes': return history.length >= rule.value;
        case 'perfects': return perfects >= rule.value;
        case 'level': return level >= rule.value;
        case 'streak': return streak.best >= rule.value;
        case 'topicMastered':
          return stages.some((stage) => stage.topicId === rule.topicId && stage.stars === maxStars);
        case 'bossDefeated': return history.some((item) => item.topicId === rule.bossId);
        case 'allCompleted': return stages.every((stage) => stage.stars >= 1);
        case 'allMastered': return stages.every((stage) => stage.stars === maxStars);
        default: return false;
      }
    };

    const badges = this.content.badges.map((badge) => ({
      id: badge.id,
      title: badge.title,
      category: badge.category,
      symbol: badge.symbol,
      color: badge.color,
      earned: history.some((item) => item.topicId === badge.bossId),
    }));
    const unlocked = new Set<string>(
      this.content.achievements
        .filter((achievement) => isUnlocked(achievement.id, achievement.rule))
        .map((achievement) => achievement.id),
    );

    return {
      stages,
      missions,
      xp,
      level,
      perfects,
      streak,
      badges,
      unlocked,
      achievements: this.content.achievements.map((achievement) => {
        const badge = badges.find((item) => item.id === achievement.badgeId);
        return {
          id: achievement.id,
          image: achievement.image ?? null,
          badge: badge ? { symbol: badge.symbol, color: badge.color } : null,
          title: achievement.title,
          description: achievement.description,
          unlocked: unlocked.has(achievement.id),
          exclusive: achievement.rule.type === 'purchased',
        };
      }),
    };
  }

  /** Melhor resultado do jogador em uma lição ou chefão. */
  private stageOf(userId: string, lessonId: string): Json {
    const attempts = (this.store.get(userId).history as Json[]).filter(
      (item) => item.topicId === lessonId,
    );
    let bestScore = 0;
    let bestTotal: number = this.content.getLesson(lessonId).size;
    for (const item of attempts) {
      if (item.score > bestScore) {
        bestScore = item.score;
        bestTotal = item.total;
      }
    }
    return {
      topicId: lessonId,
      stars: starsFor(bestScore, bestTotal),
      bestScore,
      total: bestTotal,
      attempts: attempts.length,
    };
  }

  private playedDays(userId: string): string[] {
    return (this.store.get(userId).history as Json[]).map((item) => dayKey(new Date(item.answeredAt)));
  }

  /** Registros antigos não guardam o XP: vale o da pontuação. */
  private xpOf(item: Json): number {
    return item.xp ?? xpFor(item.score, item.total);
  }

  // =========================================================== economia

  private charge(data: Json, price: Json): void {
    if (!canAfford(data.wallet, price)) throw new GameError(402, 'Cristais insuficientes.');
    data.wallet = subtractCrystals(data.wallet, price);
  }

  openChest(userId: string, kind: string): Json {
    if (!chestKinds.includes(kind)) throw notFound(`Não existe baú "${kind}".`);
    // O progresso antes de abrir entrega baús pendentes (missões do dia).
    this.progressOf(userId);
    if (this.store.get(userId).chests[kind] < 1) {
      throw conflict('Você não tem este baú para abrir.');
    }
    const loot: Json[] = this.economy.chests[kind].loot;
    const prize = addCrystals(pickLoot(loot, this.random()), {});
    this.store.update(userId, (data) => {
      data.chests[kind] = data.chests[kind] - 1;
      data.wallet = addCrystals(data.wallet, prize);
    });
    return { kind, prize, progress: this.progressOf(userId) };
  }

  shopResponse(userId: string): Json {
    // O progresso vem primeiro: ele acerta a carteira antes de listar a loja.
    const progress = this.progressOf(userId);
    return { items: this.listShop(userId), progress };
  }

  private ownsAvatar(userId: string, avatar: string, currentAvatar: string): boolean {
    return (
      avatar === currentAvatar ||
      this.starterAvatars.includes(avatar) ||
      (this.store.get(userId).ownedItems as string[]).includes(`avatar:${avatar}`)
    );
  }

  private listShop(userId: string): Json[] {
    const data = this.store.get(userId);
    const currentAvatar: string = this.existing(userId).avatar;
    const boostUntil: string | null = data.xpBoostUntil;
    const boostActive = boostUntil != null && new Date(boostUntil) > new Date();
    const equipped: Json = data.equipped;

    return (this.economy.shop as Json[]).map((item) => {
      let owned: number;
      let maxOwned: number | null;
      switch (item.type) {
        case 'shield': owned = data.shields.length; maxOwned = this.economy.maxShields; break;
        case 'extraHeart': owned = data.extraHearts; maxOwned = this.economy.maxExtraHearts; break;
        case 'xpBoost': owned = boostActive ? 1 : 0; maxOwned = 1; break;
        case 'exchange': owned = 0; maxOwned = null; break;
        case 'avatar':
          owned = this.ownsAvatar(userId, item.avatar, currentAvatar) ? 1 : 0;
          maxOwned = 1;
          break;
        default:
          owned = (data.ownedItems as string[]).includes(item.id) ? 1 : 0;
          maxOwned = 1;
      }
      return {
        id: item.id,
        type: item.type,
        title: item.title,
        description: item.description,
        price: item.price,
        ...(item.type === 'exchange' ? { gives: item.gives } : {}),
        ...(item.type === 'avatar' ? { avatar: item.avatar } : {}),
        ...(item.type === 'achievement' ? { achievementId: item.achievementId } : {}),
        ...(item.type === 'cosmetic'
          ? { slot: item.slot, value: item.value, equipped: equipped[item.slot] === item.value }
          : {}),
        owned,
        maxOwned,
        canBuy: (maxOwned == null || owned < maxOwned) && canAfford(data.wallet, item.price),
      };
    });
  }

  private findItem(itemId: string): Json {
    const item = (this.economy.shop as Json[]).find((candidate) => candidate.id === itemId);
    if (!item) throw notFound(`Item "${itemId}" não existe na loja.`);
    return item;
  }

  buy(userId: string, itemId: string): Json {
    const item = this.findItem(itemId);
    const view = this.listShop(userId).find((candidate) => candidate.id === itemId)!;
    const maxOwned: number | null = view.maxOwned;
    if (maxOwned != null && view.owned >= maxOwned) {
      throw conflict(
        item.type === 'shield' || item.type === 'extraHeart'
          ? `Você já tem o máximo de ${maxOwned} deste item.`
          : item.type === 'xpBoost'
            ? 'O XP em dobro já está ativo.'
            : 'Você já tem este item.',
      );
    }

    const today = this.today();
    this.store.update(userId, (data) => {
      this.charge(data, item.price);
      switch (item.type) {
        case 'shield': data.shields.push(today); break;
        case 'extraHeart': data.extraHearts = data.extraHearts + 1; break;
        case 'xpBoost':
          data.xpBoostUntil = new Date(Date.now() + item.minutes * 60000).toISOString();
          break;
        case 'exchange': data.wallet = addCrystals(data.wallet, item.gives); break;
        case 'cosmetic':
          data.ownedItems.push(item.id);
          // Comprou, já sai usando.
          data.equipped[item.slot] = item.value;
          break;
        case 'avatar':
        case 'achievement':
          data.ownedItems.push(item.id);
          break;
      }
    });
    return this.shopResponse(userId);
  }

  toggleEquip(userId: string, itemId: string): Json {
    const item = this.findItem(itemId);
    if (item.type !== 'cosmetic') throw badRequest('Este item não é de usar no perfil.');
    if (!(this.store.get(userId).ownedItems as string[]).includes(item.id)) {
      throw conflict('Compre este item antes de usar.');
    }
    this.store.update(userId, (data) => {
      if (data.equipped[item.slot] === item.value) delete data.equipped[item.slot];
      else data.equipped[item.slot] = item.value;
    });
    return this.shopResponse(userId);
  }

  private isLessonUnlockedFor(userId: string, lessonId: string): boolean {
    return isLessonUnlocked(
      this.economy, this.store.get(userId), lessonId, this.stageIds, this.content.bosses,
    );
  }

  unlockLesson(userId: string, topicId: string): Json {
    this.content.getQuestions(topicId);
    if (this.isLessonUnlockedFor(userId, topicId)) throw conflict('Esta lição já está liberada.');
    this.store.update(userId, (data) => {
      this.charge(data, this.economy.lessonUnlocks[topicId]);
      data.unlockedTopics.push(topicId);
    });
    return this.progressOf(userId);
  }

  private cooldownUntil(userId: string, lessonId: string): string | null {
    return activeCooldown(this.store.get(userId), lessonId, new Date());
  }

  skipCooldown(userId: string, lessonId: string): Json {
    if (this.cooldownUntil(userId, lessonId) == null) {
      throw badRequest('Esta lição não está em espera.');
    }
    this.store.update(userId, (data) => {
      this.charge(data, this.economy.failure.skipCooldownPrice);
      delete data.cooldowns[lessonId];
    });
    return this.progressOf(userId);
  }

  /**
   * Derrota: cobra a penalidade (até onde o saldo alcançar) e põe a lição em
   * espera, por um tempo que cresce com o nível do jogador.
   */
  private applyFailure(userId: string, lessonId: string, level: number): Json {
    const failure = this.economy.failure;
    const minutes = cooldownMinutesFor(this.economy, level);
    const cooldownUntil = minutes > 0 ? new Date(Date.now() + minutes * 60000).toISOString() : null;

    const penalty = this.store.update(userId, (data) => {
      const wallet: Json = data.wallet;
      const charged = {
        yellow: Math.min(wallet.yellow, failure.penaltyYellow),
        blue: 0,
        golden: 0,
      };
      data.wallet = subtractCrystals(wallet, charged);
      if (cooldownUntil != null) data.cooldowns[lessonId] = cooldownUntil;
      data.failures[lessonId] = (data.failures[lessonId] ?? 0) + 1;
      return charged;
    });
    return { penalty, cooldownUntil, skipPrice: failure.skipCooldownPrice };
  }

  // ================================================================ quiz

  private attemptOf(userId: string, lessonId: string): Json | undefined {
    return this.store.get(userId).attempts[lessonId];
  }

  startQuiz(userId: string, lessonId: string): Json {
    const lesson = this.content.getLesson(lessonId);
    const boss: boolean = lesson.boss;

    if (!this.isLessonUnlockedFor(userId, lessonId)) {
      throw forbidden(
        boss
          ? 'Conclua todas as lições desta categoria para enfrentar o chefão.'
          : 'Desbloqueie esta lição para jogar.',
      );
    }
    // Quem abandonou um chefão e voltou depois do tempo perdeu a tentativa.
    if (this.isAttemptExpired(this.attemptOf(userId, lessonId))) {
      this.fail(userId, lessonId, true);
    }
    const cooldownUntil = this.cooldownUntil(userId, lessonId);
    if (cooldownUntil != null) {
      throw conflict('Esta lição está em espera depois da última derrota.', {
        cooldownUntil,
        skipPrice: this.economy.failure.skipCooldownPrice,
      });
    }

    const attempt: Json = this.store.update(userId, (data) => {
      const attempts: Json = data.attempts;
      if (attempts[lessonId]?.questionIds == null) attempts[lessonId] = this.newAttempt(lesson);
      if (boss) attempts[lessonId].deadline ??= this.newDeadline();
      return attempts[lessonId];
    });
    return {
      topicId: lessonId,
      topicTitle: lesson.title,
      boss,
      questions: this.questionsOf(lesson, attempt).map((question) => ({
        id: question.id,
        statement: question.statement,
        options: this.shuffled(question, attempt),
        eliminated: attempt.eliminated[question.id] ?? [],
      })),
      answered: Object.keys(attempt.answers).length,
      heartsLeft: maxMistakes - attempt.mistakes,
      maxHearts: maxMistakes,
      hints: this.hintsOf(attempt),
      timer: this.timerOf(attempt),
    };
  }

  /** Compra uma dica: elimina uma opção errada ou revela uma pista. */
  buyHint(userId: string, lessonId: string): Json {
    const lesson = this.content.getLesson(lessonId);
    const attempt = this.attemptOf(userId, lessonId);
    if (attempt?.questionIds == null) throw conflict('Comece a lição antes de pedir uma dica.');
    const hints = this.economy.hints;
    const perAttempt: number = hints.perAttempt;
    if (attempt.hintsUsed >= perAttempt) {
      throw conflict(`Você já usou as ${perAttempt} dicas desta tentativa.`);
    }

    const question = this.currentQuestion(lesson, attempt);
    const questionId: string = question.id;
    const order: number[] = attempt.optionOrders[questionId];
    const eliminated: number[] = attempt.eliminated[questionId] ?? [];
    const wrong = order
      .map((original, position) => ({ original, position }))
      .filter(({ original, position }) => original !== question.answerIndex && !eliminated.includes(position))
      .map(({ position }) => position);
    const topicId = this.content.topicOfQuestion(questionId);
    const clues = this.content.getClues(topicId);
    const shown: number = attempt.clues[topicId] ?? 0;

    // Sempre sobram pelo menos duas opções: a certa e uma errada.
    const eliminate = wrong.length >= 2;
    if (!eliminate && shown >= clues.length) throw conflict('Não há mais dicas para esta pergunta.');

    this.store.update(userId, (data) => this.charge(data, hints.price));
    const clue = this.store.update(userId, (data) => {
      const current: Json = data.attempts[lessonId];
      current.hintsUsed = current.hintsUsed + 1;
      if (eliminate) {
        const pick = wrong[Math.floor(this.random() * wrong.length)];
        current.eliminated[questionId] = [...eliminated, pick];
        return null;
      }
      current.clues[topicId] = shown + 1;
      return clues[shown];
    });

    return {
      questionId,
      eliminated: attempt.eliminated[questionId] ?? [],
      clue,
      hints: this.hintsOf(attempt),
      progress: this.progressOf(userId),
    };
  }

  answer(userId: string, lessonId: string, body: unknown): Json {
    const lesson = this.content.getLesson(lessonId);
    const attempt = this.attemptOf(userId, lessonId);
    if (attempt?.questionIds == null) throw conflict('Comece a lição antes de responder.');

    if (this.isAttemptExpired(attempt)) {
      return {
        correct: false,
        correctIndex: -1,
        explanation: '',
        heartsLeft: maxMistakes - attempt.mistakes,
        extraHeartUsed: false,
        status: 'failed',
        failure: this.fail(userId, lessonId, true),
        progress: this.progressOf(userId),
      };
    }

    const question = this.currentQuestion(lesson, attempt);
    const questionId: string = question.id;
    const order: number[] = attempt.optionOrders[questionId];
    const map: Json = body && typeof body === 'object' ? (body as Json) : {};
    const optionIndex = map.optionIndex;
    if (
      map.questionId !== questionId ||
      !Number.isInteger(optionIndex) ||
      optionIndex < 0 ||
      optionIndex >= order.length ||
      (attempt.eliminated[questionId] ?? []).includes(optionIndex)
    ) {
      throw badRequest(
        `Envie "questionId" ("${questionId}", a próxima pergunta) e um "optionIndex" válido.`,
      );
    }

    const correctIndex = order.indexOf(question.answerIndex);
    const correct = optionIndex === correctIndex;
    // Um coração extra da loja é gasto sozinho no erro que encerraria a lição.
    const extraHeartUsed: boolean = this.store.update(userId, (data) => {
      const current: Json = data.attempts[lessonId];
      current.answers[questionId] = optionIndex;
      if (correct) return false;
      current.mistakes = current.mistakes + 1;
      if (current.mistakes < maxMistakes || data.extraHearts < 1) return false;
      data.extraHearts = data.extraHearts - 1;
      current.mistakes = current.mistakes - 1;
      return true;
    });

    const outcome: Json = {
      correct,
      correctIndex,
      explanation: question.explanation,
      heartsLeft: maxMistakes - attempt.mistakes,
      extraHeartUsed,
    };

    if (attempt.mistakes >= maxMistakes) {
      return {
        ...outcome,
        status: 'failed',
        failure: this.fail(userId, lessonId, false),
        progress: this.progressOf(userId),
      };
    }

    if (Object.keys(attempt.answers).length < attempt.questionIds.length) {
      return { ...outcome, status: 'playing' };
    }

    const result = this.complete(userId, lesson, attempt);
    return { ...outcome, status: 'completed', result, progress: this.progressOf(userId) };
  }

  timeout(userId: string, lessonId: string): Json {
    const attempt = this.attemptOf(userId, lessonId);
    if (attempt?.questionIds == null) {
      throw conflict('Não há tentativa em andamento nesta lição.');
    }
    if (!this.isAttemptExpired(attempt)) {
      return { status: 'playing', timer: this.timerOf(attempt) };
    }
    return {
      status: 'failed',
      timer: this.timerOf(attempt),
      failure: this.fail(userId, lessonId, true),
      progress: this.progressOf(userId),
    };
  }

  /** Encerra a tentativa como derrota: penalidade, espera e contagem. */
  private fail(userId: string, lessonId: string, timedOut: boolean): Json {
    this.store.update(userId, (data) => delete data.attempts[lessonId]);
    const level: number = this.progressOf(userId).level;
    return { ...this.applyFailure(userId, lessonId, level), timedOut };
  }

  private isAttemptExpired(attempt?: Json): boolean {
    const deadline: string | undefined = attempt?.deadline;
    return deadline != null && new Date(deadline) <= new Date();
  }

  private timerOf(attempt: Json): Json | null {
    const deadline: string | undefined = attempt.deadline;
    if (deadline == null) return null;
    const left = new Date(deadline).getTime() - Date.now();
    return {
      totalSeconds: this.economy.boss.timeLimitSeconds,
      secondsLeft: Math.max(0, Math.ceil(left / 1000)),
    };
  }

  /** Registra a lição concluída e paga XP, cristais e baús. */
  private complete(userId: string, lesson: Json, attempt: Json): Json {
    const lessonId: string = lesson.id;
    const boss: boolean = lesson.boss;
    const economy = this.economy;
    const orders: Json = attempt.optionOrders;
    const answers: Json = attempt.answers;
    const corrections = this.questionsOf(lesson, attempt).map((question) => {
      const id: string = question.id;
      const correctIndex = (orders[id] as number[]).indexOf(question.answerIndex);
      return {
        questionId: id,
        statement: question.statement,
        options: this.shuffled(question, attempt),
        selectedIndex: answers[id],
        correctIndex,
        correct: answers[id] === correctIndex,
        explanation: question.explanation,
      };
    });
    const score = corrections.filter((item) => item.correct).length;
    const total = corrections.length;
    const stars = starsFor(score, total);
    const now = new Date();
    const today = dayKey(now);

    const before = this.progressOf(userId);
    const data = this.store.get(userId);
    const previous = (data.history as Json[]).filter((item) => item.topicId === lessonId);
    // Chefões não têm revisão: depois da primeira vitória, só repetição.
    const kind: RewardKind =
      previous.length === 0 ? 'first' : !boss && isReviewDue(data, lessonId, today) ? 'review' : 'replay';
    const beforeStreak: Json = before.streak;
    const reward = lessonReward(economy, {
      stars,
      fullXp: xpFor(score, total),
      kind,
      firstLessonOfDay: beforeStreak.lessonsToday === 0,
      firstPerfect: score === total && !previous.some((item) => item.score === item.total),
    });
    const boostUntil: string | null = data.xpBoostUntil;
    const xpBoosted = boostUntil != null && new Date(boostUntil) > now;
    const xp = reward.xp * (xpBoosted ? 2 : 1);

    const record: Json = {
      id: randomUUID(),
      topicId: lessonId,
      topicTitle: lesson.title,
      score,
      total,
      answeredAt: now.toISOString(),
      xp,
      crystals: reward.crystals,
    };
    this.store.update(userId, (current) => {
      delete current.attempts[lessonId];
      current.history.push(record);
      current.wallet = addCrystals(current.wallet, reward.crystals);
      if (!boss) scheduleReview(economy, current, lessonId, today, kind);
    });

    // Marcos alcançados com esta lição. O prêmio das conquistas novas e o baú
    // das missões do dia são entregues pelo próprio cálculo do progresso.
    const reached = this.progressOf(userId);
    const milestones = economy.milestones;
    const streakExtended = beforeStreak.lessonsToday === 0;
    const levelUpBlue = (reached.level - before.level) * milestones.levelUpBlue;
    this.store.update(userId, (current) => {
      current.wallet = addCrystals(current.wallet, { blue: levelUpBlue });
    });
    const grantChest = (chest: string) =>
      this.store.update(userId, (current) => {
        current.chests[chest] = current.chests[chest] + 1;
      });
    if (streakExtended && reached.streak.days % 7 === 0) grantChest(milestones.streakWeekChest);
    if (boss && kind === 'first') grantChest(economy.boss.firstVictoryChest);
    const after = this.progressOf(userId);

    const alreadyUnlocked = new Set<string>(
      (before.achievements as Json[]).filter((item) => item.unlocked).map((item) => item.id),
    );
    const newAchievements = (after.achievements as Json[]).filter(
      (item) => item.unlocked && !alreadyUnlocked.has(item.id),
    );
    const beforeChests: Json = before.chests;
    const afterChests: Json = after.chests;

    return {
      ...record,
      corrections,
      xpEarned: xp,
      crystalsEarned: addCrystals(reward.crystals, {
        blue: levelUpBlue,
        golden: newAchievements.length * milestones.achievementGolden,
      }),
      kind,
      xpBoosted,
      chestsEarned: chestKinds.flatMap((chest) =>
        Array.from({ length: Math.max(0, afterChests[chest] - beforeChests[chest]) }, () => chest),
      ),
      nextLessonId: nextLesson(this.store.get(userId), this.stageIds),
      stars,
      leveledUp: after.level > before.level,
      streakExtended,
      newAchievements,
    };
  }

  /** Sorteia as perguntas da tentativa e a ordem das opções de cada uma. */
  private newAttempt(lesson: Json): Json {
    const picked = this.shuffle(lesson.pool as Json[]).slice(0, lesson.size);
    return {
      questionIds: picked.map((question) => question.id),
      optionOrders: Object.fromEntries(
        picked.map((question) => [
          question.id,
          this.shuffle(Array.from({ length: question.options.length }, (_, i) => i)),
        ]),
      ),
      answers: {},
      mistakes: 0,
      hintsUsed: 0,
      eliminated: {},
      clues: {},
      ...(lesson.boss ? { deadline: this.newDeadline() } : {}),
    };
  }

  private newDeadline(): string {
    return new Date(Date.now() + this.economy.boss.timeLimitSeconds * 1000).toISOString();
  }

  private questionsOf(lesson: Json, attempt: Json): Json[] {
    const byId = new Map<string, Json>((lesson.pool as Json[]).map((q) => [q.id, q]));
    return (attempt.questionIds as string[]).map((id) => byId.get(id)!);
  }

  private currentQuestion(lesson: Json, attempt: Json): Json {
    return this.questionsOf(lesson, attempt)[Object.keys(attempt.answers).length];
  }

  private shuffled(question: Json, attempt: Json): string[] {
    return (attempt.optionOrders[question.id] as number[]).map((original) => question.options[original]);
  }

  private hintsOf(attempt: Json): Json {
    const hints = this.economy.hints;
    return {
      used: attempt.hintsUsed,
      max: hints.perAttempt,
      price: hints.price,
      clues: Object.entries(attempt.clues as Record<string, number>).flatMap(([topicId, shown]) =>
        this.content.getClues(topicId).slice(0, shown),
      ),
    };
  }

  /** Fisher–Yates. */
  private shuffle<T>(items: T[]): T[] {
    const result = [...items];
    for (let index = result.length - 1; index > 0; index--) {
      const other = Math.floor(this.random() * (index + 1));
      [result[index], result[other]] = [result[other], result[index]];
    }
    return result;
  }

  // ===================================================== favoritos/histórico

  favorites(userId: string): Json[] {
    return (this.store.get(userId).favorites as string[])
      .filter((topicId) => this.content.hasTopic(topicId))
      .map((topicId) => this.content.getTopicSummary(topicId));
  }

  addFavorite(userId: string, topicId: string): void {
    this.content.getTopic(topicId);
    if (!(this.store.get(userId).favorites as string[]).includes(topicId)) {
      this.store.update(userId, (data) => data.favorites.push(topicId));
    }
  }

  removeFavorite(userId: string, topicId: string): void {
    if ((this.store.get(userId).favorites as string[]).includes(topicId)) {
      this.store.update(userId, (data) => {
        data.favorites = (data.favorites as string[]).filter((id) => id !== topicId);
      });
    }
  }

  /** Do mais recente ao mais antigo; [limit] e [offset] paginam (lazy loading). */
  history(userId: string, limit?: number, offset = 0): { items: Json[]; total: number } {
    const all = [...(this.store.get(userId).history as Json[])].reverse();
    return {
      items: limit == null ? all.slice(offset) : all.slice(offset, offset + limit),
      total: all.length,
    };
  }

  // ============================================================== ranking

  /** Quem pediu a exclusão da conta já não aparece para os outros. */
  private players(): Json[] {
    return this.store.allUsers().filter((user) => user.deleteAt == null);
  }

  private weekXp(userId: string): number {
    const monday = weekStart(this.today());
    return (this.store.get(userId).history as Json[])
      .filter((item) => dayKey(new Date(item.answeredAt)) >= monday)
      .reduce((sum, item) => sum + this.xpOf(item), 0);
  }

  parseScope(raw?: string): 'class' | 'global' | null {
    if (raw == null) return null;
    if (raw !== 'class' && raw !== 'global') throw badRequest('Ranking desconhecido.');
    return raw;
  }

  ranking(userId: string, scope: 'class' | 'global' | null): Json {
    const today = this.today();
    const classCode: string | null = this.store.findUser(userId)?.classCode ?? null;
    const shown = scope ?? (classCode != null ? 'class' : 'global');

    const ranked = this.players()
      .filter((user) => shown === 'global' || (classCode != null && user.classCode === classCode))
      .map((user) => {
        const summary = this.publicSummary(user.id);
        return {
          id: user.id,
          name: user.name,
          avatar: user.avatar ?? avatars[0],
          frame: summary.equipped.frame,
          level: summary.level,
          badges: (summary.badges as Json[]).filter((badge) => badge.earned).length,
          xp: this.weekXp(user.id),
          me: user.id === userId,
        };
      })
      .sort((a, b) => b.xp - a.xp || a.name.toLowerCase().localeCompare(b.name.toLowerCase()))
      .map((entry, index) => ({ position: index + 1, ...entry }));

    const nextWeek = new Date(`${addDays(weekStart(today), 7)}T00:00:00Z`).getTime();
    return {
      scope: shown,
      classCode,
      daysLeft: Math.round((nextWeek - new Date(`${today}T00:00:00Z`).getTime()) / 86400000),
      // Os primeiros colocados e, se ficou de fora, o próprio jogador.
      entries: ranked.filter((entry) => entry.position <= maxRankingEntries || entry.me),
    };
  }

  playerProfile(viewerId: string, playerId: string): Json {
    const user = this.players().find((candidate) => candidate.id === playerId);
    if (!user) throw notFound('Jogador não encontrado.');

    const summary = this.publicSummary(user.id);
    const { achievements, ...rest } = summary;
    return {
      id: user.id,
      name: user.name,
      avatar: user.avatar ?? avatars[0],
      ...rest,
      weekXp: this.weekXp(user.id),
      achievements: (achievements as Json[]).filter((item) => item.unlocked),
      achievementsTotal: (achievements as Json[]).length,
      me: user.id === viewerId,
    };
  }

  joinClass(userId: string, body: unknown): Json {
    const raw = body && typeof body === 'object' ? (body as Json).code : null;
    const code = typeof raw === 'string' ? raw.trim().toUpperCase() : '';
    if (!classCodePattern.test(code)) {
      throw badRequest('O código da turma deve ter de 3 a 12 letras ou números.');
    }
    this.setClass(userId, code);
    return this.ranking(userId, 'class');
  }

  leaveClass(userId: string): Json {
    this.setClass(userId, null);
    return this.ranking(userId, 'class');
  }

  private setClass(userId: string, classCode: string | null): void {
    const user = this.existing(userId);
    user.classCode = classCode;
    this.store.saveUser(user);
  }
}
