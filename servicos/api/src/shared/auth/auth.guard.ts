import { CanActivate, ExecutionContext, Injectable, createParamDecorator } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { unauthorized } from '../game/rules';

/** Exige `Authorization: Bearer <token>` e põe o id do jogador na requisição. */
@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly jwt: JwtService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest();
    const parts = String(request.headers.authorization ?? '').split(' ');
    if (parts.length !== 2 || parts[0] !== 'Bearer' || !parts[1]) {
      throw unauthorized('Faça login para acessar este recurso.');
    }
    try {
      const payload = await this.jwt.verifyAsync<{ sub?: string }>(parts[1]);
      if (!payload.sub) throw new Error('sem sub');
      request.userId = payload.sub;
      return true;
    } catch {
      throw unauthorized('Sessão inválida. Faça login novamente.');
    }
  }
}

/** O id do jogador autenticado (só em rotas com [AuthGuard]). */
export const UserId = createParamDecorator(
  (_data: unknown, context: ExecutionContext): string =>
    context.switchToHttp().getRequest().userId,
);
