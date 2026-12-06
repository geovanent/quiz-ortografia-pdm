import { Controller, Delete, Get, HttpCode, Param, Put, Query, Res, UseGuards } from '@nestjs/common';
import type { Response } from 'express';
import { AuthGuard, UserId } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';
import { badRequest } from '../../shared/game/rules';

@Controller()
@UseGuards(AuthGuard)
export class ProgressController {
  constructor(private readonly game: GameService) {}
  // ------------------------------------------------------------ progresso

  @Get('progress')
  progress(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.progressOf(userId));
  }

  @Delete('progress')
  resetProgress(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.resetProgress(userId));
  }

  // ------------------------------------------------------ favoritos/histórico

  @Get('favorites')
  favorites(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.favorites(userId));
  }

  @Put('favorites/:topicId')
  @HttpCode(204)
  async addFavorite(@UserId() userId: string, @Param('topicId') topicId: string) {
    await this.game.run(userId, (engine) => engine.addFavorite(userId, topicId));
  }

  @Delete('favorites/:topicId')
  @HttpCode(204)
  async removeFavorite(@UserId() userId: string, @Param('topicId') topicId: string) {
    await this.game.run(userId, (engine) => engine.removeFavorite(userId, topicId));
  }

  /**
   * Histórico do mais recente ao mais antigo. Com `limit` e `offset` devolve
   * uma página (lazy loading); o total vem em `X-Total-Count`.
   */
  @Get('history')
  async history(
    @UserId() userId: string,
    @Query('limit') limit: string | undefined,
    @Query('offset') offset: string | undefined,
    @Res({ passthrough: true }) response: Response,
  ) {
    const parse = (raw: string | undefined, name: string) => {
      if (raw === undefined) return undefined;
      const value = Number(raw);
      if (!Number.isInteger(value) || value < 0) throw badRequest(`"${name}" inválido.`);
      return value;
    };
    const { items, total } = await this.game.run(userId, (engine) =>
      engine.history(userId, parse(limit, 'limit'), parse(offset, 'offset') ?? 0),
    );
    response.setHeader('X-Total-Count', String(total));
    return items;
  }
}
