import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';

export async function startService(module: any, name: string) {
  const app = await NestFactory.create(module);
  // O app Flutter na web roda em outra origem; o cabeçalho de total precisa ser legível.
  app.enableCors({ origin: true, exposedHeaders: ['X-Total-Count'] });
  // Uma linha por requisição (método, rota com limit/offset, status): é o que
  // se vê em `docker compose logs -f api` ao rolar as listas do app.
  const requests = new Logger('HTTP');
  app.use((req: any, res: any, next: () => void) => {
    const start = Date.now();
    res.on('finish', () =>
      requests.log(`${req.method} ${req.originalUrl} ${res.statusCode} ${Date.now() - start}ms`),
    );
    next();
  });
  const port = Number(process.env.PORT ?? 3000);
  await app.listen(port, '0.0.0.0');
  new Logger('Main').log(`Serviço ${name} na porta ${port}`);
}
