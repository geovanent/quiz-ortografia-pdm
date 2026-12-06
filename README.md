# QuizOrtografia — Avaliação II (Programação Móvel)

App Flutter de quiz de ortografia (tema da Avaliação I) agora com **back-end**:
os arquivos JSON locais foram trocados por serviços **NestJS** divididos por
responsabilidade, com banco **PostgreSQL**, cada um em seu container Docker.

```
app/        front-end Flutter (o da Avaliação I, ligado à API)
servicos/   back-end
  api/               NestJS (TypeScript), um serviço por responsabilidade
  gateway/           nginx
  docker-compose.yml 8 containers: gateway, 6 serviços e postgres
```

## Como rodar

1. Back-end (precisa de Docker):

   ```bash
   cd servicos
   docker compose up --build        # tudo em http://localhost:3333
   ```

   Na primeira subida a API cria as tabelas, grava o conteúdo do jogo (48
   tópicos, 576 perguntas) e cria a conta demo e 7 jogadores do ranking.
   Para trocar portas e senhas, copie `.env.example` para `.env`.

2. App:

   ```bash
   cd app
   flutter pub get
   flutter run                       # emulador Android usa 10.0.2.2:3333 sozinho
   ```

   Celular de verdade ou outro endereço:
   `flutter run --dart-define=API_URL=http://IP-DO-COMPUTADOR:3333`

Conta de demonstração: **demo@quiz.dev** / **demo** (turma `TURMA1`).

Requisitos: Docker, Flutter 3.50.1 (Dart 3.14) e, para Android, SDK 36 com
Build-Tools 28.0.3. O projeto Android usa Android Gradle Plugin 9.1.1 e
Gradle 9.5.0 (exigência do Flutter 3.50). Testado no emulador Pixel 8 / Android 15.

Ver a paginação em ação: `docker compose logs -f content progress` mostra uma linha por
requisição, por exemplo `GET /topics?limit=12&offset=12 200`.

## O que mudou em relação à Avaliação I

| Antes (estático) | Agora |
| --- | --- |
| `assets/data/*.json` com tópicos, quizzes e economia | Tabelas `topics`, `questions`, `app_config` no PostgreSQL |
| `LocalBackend` em Dart dentro do app | 6 serviços NestJS (`servicos/api`) atrás de um gateway |
| Contas e progresso em `shared_preferences` | Tabelas `users`, `user_state`, `quiz_results` |
| Senha em texto no aparelho | Senha com hash (bcrypt) e token JWT |
| Listas carregadas inteiras | **Lazy loading** da trilha e do histórico |

O app continua chamando as mesmas rotas pelo `ApiClient`; as regras do jogo
(XP, ofensiva, corações, dicas, chefões com tempo, loja, baús, ranking e LGPD)
foram portadas do `LocalBackend` para `servicos/api/src/game/`.

## Lazy loading

- `GET /topics?limit=12&offset=0` e `GET /history?limit=12&offset=0` devolvem
  uma página; o total vem no cabeçalho `X-Total-Count`.
- No app, `lib/widgets/lazy_loader.dart` busca a primeira página ao abrir a tela
  e a próxima quando a rolagem chega perto do fim (trilha em
  `screens/topics_screen.dart`, histórico em `screens/history_screen.dart`).
  Puxar para atualizar recomeça da primeira página.

## Serviços (um por container)

| Container | Responsabilidade | Rotas |
| --- | --- | --- |
| `gateway` | nginx, único endereço do app (porta 3333) | encaminha as rotas abaixo |
| `content` | tópicos e privacidade; cria e popula o banco | `/topics`, `/topics/:id`, `/privacy` |
| `auth` | cadastro, login e conta | `/auth/...` |
| `quiz` | perguntas, respostas, dicas, chefões | `/topics/:id/quiz...` |
| `progress` | progresso, favoritos, histórico | `/progress`, `/favorites`, `/history` |
| `shop` | loja, baús, desbloqueios | `/shop`, `/chests`, `/topics/:id/unlock`, `/topics/:id/skip-cooldown` |
| `ranking` | ranking, turmas, perfis | `/ranking`, `/players` |
| `postgres` | banco de dados | - |

Código: `servicos/api/src/apps/<serviço>/` (um `main.ts` por serviço) e
`servicos/api/src/shared/` (banco, regras do jogo, token). Os serviços dividem
o mesmo PostgreSQL; uma trava no banco (`pg_advisory_lock`) impede que dois
deles gravem o mesmo jogador ao mesmo tempo. O gateway está em
`servicos/gateway/nginx.conf`.

### Testar a API

Com os containers no ar: `node servicos/api/test/smoke.mjs http://localhost:3333`
(joga uma lição inteira, compra, ranking, lazy loading, LGPD...).
`node servicos/api/test/concorrencia.mjs` grava o mesmo jogador por vários
serviços ao mesmo tempo.
