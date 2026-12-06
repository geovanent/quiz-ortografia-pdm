import { Module } from '@nestjs/common';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { AuthGuard } from '../../shared/auth/auth.guard';
import { GameService } from '../../shared/game/game.service';
import { LoadContentService } from '../../shared/load-content.service';
import { HealthController } from '../../shared/health.controller';
import { SharedModule } from '../../shared/shared.module';

@Module({
  imports: [SharedModule],
  controllers: [AuthController, HealthController],
  providers: [AuthService, AuthGuard, GameService, LoadContentService],
})
export class AuthModule {}
