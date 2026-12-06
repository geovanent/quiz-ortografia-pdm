import { DatabaseService } from '../db/database.service';
import { Json } from './rules';

const iso = (value: Date | string | null): string | null =>
  value == null ? null : new Date(value).toISOString();

/** Dados de jogo de um jogador recém-criado. */
export function ensureData(data: Json): Json {
  data.favorites ??= [];
  data.history ??= [];
  data.wallet ??= { yellow: 0, blue: 0, golden: 0 };
  data.unlockedTopics ??= [];
  data.ownedItems ??= [];
  data.shields ??= [];
  data.protectedDays ??= [];
  data.attempts ??= {};
  data.cooldowns ??= {};
  data.failures ??= {};
  data.reviews ??= {};
  data.chests ??= { common: 0, rare: 0 };
  data.dailyChestDay ??= null;
  data.extraHearts ??= 0;
  data.xpBoostUntil ??= null;
  data.equipped ??= {};
  data.rewardedAchievements ??= [];
  return data;
}

const toUser = (row: Json): Json => ({
  id: row.id,
  email: row.email,
  name: row.name,
  passwordHash: row.password_hash,
  avatar: row.avatar,
  classCode: row.class_code,
  createdAt: iso(row.created_at),
  privacyVersion: row.privacy_version,
  privacyAcceptedAt: iso(row.privacy_accepted_at),
  deleteAt: iso(row.delete_at),
});

const toResult = (row: Json): Json => ({
  id: row.id,
  topicId: row.topic_id,
  topicTitle: row.topic_title,
  score: row.score,
  total: row.total,
  answeredAt: iso(row.answered_at),
  xp: row.xp,
  ...(row.crystals ? { crystals: row.crystals } : {}),
});

/**
 * Os dados que uma requisição usa, carregados do PostgreSQL para a memória.
 * As regras do jogo trabalham sobre este objeto de forma síncrona; no fim da
 * requisição, [flush] grava numa única transação o que mudou.
 *
 * Contas ficam na tabela `users`, o histórico em `quiz_results` e o resto do
 * estado do jogador (carteira, escudos, tentativas...) em `user_state`.
 */
export class Store {
  private readonly users = new Map<string, Json>();
  private readonly data = new Map<string, Json>();
  private readonly persisted = new Map<string, Set<string>>();
  private readonly dirtyUsers = new Set<string>();
  private readonly dirtyData = new Set<string>();
  private readonly removedUsers = new Set<string>();
  private readonly resetUsers = new Set<string>();

  private constructor(private readonly db: DatabaseService) {}

  /** Carrega os jogadores [ids] ou, com `'all'`, todos (para o ranking). */
  static async load(db: DatabaseService, ids: string[] | 'all'): Promise<Store> {
    const store = new Store(db);
    const filter = ids === 'all' ? '' : 'WHERE id = ANY($1::uuid[])';
    const userFilter = ids === 'all' ? '' : 'WHERE user_id = ANY($1::uuid[])';
    const params = ids === 'all' ? [] : [ids];

    for (const row of await db.query(`SELECT * FROM users ${filter}`, params)) {
      store.users.set(row.id, toUser(row));
    }
    for (const row of await db.query(`SELECT user_id, state FROM user_state ${userFilter}`, params)) {
      store.data.set(row.user_id, row.state);
    }
    const history = new Map<string, Json[]>();
    for (const row of await db.query(
      `SELECT * FROM quiz_results ${userFilter} ORDER BY answered_at, id`,
      params,
    )) {
      const list = history.get(row.user_id) ?? [];
      list.push(toResult(row));
      history.set(row.user_id, list);
    }
    for (const id of store.users.keys()) {
      const data = ensureData(store.data.get(id) ?? {});
      data.history = history.get(id) ?? [];
      store.data.set(id, data);
      store.persisted.set(id, new Set(data.history.map((item: Json) => item.id)));
    }
    return store;
  }

  // ------------------------------------------------------------ contas

  findUser(id: string): Json | undefined {
    return this.users.get(id);
  }

  allUsers(): Json[] {
    return [...this.users.values()];
  }

  saveUser(user: Json): void {
    this.users.set(user.id, user);
    this.dirtyUsers.add(user.id);
  }

  removeUser(id: string): void {
    this.users.delete(id);
    this.data.delete(id);
    this.removedUsers.add(id);
  }

  // ------------------------------------------------------ dados de jogo

  /** Dados do jogador, só para leitura. */
  get(userId: string): Json {
    let data = this.data.get(userId);
    if (!data) {
      data = ensureData({});
      this.data.set(userId, data);
    }
    return data;
  }

  /** Aplica [change] aos dados do jogador e marca para gravar. */
  update<T>(userId: string, change: (data: Json) => T): T {
    const result = change(this.get(userId));
    this.dirtyData.add(userId);
    return result;
  }

  /** Apaga tudo do jogador: ele recomeça do zero. */
  reset(userId: string): void {
    this.data.set(userId, ensureData({}));
    this.persisted.set(userId, new Set());
    this.resetUsers.add(userId);
    this.dirtyData.add(userId);
  }

  // ------------------------------------------------------------ gravação

  /** Grava, numa transação, tudo o que mudou desde o carregamento. */
  async flush(): Promise<void> {
    if (
      !this.dirtyUsers.size && !this.dirtyData.size &&
      !this.removedUsers.size && !this.resetUsers.size
    ) return;

    await this.db.transaction(async (client) => {
      for (const id of this.removedUsers) {
        await client.query('DELETE FROM users WHERE id = $1', [id]);
      }
      for (const id of this.dirtyUsers) {
        const user = this.users.get(id);
        if (!user) continue;
        await client.query(
          `UPDATE users SET name = $2, avatar = $3, class_code = $4,
             privacy_version = $5, privacy_accepted_at = $6, delete_at = $7
           WHERE id = $1`,
          [id, user.name, user.avatar, user.classCode ?? null,
           user.privacyVersion ?? null, user.privacyAcceptedAt ?? null, user.deleteAt ?? null],
        );
      }
      for (const id of this.resetUsers) {
        if (this.removedUsers.has(id)) continue;
        await client.query('DELETE FROM quiz_results WHERE user_id = $1', [id]);
      }
      for (const id of this.dirtyData) {
        const data = this.data.get(id);
        if (!data || this.removedUsers.has(id)) continue;
        const { history, ...state } = data;
        await client.query(
          `INSERT INTO user_state (user_id, state) VALUES ($1, $2)
           ON CONFLICT (user_id) DO UPDATE SET state = $2`,
          [id, JSON.stringify(state)],
        );
        const known = this.persisted.get(id) ?? new Set<string>();
        for (const item of history as Json[]) {
          if (known.has(item.id)) continue;
          await client.query(
            `INSERT INTO quiz_results
               (id, user_id, topic_id, topic_title, score, total, answered_at, xp, crystals)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
            [item.id, id, item.topicId, item.topicTitle, item.score, item.total,
             item.answeredAt, item.xp, item.crystals ? JSON.stringify(item.crystals) : null],
          );
          known.add(item.id);
        }
        this.persisted.set(id, known);
      }
    });
    this.dirtyUsers.clear();
    this.dirtyData.clear();
    this.removedUsers.clear();
    this.resetUsers.clear();
  }
}
