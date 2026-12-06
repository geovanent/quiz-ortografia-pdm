import { Module } from '@nestjs/common';
import { RankingController } from './ranking.controller';
import { AuthGuard } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';
import { LoadContentService } from '../../shared/load-content.service';
import { HealthController } from '../../shared/health.controller';
import { SharedModule } from '../../shared/shared.module';

@Module({
  imports: [SharedModule],
  controllers: [RankingController, HealthController],
  providers: [AuthGuard, GameService, LoadContentService],
})
export class RankingModule {}
