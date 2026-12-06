import { Injectable } from '@nestjs/common';
import { ContentService } from '../content/content.service';
import { DatabaseService } from '../db/database.service';
import { Engine } from './engine';
import { unauthorized } from './rules';
import { Store } from './store';

/**
 * Executa uma operação do jogo como uma "unidade de trabalho": carrega os
 * dados do PostgreSQL, roda as regras e grava o resultado numa transação.
 * Uma trava no banco enfileira as operações de um mesmo jogador, mesmo quando
 * vêm de serviços (containers) diferentes.
 */
@Injectable()
export class GameService {
  constructor(
    private readonly db: DatabaseService,
    private readonly content: ContentService,
  ) {}

  /**
   * [everyone] carrega todos os jogadores (ranking e perfis públicos); sem
   * ele só o jogador da requisição é lido.
   */
  run<T>(
    userId: string,
    work: (engine: Engine) => T,
    options: { everyone?: boolean } = {},
  ): Promise<T> {
    return this.db.withLock(userId, () => this.execute(userId, work, options));
  }

  private async execute<T>(
    userId: string,
    work: (engine: Engine) => T,
    options: { everyone?: boolean },
  ): Promise<T> {
    const store = await Store.load(this.db, options.everyone ? 'all' : [userId]);
    const user = store.findUser(userId);
    if (!user) throw unauthorized('Sessão inválida. Faça login novamente.');
    if (user.deleteAt && new Date(user.deleteAt) <= new Date()) {
      // O prazo de exclusão da conta venceu: os dados somem de vez.
      store.removeUser(userId);
      await store.flush();
      throw unauthorized('Sessão inválida. Faça login novamente.');
    }
    try {
      return work(new Engine(this.content, store));
    } finally {
      // Grava mesmo quando a regra recusa a requisição: uma tentativa de
      // chefão vencida, por exemplo, já virou derrota antes do erro.
      await store.flush();
    }
  }
}
