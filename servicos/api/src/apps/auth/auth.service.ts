import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { ContentService } from '../../shared/content/content.service';
import { DatabaseService } from '../../shared/db/database.service';
import { toUserJson } from '../../shared/game/engine';
import { Json, badRequest, conflict, unauthorized } from '../../shared/game/rules';
import { readCredentials, readName, readStarterAvatar } from '../../shared/game/validators';

@Injectable()
export class AuthService {
  constructor(
    private readonly db: DatabaseService,
    private readonly content: ContentService,
    private readonly jwt: JwtService,
  ) {}

  async register(body: unknown): Promise<Json> {
    const { email, password } = readCredentials(body);
    const name = readName(this.content, body);
    if ((body as Json).acceptedPrivacy !== true) {
      throw badRequest('Para criar a conta, é preciso aceitar a Política de Privacidade.');
    }
    if (await this.findActive(email)) throw conflict('Já existe uma conta com este e-mail.');
    const avatar = readStarterAvatar(this.content, body);

    const hash = await bcrypt.hash(password, 10);
    const [row] = await this.db.query(
      `INSERT INTO users (email, name, password_hash, avatar, privacy_version, privacy_accepted_at)
       VALUES ($1, $2, $3, $4, $5, now()) RETURNING *`,
      [email, name, hash, avatar, String(this.content.privacy.version)],
    );
    return this.session(row);
  }

  async login(body: unknown): Promise<Json> {
    const { email, password } = readCredentials(body);
    const row = await this.findActive(email);
    if (!row || !(await bcrypt.compare(password, row.password_hash))) {
      throw unauthorized('E-mail ou senha incorretos.');
    }
    return this.session(row);
  }

  /** A conta, a menos que o prazo de exclusão dela já tenha vencido. */
  private async findActive(email: string): Promise<Json | null> {
    const [row] = await this.db.query('SELECT * FROM users WHERE email = $1', [email]);
    if (row?.delete_at && new Date(row.delete_at) <= new Date()) {
      await this.db.query('DELETE FROM users WHERE id = $1', [row.id]);
      return null;
    }
    return row ?? null;
  }

  private async session(row: Json): Promise<Json> {
    const user = toUserJson(this.content, {
      id: row.id,
      name: row.name,
      email: row.email,
      avatar: row.avatar,
      privacyVersion: row.privacy_version,
      deleteAt: row.delete_at ? new Date(row.delete_at).toISOString() : null,
    });
    return { token: await this.jwt.signAsync({ sub: row.id }), user };
  }
}
