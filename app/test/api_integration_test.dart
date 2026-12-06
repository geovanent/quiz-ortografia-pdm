// Teste de integração: o ApiClient e os modelos do app contra a API de verdade.
//
//   (na pasta servicos)  docker compose up --build
//   flutter test test/api_integration_test.dart --dart-define=API_URL=http://localhost:3333
//
// Sem API_URL o teste é ignorado, para não quebrar `flutter test` sem servidor.
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_ortografia/services/api_client.dart';

const _url = String.fromEnvironment('API_URL');

void main() {
  test(
    'o app entende as respostas reais da API',
    skip: _url.isEmpty ? 'Defina --dart-define=API_URL com a API no ar.' : null,
    () async {
      final api = ApiClient(baseUrl: _url);

      // Trilha, em páginas (lazy loading) e inteira.
      final page = await api.getTopicsPage(offset: 0, limit: 12);
      expect(page, hasLength(12));
      final next = await api.getTopicsPage(offset: 12, limit: 12);
      expect(next.first.id, isNot(page.first.id));
      final all = await api.getTopics();
      expect(all, hasLength(48));
      final topic = await api.getTopic(all.first.id);
      expect(topic.rules, isNotEmpty);
      expect((await api.getPrivacy()).sections, isNotEmpty);

      // Login do jogador demo.
      final session = await api.login(email: 'demo@quiz.dev', password: 'demo');
      api.token = session.token;
      expect(session.user.email, 'demo@quiz.dev');
      expect((await api.getMe()).id, session.user.id);

      // Progresso, loja, ranking e histórico paginado.
      final progress = await api.getProgress();
      expect(progress.stages, hasLength(48));
      expect(progress.bosses, isNotEmpty);
      expect(progress.nextLessonId, isNotNull);
      final shop = await api.getShop();
      expect(shop.items, isNotEmpty);
      final ranking = await api.getRanking();
      expect(ranking.entries, isNotEmpty);
      final firstPage = await api.getHistoryPage(offset: 0, limit: 2);
      expect(firstPage, hasLength(2));
      final secondPage = await api.getHistoryPage(offset: 2, limit: 2);
      expect(secondPage.first.id, isNot(firstPage.first.id));
      expect(await api.getFavorites(), isNotEmpty);

      // Começa o quiz da próxima lição.
      final quiz = await api.getQuiz(progress.nextLessonId!);
      expect(quiz.questions, isNotEmpty);
      expect(quiz.questions.first.options, hasLength(greaterThan(1)));

      // Erros da API chegam como ApiException com o status.
      expect(
        () => api.login(email: 'demo@quiz.dev', password: 'errada'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
    },
  );
}
