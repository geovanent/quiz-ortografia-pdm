import { Body, Controller, Delete, Get, Param, Put, Query, UseGuards } from '@nestjs/common';
import { AuthGuard, UserId } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';

@Controller()
@UseGuards(AuthGuard)
export class RankingController {
  constructor(private readonly game: GameService) {}
  // --------------------------------------------------------------- ranking

  @Get('ranking')
  ranking(@UserId() userId: string, @Query('scope') scope?: string) {
    return this.game.run(
      userId,
      (engine) => engine.ranking(userId, engine.parseScope(scope)),
      { everyone: true },
    );
  }

  @Put('ranking/class')
  joinClass(@UserId() userId: string, @Body() body: unknown) {
    return this.game.run(userId, (engine) => engine.joinClass(userId, body), { everyone: true });
  }

  @Delete('ranking/class')
  leaveClass(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.leaveClass(userId), { everyone: true });
  }

  @Get('players/:id')
  player(@UserId() userId: string, @Param('id') id: string) {
    return this.game.run(userId, (engine) => engine.playerProfile(userId, id), { everyone: true });
  }
}
