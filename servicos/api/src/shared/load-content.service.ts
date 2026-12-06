import { Injectable, OnApplicationBootstrap } from '@nestjs/common';
import { ContentService } from './content/content.service';

/**
 * Carrega o conteúdo do jogo do banco na subida. Quem cria as tabelas e grava
 * o conteúdo é o serviço de conteúdo; os demais só sobem depois dele.
 */
@Injectable()
export class LoadContentService implements OnApplicationBootstrap {
  constructor(private readonly content: ContentService) {}

  onApplicationBootstrap(): Promise<void> {
    return this.content.load();
  }
}
