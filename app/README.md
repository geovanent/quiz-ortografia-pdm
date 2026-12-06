# QuizOrtografia — app Flutter

Front-end do QuizOrtografia. Todos os dados vêm da API NestJS + PostgreSQL de
`../servicos` (veja o README da pasta acima); o app não guarda conteúdo.

```bash
# 1) suba o back-end:  cd ../servicos && docker compose up --build
flutter pub get
flutter run                                        # Android emulado usa 10.0.2.2:3333
flutter run --dart-define=API_URL=http://IP:3333   # outro endereço
```

Conta de demonstração: **demo@quiz.dev**, senha **demo**.

- `lib/config.dart` — endereço da API.
- `lib/services/api_client.dart` — todas as chamadas HTTP.
- `lib/widgets/lazy_loader.dart` — carregamento sob demanda das listas
  (trilha de tópicos e histórico).
- `test/` — testes de interface com uma API falsa em memória.
