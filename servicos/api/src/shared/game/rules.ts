import { HttpException } from '@nestjs/common';

/** Objeto JSON genérico: os dados de jogo são documentos, como no front original. */
export type Json = Record<string, any>;

/** Erro HTTP com o corpo `{ statusCode, message, ...extra }`, que o app lê. */
export class GameError extends HttpException {
  constructor(status: number, message: string, extra: Json = {}) {
    super({ statusCode: status, message, ...extra }, status);
  }
}

export const badRequest = (message: string) => new GameError(400, message);
export const unauthorized = (message: string) => new GameError(401, message);
export const forbidden = (message: string) => new GameError(403, message);
export const notFound = (message: string) => new GameError(404, message);
export const conflict = (message: string, extra: Json = {}) =>
  new GameError(409, message, extra);

export const xpPerCorrect = 10;
export const xpPerfectBonus = 20;
export const xpPerLevel = 100;
export const maxStars = 5;

/** Corações: no terceiro erro a lição recomeça e não é registrada. */
export const maxMistakes = 3;

const levelTitles: [number, string][] = [
  [10, 'Imortal da Academia'],
  [8, 'Mestre das Letras'],
  [5, 'Revisor'],
  [3, 'Escriba'],
  [1, 'Aprendiz'],
];

/** Último nível que muda de título; a trilha de níveis vai pelo menos até ele. */
export const topTitleLevel = levelTitles[0][0];

export const xpFor = (score: number, total: number) =>
  score * xpPerCorrect + (score === total ? xpPerfectBonus : 0);

/** De 0 a 5, proporcional aos acertos; 5 só com tudo certo. */
export const starsFor = (score: number, total: number) =>
  total === 0 ? 0 : Math.floor((score / total) * maxStars);

export const levelFor = (xp: number) => 1 + Math.floor(xp / xpPerLevel);

/** XP total necessário para chegar ao nível [level]. */
export const xpToReach = (level: number) => (level - 1) * xpPerLevel;

export const titleFor = (level: number) =>
  levelTitles.find(([min]) => level >= min)![1];

// ------------------------------------------------------------------ datas

/** Fuso do jogo (America/Bahia): UTC-3 o ano todo, sem horário de verão. */
const offsetMs = -3 * 3600 * 1000;
const dayMs = 24 * 3600 * 1000;

const formatDay = (date: Date) => date.toISOString().slice(0, 10);
const parseDay = (day: string) => new Date(`${day}T00:00:00Z`);

/** Dia do calendário (AAAA-MM-DD) de um instante, no fuso do jogo. */
export const dayKey = (date: Date) =>
  formatDay(new Date(date.getTime() + offsetMs));

/** O instante (UTC) em que começa o [day] no fuso do jogo. */
export const startOfDay = (day: string) =>
  new Date(parseDay(day).getTime() - offsetMs);

export const addDays = (day: string, days: number) =>
  formatDay(new Date(parseDay(day).getTime() + days * dayMs));

const previousDay = (day: string) => addDays(day, -1);

/** A segunda-feira da semana de [day]; o ranking semanal recomeça nela. */
export const weekStart = (day: string) =>
  addDays(day, -((parseDay(day).getUTCDay() + 6) % 7));

/**
 * Ofensiva a partir dos dias em que houve lição ([days], um item por lição).
 * A sequência atual continua valendo se a última lição foi ontem. Dias em
 * [protectedDays] (cobertos por escudo) não quebram a sequência nem somam.
 */
export function computeStreak(
  days: string[],
  today: string,
  protectedDays: string[] = [],
): Json {
  const played = new Set(days);
  const shielded = new Set(protectedDays);
  const runEndingAt = (day: string) => {
    let length = 0;
    for (
      let cursor = day;
      played.has(cursor) || shielded.has(cursor);
      cursor = previousDay(cursor)
    ) {
      if (played.has(cursor)) length++;
    }
    return length;
  };
  return {
    days: runEndingAt(played.has(today) ? today : previousDay(today)),
    best: Math.max(0, ...[...played].map(runEndingAt)),
    lessonsToday: days.filter((day) => day === today).length,
  };
}

/**
 * Dias sem lição que os escudos cobrem para a ofensiva não quebrar. Devolve
 * vazio se não há o que proteger ou se os escudos não bastam.
 */
export function daysToShield(
  activeDays: string[],
  today: string,
  shields: string[],
): string[] {
  if (activeDays.length === 0) return [];
  const active = new Set(activeDays);
  const missed: string[] = [];
  for (let cursor = previousDay(today); !active.has(cursor); cursor = previousDay(cursor)) {
    missed.unshift(cursor);
    if (missed.length > shields.length) return [];
  }
  const available = [...shields].sort();
  for (let index = 0; index < missed.length; index++) {
    if (available[index] > missed[index]) return [];
  }
  return missed;
}

// ---------------------------------------------------------------- economia

const kinds = ['yellow', 'blue', 'golden'];
const amount = (price: Json | undefined, kind: string): number =>
  Number(price?.[kind] ?? 0);

export const addCrystals = (a: Json, b: Json): Json =>
  Object.fromEntries(kinds.map((kind) => [kind, amount(a, kind) + amount(b, kind)]));

export const canAfford = (wallet: Json, price: Json) =>
  kinds.every((kind) => amount(wallet, kind) >= amount(price, kind));

export const subtractCrystals = (wallet: Json, price: Json): Json =>
  Object.fromEntries(kinds.map((kind) => [kind, amount(wallet, kind) - amount(price, kind)]));

const completed = (data: Json): Set<string> =>
  new Set((data.history as Json[]).map((item) => item.topicId));

/** A primeira lição da trilha que o jogador ainda não concluiu. */
export function nextLesson(data: Json, stageIds: string[]): string | null {
  const done = completed(data);
  return stageIds.find((id) => !done.has(id)) ?? null;
}

/**
 * Liberada se for gratuita, comprada, já concluída ou a próxima da trilha.
 * Um chefão se libera quando todas as lições da categoria foram concluídas.
 */
export function isLessonUnlocked(
  config: Json,
  data: Json,
  lessonId: string,
  stageIds: string[],
  bosses: Json[],
): boolean {
  const done = completed(data);
  const boss = bosses.find((item) => item.id === lessonId);
  if (boss) return (boss.topicIds as string[]).every((id) => done.has(id));
  return (
    config.lessonUnlocks[lessonId] == null ||
    (data.unlockedTopics as string[]).includes(lessonId) ||
    done.has(lessonId) ||
    nextLesson(data, stageIds) === lessonId
  );
}

/** Minutos de espera após uma derrota para um jogador de nível [level]. */
export function cooldownMinutesFor(config: Json, level: number): number {
  const failure = config.failure;
  const byLevel: number[] = failure.cooldownMinutesByLevel;
  const minutes =
    level <= byLevel.length
      ? byLevel[level - 1]
      : byLevel[byLevel.length - 1] +
        (level - byLevel.length) * failure.cooldownExtraMinutesPerLevel;
  return Math.min(minutes, failure.cooldownMaxMinutes);
}

/** Fim da espera após ficar sem corações, ou nulo se já pode jogar. */
export function activeCooldown(data: Json, topicId: string, now: Date): string | null {
  const until: string | undefined = data.cooldowns[topicId];
  return until && new Date(until) > now ? until : null;
}

/** `first`, `review` ou `replay` (repetição que não paga cristais). */
export type RewardKind = 'first' | 'review' | 'replay';

export function isReviewDue(data: Json, lessonId: string, today: string): boolean {
  if (!(data.history as Json[]).some((item) => item.topicId === lessonId)) return false;
  const review = data.reviews[lessonId];
  return !review || review.dueDay <= today;
}

/** Agenda a próxima revisão depois de uma conclusão paga. */
export function scheduleReview(
  config: Json,
  data: Json,
  lessonId: string,
  today: string,
  kind: RewardKind,
): void {
  if (kind === 'replay') return;
  const intervals: number[] = config.lesson.reviewIntervalsDays;
  const previous = data.reviews[lessonId];
  const stage =
    kind === 'first' || !previous
      ? 0
      : Math.min(Math.max(previous.stage + 1, 0), intervals.length - 1);
  data.reviews[lessonId] = { stage, dueDay: addDays(today, intervals[stage]) };
}

export function lessonReward(
  config: Json,
  o: {
    stars: number;
    fullXp: number;
    kind: RewardKind;
    firstLessonOfDay: boolean;
    firstPerfect: boolean;
  },
): { xp: number; crystals: Json } {
  const lesson = config.lesson;
  const paid = o.kind !== 'replay';
  return {
    xp: paid ? o.fullXp : lesson.replayXp,
    crystals: {
      yellow:
        (paid ? (lesson.yellowByStars[`${o.stars}`] ?? 0) : 0) +
        (o.firstLessonOfDay ? lesson.dailyBonusYellow : 0),
      blue:
        (o.kind === 'first' ? lesson.firstCompletionBlue : 0) +
        (o.firstPerfect ? lesson.firstPerfectBlue : 0),
      golden: 0,
    },
  };
}

/** O máximo que a primeira conclusão de uma lição rende, com 5 estrelas. */
export const firstCompletionReward = (config: Json): Json =>
  lessonReward(config, {
    stars: 5, fullXp: 0, kind: 'first', firstLessonOfDay: false, firstPerfect: true,
  }).crystals;

/** O máximo que uma revisão vencida rende, com 5 estrelas. */
export const reviewReward = (config: Json): Json =>
  lessonReward(config, {
    stars: 5, fullXp: 0, kind: 'review', firstLessonOfDay: false, firstPerfect: false,
  }).crystals;

/** Sorteia um prêmio de baú; [roll] vai de 0 (inclusive) a 1 (exclusive). */
export function pickLoot(loot: Json[], roll: number): Json {
  const total = loot.reduce((sum, entry) => sum + entry.weight, 0);
  let cursor = roll * total;
  for (const entry of loot) {
    cursor -= entry.weight;
    if (cursor < 0) return entry.prize;
  }
  return loot[loot.length - 1].prize;
}

// ------------------------------------------------------------------ textos

/** Minúsculas e sem acento. */
export const plainLower = (text: string) =>
  text.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');

/** "Verbos e concordância" → "verbos-e-concordancia". */
export const slug = (text: string) => plainLower(text).replace(/[^a-z0-9]+/g, '-');

const leet: Record<string, string> = {
  '0': 'o', '1': 'i', '!': 'i', '3': 'e', '4': 'a', '@': 'a', '5': 's', $: 's', '7': 't',
};

const plain = (text: string) =>
  plainLower(text).replace(/[013457!@$]/g, (char) => leet[char]);

function tokens(name: string): string[] {
  const words = plain(name).split(/[^a-z]+/).filter((word) => word.length > 0);
  const merged: string[] = [];
  let short = false;
  for (const word of words) {
    if (short && word.length <= 2) merged[merged.length - 1] += word;
    else merged.push(word);
    short = word.length <= 2;
  }
  return [...new Set([...words, ...merged])];
}

const squeeze = (text: string) => text.replace(/(.)\1+/g, '$1');
const soften = (text: string) => text.replace(/(.)\1{2,}/g, '$1$1');
const hasDouble = (text: string) => /(.)\1/.test(text);

/** Diz se o nome contém alguma palavra da lista, mesmo disfarçada. */
export function isOffensiveName(name: string, blocked: Json): boolean {
  const words: string[] = blocked.words;
  const fragments: string[] = blocked.fragments;
  return tokens(name).some((token) => {
    const form = (entry: string) => (hasDouble(entry) ? soften(token) : squeeze(token));
    return (
      words.some((word) => form(word) === word) ||
      fragments.some((fragment) => form(fragment).includes(fragment))
    );
  });
}
