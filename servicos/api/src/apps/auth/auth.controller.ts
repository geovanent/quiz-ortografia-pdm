import {
  Body, Controller, Delete, Get, HttpCode, Patch, Post, UseGuards,
} from '@nestjs/common';
import { GameService } from '../../shared/game/game.service';
import { AuthGuard, UserId } from '../../shared/auth/auth.guard';
import { AuthService } from './auth.service';

@Controller('auth')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly game: GameService,
  ) {}

  @Post('register')
  register(@Body() body: unknown) {
    return this.auth.register(body);
  }

  @Post('login')
  @HttpCode(200)
  login(@Body() body: unknown) {
    return this.auth.login(body);
  }

  @Get('me')
  @UseGuards(AuthGuard)
  me(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.me(userId));
  }

  @Patch('me')
  @UseGuards(AuthGuard)
  update(@UserId() userId: string, @Body() body: unknown) {
    return this.game.run(userId, (engine) => engine.updateUser(userId, body));
  }

  @Post('me/privacy')
  @HttpCode(200)
  @UseGuards(AuthGuard)
  acceptPrivacy(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.acceptPrivacy(userId));
  }

  @Get('me/export')
  @UseGuards(AuthGuard)
  export(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.exportData(userId));
  }

  @Post('me/deletion')
  @HttpCode(200)
  @UseGuards(AuthGuard)
  requestDeletion(@UserId() userId: string, @Body() body: unknown) {
    return this.game.run(userId, (engine) => engine.requestDeletion(userId, body));
  }

  @Delete('me/deletion')
  @UseGuards(AuthGuard)
  cancelDeletion(@UserId() userId: string) {
    return this.game.run(userId, (engine) => engine.cancelDeletion(userId));
  }
}
