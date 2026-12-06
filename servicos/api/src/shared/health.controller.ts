import { Controller, Get } from '@nestjs/common';

/** Usado pelo healthcheck do Docker. */
@Controller('health')
export class HealthController {
  @Get()
  health() {
    return { status: 'ok', service: process.env.SERVICE_NAME ?? 'desconhecido' };
  }
}
