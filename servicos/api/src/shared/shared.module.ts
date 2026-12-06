import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ContentModule } from './content/content.module';
import { DatabaseModule } from './db/database.module';

/** O que todo serviço usa: banco, conteúdo do jogo e validação do token. */
@Module({
  imports: [
    DatabaseModule,
    ContentModule,
    JwtModule.register({
      global: true,
      secret: process.env.JWT_SECRET ?? 'segredo-de-desenvolvimento',
      signOptions: { expiresIn: '30d' },
    }),
  ],
})
export class SharedModule {}
