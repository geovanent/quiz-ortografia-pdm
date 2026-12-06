import { Module } from '@nestjs/common';
import { BootstrapService } from './bootstrap.service';
import { ContentController } from './content.controller';
import { HealthController } from '../../shared/health.controller';
import { SharedModule } from '../../shared/shared.module';

@Module({
  imports: [SharedModule],
  controllers: [ContentController, HealthController],
  providers: [BootstrapService],
})
export class ContentModule {}
