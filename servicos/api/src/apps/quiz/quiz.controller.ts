import { Body, Controller, Get, HttpCode, Param, Post, UseGuards } from '@nestjs/common';
import { AuthGuard, UserId } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';

@Controller()
@UseGuards(AuthGuard)
export class QuizController {
  constructor(private readonly game: GameService) {}
  // ------------------------------------------------------------------ quiz

  @Get('topics/:topicId/quiz')
  startQuiz(@UserId() userId: string, @Param('topicId') topicId: string) {
    return this.game.run(userId, (engine) => engine.startQuiz(userId, topicId));
  }

  @Post('topics/:topicId/quiz/hints')
  @HttpCode(200)
  buyHint(@UserId() userId: string, @Param('topicId') topicId: string) {
    return this.game.run(userId, (engine) => engine.buyHint(userId, topicId));
  }

  @Post('topics/:topicId/quiz/answers')
  @HttpCode(200)
  answer(
    @UserId() userId: string,
    @Param('topicId') topicId: string,
    @Body() body: unknown,
  ) {
    return this.game.run(userId, (engine) => engine.answer(userId, topicId, body));
  }

  @Post('topics/:topicId/quiz/timeout')
  @HttpCode(200)
  timeout(@UserId() userId: string, @Param('topicId') topicId: string) {
    return this.game.run(userId, (engine) => engine.timeout(userId, topicId));
  }
}
