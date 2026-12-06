import { Controller, Get, HttpCode, Param, Post, UseGuards } from '@nestjs/common';
import { AuthGuard, UserId } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';

@Controller()
@UseGuards(AuthGuard)
export class ShopController {
  constructor(private readonly game: GameService) {}
  // -------------------------------------------------------------- economia

  @Get('shop')
  shop(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.shopResponse(userId));
  }

  @Post('shop/:itemId/purchases')
  @HttpCode(200)
  buy(@UserId() userId: string, @Param('itemId') itemId: string) {
    return this.game.run(userId, (engine) => engine.buy(userId, itemId));
  }

  @Post('shop/:itemId/equip')
  @HttpCode(200)
  equip(@UserId() userId: string, @Param('itemId') itemId: string) {
    return this.game.run(userId, (engine) => engine.toggleEquip(userId, itemId));
  }

  @Post('topics/:topicId/unlock')
  @HttpCode(200)
  unlock(@UserId() userId: string, @Param('topicId') topicId: string) {
    return this.game.run(userId, (engine) => engine.unlockLesson(userId, topicId));
  }

  @Post('topics/:topicId/skip-cooldown')
  @HttpCode(200)
  skipCooldown(@UserId() userId: string, @Param('topicId') topicId: string) {
    return this.game.run(userId, (engine) => engine.skipCooldown(userId, topicId));
  }

  @Post('chests/:kind/open')
  @HttpCode(200)
  openChest(@UserId() userId: string, @Param('kind') kind: string) {
    return this.game.run(userId, (engine) => engine.openChest(userId, kind));
  }
}
