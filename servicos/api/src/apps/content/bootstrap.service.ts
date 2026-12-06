import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { randomUUID } from 'crypto';
import * as bcrypt from 'bcryptjs';
import { ContentService, readSeed } from '../../shared/content/content.service';
import { DatabaseService } from '../../shared/db/database.service';
import { addDays, dayKey, Json, startOfDay, xpFor } from '../../shared/game/rules';
import { ensureData } from '../../shared/game/store';

/**
 * Prepara o banco na subida: cria as tabelas, grava o conteúdo do jogo,
 * carrega-o e, se não há nenhum jogador, cria a conta demo e os jogadores
 * fictícios do ranking (a partir de `seed/seed.json`).
 */
@Injectable()
export class BootstrapService implements OnApplicationBootstrap {
  private readonly logger = new Logger(BootstrapService.name);

  constructor(
    private readonly db: DatabaseService,
    private readonly content: ContentService,
  ) {}

  async onApplicationBootstrap(): Promise<void> {
    await this.db.migrate();
    await this.content.seed();
    await this.content.load();
    await this.seedPlayers();
  }

  /**
   * No seed, as datas são relativas (`daysAgo` e `hour`, no fuso do jogo),
   * para a demonstração sempre parecer recente: ofensiva em andamento e
   * ranking da semana com gente pontuando.
   */
  private async seedPlayers(): Promise<void> {
    const [{ count }] = await this.db.query('SELECT count(*)::int AS count FROM users');
    if (count > 0) return;

    const seed = readSeed('seed.json');
    const now = new Date();
    const today = dayKey(now);
    const isoAt = (daysAgo: number, hour: number) => {
      const at = new Date(startOfDay(addDays(today, -daysAgo)).getTime() + Math.round(hour * 60) * 60000);
      return (at > now ? now : at).toISOString();
    };
    const hashes = new Map<string, string>();
    const hash = async (password: string) => {
      if (!hashes.has(password)) hashes.set(password, await bcrypt.hash(password, 10));
      return hashes.get(password)!;
    };

    await this.db.transaction(async (client) => {
      const ids = new Map<string, string>();
      for (const user of seed.users as Json[]) {
        const createdAt = isoAt(user.createdDaysAgo ?? 30, 9);
        const [row] = (
          await client.query(
            `INSERT INTO users (email, name, password_hash, avatar, class_code,
                                created_at, privacy_version, privacy_accepted_at)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id`,
            [
              user.email, user.name, await hash(user.password), user.avatar,
              user.classCode ?? null, createdAt,
              user.privacyAccepted ? String(this.content.privacy.version) : null,
              user.privacyAccepted ? createdAt : null,
            ],
          )
        ).rows;
        ids.set(user.email, row.id);
      }

      for (const [email, raw] of Object.entries(seed.userData as Json)) {
        const userId = ids.get(email);
        if (!userId) continue;
        const { history: seededHistory = [], ...rest } = raw as Json;
        const history = (seededHistory as Json[])
          .map((item) => ({
            id: randomUUID(),
            topicId: item.topicId,
            topicTitle: this.content.getLesson(item.topicId).title,
            score: item.score,
            total: item.total,
            answeredAt: isoAt(item.daysAgo, item.hour),
            xp: xpFor(item.score, item.total),
          }))
          .sort((a, b) => a.answeredAt.localeCompare(b.answeredAt));

        // Cada lição concluída fica com a primeira revisão agendada.
        const reviews: Json = {};
        for (const item of history) {
          if (item.topicId.startsWith('chefao:')) continue;
          reviews[item.topicId] = {
            stage: 0,
            dueDay: addDays(dayKey(new Date(item.answeredAt)), 1),
          };
        }

        const state = ensureData({ ...rest });
        state.reviews = reviews;
        await client.query('INSERT INTO user_state (user_id, state) VALUES ($1, $2)', [
          userId,
          JSON.stringify(state),
        ]);
        for (const item of history) {
          await client.query(
            `INSERT INTO quiz_results
               (id, user_id, topic_id, topic_title, score, total, answered_at, xp)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
            [item.id, userId, item.topicId, item.topicTitle, item.score, item.total,
             item.answeredAt, item.xp],
          );
        }
      }
    });
    this.logger.log(`Jogadores de demonstração criados (${seed.users.length}).`);
  }
}
