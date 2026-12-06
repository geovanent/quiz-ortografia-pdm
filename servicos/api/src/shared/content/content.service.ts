import { Injectable, Logger } from '@nestjs/common';
import { readFileSync } from 'fs';
import { join } from 'path';
import { DatabaseService } from '../db/database.service';
import { Json, notFound, slug } from '../game/rules';

const seedDir = process.env.SEED_DIR ?? join(__dirname, '..', '..', '..', 'seed');
export const readSeed = (name: string): any =>
  JSON.parse(readFileSync(join(seedDir, name), 'utf8').replace(/^﻿/, ''));

/**
 * Conteúdo do jogo (tópicos, perguntas, economia, conquistas, política de
 * privacidade). Vive no PostgreSQL; na subida a API grava nele os arquivos de
 * `seed/` e carrega tudo para a memória, que é só um cache de leitura.
 */
@Injectable()
export class ContentService {
  private readonly logger = new Logger(ContentService.name);

  topics: Json[] = [];
  quizzes = new Map<string, Json[]>();
  achievements: Json[] = [];
  economy: Json = {};
  blockedNames: Json = {};
  privacy: Json = {};
  bosses: Json[] = [];
  badges: Json[] = [];
  private questionTopics = new Map<string, string>();

  constructor(private readonly db: DatabaseService) {}

  /** Grava o conteúdo inicial (idempotente: atualiza o que já existe). */
  async seed(): Promise<void> {
    const topics: Json[] = readSeed('topics.json');
    const quizzes: Json[] = readSeed('quizzes.json');
    await this.db.transaction(async (client) => {
      for (const [index, topic] of topics.entries()) {
        await client.query(
          `INSERT INTO topics (id, position, category, title, summary, body)
           VALUES ($1, $2, $3, $4, $5, $6)
           ON CONFLICT (id) DO UPDATE SET position = $2, category = $3,
             title = $4, summary = $5, body = $6`,
          [topic.id, index, topic.category, topic.title, topic.summary, topic],
        );
      }
      for (const quiz of quizzes) {
        for (const [index, q] of (quiz.questions as Json[]).entries()) {
          await client.query(
            `INSERT INTO questions (id, topic_id, position, statement, options, answer_index, explanation)
             VALUES ($1, $2, $3, $4, $5, $6, $7)
             ON CONFLICT (id) DO UPDATE SET topic_id = $2, position = $3,
               statement = $4, options = $5, answer_index = $6, explanation = $7`,
            [q.id, quiz.topicId, index, q.statement, JSON.stringify(q.options), q.answerIndex, q.explanation],
          );
        }
      }
      const config: [string, any][] = [
        ['achievements', readSeed('achievements.json')],
        ['badges', readSeed('badges.json')],
        ['economy', readSeed('economy.json')],
        ['privacy', readSeed('privacy.json')],
        ['blocked-names', readSeed('blocked-names.json')],
      ];
      for (const [key, value] of config) {
        await client.query(
          `INSERT INTO app_config (key, value) VALUES ($1, $2)
           ON CONFLICT (key) DO UPDATE SET value = $2`,
          [key, JSON.stringify(value)],
        );
      }
    });
    this.logger.log(`Conteúdo gravado: ${topics.length} tópicos.`);
  }

  /** Lê o conteúdo do banco para a memória. */
  async load(): Promise<void> {
    const topicRows = await this.db.query('SELECT body FROM topics ORDER BY position');
    const questionRows = await this.db.query(
      `SELECT id, topic_id, statement, options, answer_index, explanation
         FROM questions ORDER BY topic_id, position`,
    );
    const config = new Map<string, any>(
      (await this.db.query('SELECT key, value FROM app_config')).map((row) => [row.key, row.value]),
    );

    this.topics = topicRows.map((row) => row.body);
    this.quizzes = new Map();
    this.questionTopics = new Map();
    for (const row of questionRows) {
      const list = this.quizzes.get(row.topic_id) ?? [];
      list.push({
        id: row.id,
        statement: row.statement,
        options: row.options,
        answerIndex: row.answer_index,
        explanation: row.explanation,
      });
      this.quizzes.set(row.topic_id, list);
      this.questionTopics.set(row.id, row.topic_id);
    }
    this.achievements = structuredClone(config.get('achievements'));
    this.economy = config.get('economy');
    this.privacy = config.get('privacy');
    this.blockedNames = config.get('blocked-names');
    const styles: Json[] = config.get('badges');

    const categories = [...new Set(this.topics.map((topic) => topic.category as string))];
    this.bosses = categories.map((category) => ({
      id: `chefao:${slug(category)}`,
      title: `Chefão: ${category}`,
      category,
      topicIds: this.topics
        .filter((topic) => topic.category === category && (this.quizzes.get(topic.id)?.length ?? 0) > 0)
        .map((topic) => topic.id),
    }));

    // Cada chefão rende uma insígnia e uma conquista, criadas a partir das
    // categorias: uma categoria nova não precisa de cadastro à parte.
    this.badges = this.bosses.map((boss) => ({
      id: boss.id.replace('chefao:', 'insignia:'),
      bossId: boss.id,
      title: `Insígnia: ${boss.category}`,
      symbol: boss.category[0],
      color: '#7C3AED',
      ...(styles.find((style) => style.category === boss.category) ?? {}),
      category: boss.category,
    }));
    this.achievements.push(
      ...this.badges.map((badge) => ({
        id: badge.bossId.replace('chefao:', 'chefao-'),
        badgeId: badge.id,
        title: `Chefão derrotado: ${badge.category}`,
        description: `Vença o chefão da categoria "${badge.category}" e ganhe a ${badge.title}.`,
        rule: { type: 'bossDefeated', bossId: badge.bossId },
      })),
    );
  }

  // ------------------------------------------------------------ consultas

  private summary(topic: Json): Json {
    const { id, title, category, summary } = topic;
    return { id, title, category, summary };
  }

  listTopics(): Json[] {
    return this.topics.map((topic) => this.summary(topic));
  }

  /** Uma página da trilha, direto do banco (lazy loading do app). */
  async listTopicsPage(limit: number, offset: number): Promise<{ items: Json[]; total: number }> {
    const items = await this.db.query(
      `SELECT id, title, category, summary FROM topics
        ORDER BY position LIMIT $1 OFFSET $2`,
      [limit, offset],
    );
    const [{ total }] = await this.db.query('SELECT count(*)::int AS total FROM topics');
    return { items, total };
  }

  getTopic(id: string): Json {
    const topic = this.topics.find((item) => item.id === id);
    if (!topic) throw notFound(`Tópico "${id}" não encontrado.`);
    return topic;
  }

  getTopicSummary(id: string): Json {
    return this.summary(this.getTopic(id));
  }

  hasTopic(id: string): boolean {
    return this.topics.some((topic) => topic.id === id);
  }

  /** Tópicos que têm quiz, ou seja, as fases do jogo. */
  listStageIds(): string[] {
    return this.topics
      .filter((topic) => (this.quizzes.get(topic.id)?.length ?? 0) > 0)
      .map((topic) => topic.id);
  }

  /** Pistas de um tópico: primeiro o macete, depois cada regra com exemplo. */
  getClues(topicId: string): string[] {
    const topic = this.getTopic(topicId);
    return [
      topic.tip,
      ...(topic.rules as Json[]).map(
        (rule) => `${rule.form}: ${rule.usage} Ex.: ${rule.examples[0]}`,
      ),
    ];
  }

  getQuestions(topicId: string): Json[] {
    this.getTopic(topicId);
    const questions = this.quizzes.get(topicId);
    if (!questions || questions.length === 0) {
      throw notFound(`O tópico "${topicId}" ainda não possui quiz.`);
    }
    return questions;
  }

  /** A lição de um tópico ou, para ids `chefao:...`, a de um chefão. */
  getLesson(id: string): Json {
    const boss = this.bosses.find((item) => item.id === id);
    if (boss) {
      return {
        id,
        title: boss.title,
        pool: (boss.topicIds as string[]).flatMap((topicId) => this.getQuestions(topicId)),
        size: this.economy.boss.questions,
        boss: true,
      };
    }
    const pool = this.getQuestions(id);
    const size: number = this.economy.lesson.questions;
    return {
      id,
      title: this.getTopic(id).title,
      pool,
      size: Math.min(size, pool.length),
      boss: false,
    };
  }

  /** O tópico a que uma pergunta pertence. */
  topicOfQuestion(questionId: string): string {
    return this.questionTopics.get(questionId)!;
  }
}
