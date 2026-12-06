import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { Pool, PoolClient, QueryResultRow } from 'pg';
import { schema } from './schema';

@Injectable()
export class DatabaseService implements OnModuleDestroy {
  private readonly logger = new Logger(DatabaseService.name);
  private readonly pool = new Pool({
    connectionString:
      process.env.DATABASE_URL ?? 'postgres://quiz:quiz@localhost:5432/quiz',
    max: 10,
  });

  /** Conexões reservadas às travas, para não disputar com as consultas. */
  private readonly lockPool = new Pool({
    connectionString:
      process.env.DATABASE_URL ?? 'postgres://quiz:quiz@localhost:5432/quiz',
    max: 10,
  });

  /**
   * Executa [work] com uma trava exclusiva para [key] no banco. Vale entre
   * containers: dois serviços nunca gravam o mesmo jogador ao mesmo tempo.
   */
  async withLock<T>(key: string, work: () => Promise<T>): Promise<T> {
    const client = await this.lockPool.connect();
    try {
      await client.query('SELECT pg_advisory_lock(hashtext($1))', [key]);
      try {
        return await work();
      } finally {
        await client.query('SELECT pg_advisory_unlock(hashtext($1))', [key]);
      }
    } finally {
      client.release();
    }
  }

  async query<T extends QueryResultRow = any>(text: string, params: any[] = []): Promise<T[]> {
    return (await this.pool.query<T>(text, params)).rows;
  }

  /** Executa [work] numa transação: tudo é gravado ou nada é. */
  async transaction<T>(work: (client: PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await work(client);
      await client.query('COMMIT');
      return result;
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }

  /** Espera o Postgres aceitar conexões e cria as tabelas. */
  async migrate(): Promise<void> {
    for (let attempt = 1; ; attempt++) {
      try {
        await this.pool.query(schema);
        this.logger.log('Banco de dados pronto.');
        return;
      } catch (error) {
        if (attempt >= 30) throw error;
        this.logger.warn(`Aguardando o PostgreSQL (tentativa ${attempt})...`);
        await new Promise((resolve) => setTimeout(resolve, 2000));
      }
    }
  }

  async onModuleDestroy() {
    await this.pool.end();
    await this.lockPool.end();
  }
}
