import { Controller, Get, Param, Query, Res } from '@nestjs/common';
import type { Response } from 'express';
import { badRequest } from '../../shared/game/rules';
import { ContentService } from '../../shared/content/content.service';

/** Rotas públicas: a trilha de tópicos e a política de privacidade. */
@Controller()
export class ContentController {
  constructor(private readonly content: ContentService) {}

  /**
   * Lista os tópicos. Com `limit` e `offset` devolve só uma página (lazy
   * loading); o total vem no cabeçalho `X-Total-Count`.
   */
  @Get('topics')
  async list(
    @Query('limit') limit: string | undefined,
    @Query('offset') offset: string | undefined,
    @Res({ passthrough: true }) response: Response,
  ) {
    const page = this.page(limit, offset);
    const { items, total } = await this.content.listTopicsPage(page.limit, page.offset);
    response.setHeader('X-Total-Count', String(total));
    return items;
  }

  @Get('topics/:id')
  topic(@Param('id') id: string) {
    return this.content.getTopic(id);
  }

  @Get('privacy')
  privacy() {
    return this.content.privacy;
  }

  private page(limit?: string, offset?: string) {
    const parse = (raw: string | undefined, fallback: number, name: string) => {
      if (raw === undefined) return fallback;
      const value = Number(raw);
      if (!Number.isInteger(value) || value < 0) throw badRequest(`"${name}" inválido.`);
      return value;
    };
    return {
      limit: Math.min(parse(limit, 1000, 'limit'), 1000),
      offset: parse(offset, 0, 'offset'),
    };
  }
}
