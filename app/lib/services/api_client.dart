import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/crystals.dart';
import '../models/privacy.dart';
import '../models/progress.dart';
import '../models/quiz.dart';
import '../models/ranking.dart';
import '../models/shop.dart';
import '../models/topic.dart';
import '../models/user.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// Nulo quando a requisição nem chegou ao servidor (sem rede, timeout).
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  /// A API recusou por falta de cristais.
  bool get isInsufficientCrystals => statusCode == 402;

  @override
  String toString() => message;
}

/// Acesso à API do QuizOrtografia (back-end NestJS + PostgreSQL em
/// `servicos/`). Todos os dados do jogo vêm dela; o app não guarda conteúdo.
/// Os testes passam um [httpClient] falso.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? http.Client(),
      _baseUrl = baseUrl ?? apiBaseUrl;

  static const _timeout = Duration(seconds: 10);

  final http.Client _http;
  final String _baseUrl;

  /// Token da sessão atual; enviado nas rotas que exigem login.
  String? token;

  Future<List<TopicSummary>> getTopics() async {
    final json = await _send('GET', '/topics') as List;
    return _mapList(json, TopicSummary.fromJson);
  }

  /// Uma página da trilha (lazy loading): [limit] tópicos a partir de [offset].
  Future<List<TopicSummary>> getTopicsPage({
    required int offset,
    required int limit,
  }) async {
    final json = await _send('GET', '/topics?limit=$limit&offset=$offset');
    return _mapList(json as List, TopicSummary.fromJson);
  }

  Future<Topic> getTopic(String id) async =>
      Topic.fromJson(await _send('GET', '/topics/$id') as Map<String, dynamic>);

  Future<({String token, User user})> login({
    required String email,
    required String password,
  }) => _authenticate('/auth/login', {'email': email, 'password': password});

  Future<({String token, User user})> register({
    required String name,
    required String email,
    required String password,
    required String avatar,
    required bool acceptedPrivacy,
  }) => _authenticate('/auth/register', {
    'name': name,
    'email': email,
    'password': password,
    'avatar': avatar,
    'acceptedPrivacy': acceptedPrivacy,
  });

  Future<User> getMe() async =>
      User.fromJson(await _send('GET', '/auth/me') as Map<String, dynamic>);

  /// Troca o personagem e devolve o usuário atualizado.
  Future<User> changeAvatar(String avatar) async => User.fromJson(
    await _send('PATCH', '/auth/me', body: {'avatar': avatar})
        as Map<String, dynamic>,
  );

  /// Corrige o nome e devolve o usuário atualizado.
  Future<User> rename(String name) async => User.fromJson(
    await _send('PATCH', '/auth/me', body: {'name': name})
        as Map<String, dynamic>,
  );

  Future<PrivacyPolicy> getPrivacy() async => PrivacyPolicy.fromJson(
    await _send('GET', '/privacy') as Map<String, dynamic>,
  );

  Future<User> acceptPrivacy() async => User.fromJson(
    await _send('POST', '/auth/me/privacy') as Map<String, dynamic>,
  );

  /// Cópia de tudo o que o jogo guarda sobre o jogador, como texto JSON.
  Future<String> exportData() async =>
      const JsonEncoder.withIndent('  ')
          .convert(await _send('GET', '/auth/me/export'));

  /// Agenda a exclusão da conta; [confirmation] é a frase digitada.
  Future<User> requestDeletion(String confirmation) async => User.fromJson(
    await _send(
      'POST',
      '/auth/me/deletion',
      body: {'confirmation': confirmation},
    ) as Map<String, dynamic>,
  );

  Future<User> cancelDeletion() async => User.fromJson(
    await _send('DELETE', '/auth/me/deletion') as Map<String, dynamic>,
  );

  Future<Progress> getProgress() async => Progress.fromJson(
    await _send('GET', '/progress') as Map<String, dynamic>,
  );

  /// Apaga histórico, favoritos e conquistas; devolve o progresso zerado.
  Future<Progress> resetProgress() async => Progress.fromJson(
    await _send('DELETE', '/progress') as Map<String, dynamic>,
  );

  Future<({String token, User user})> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    final json = await _send('POST', path, body: body) as Map<String, dynamic>;
    return (
      token: json['token'] as String,
      user: User.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<List<TopicSummary>> getFavorites() async {
    final json = await _send('GET', '/favorites') as List;
    return _mapList(json, TopicSummary.fromJson);
  }

  Future<void> addFavorite(String topicId) =>
      _send('PUT', '/favorites/$topicId');

  Future<void> removeFavorite(String topicId) =>
      _send('DELETE', '/favorites/$topicId');

  Future<Quiz> getQuiz(String topicId) async => Quiz.fromJson(
    await _send('GET', '/topics/$topicId/quiz') as Map<String, dynamic>,
  );

  /// Responde a próxima pergunta da tentativa em andamento.
  Future<AnswerOutcome> answerQuestion(
    String topicId,
    String questionId,
    int optionIndex,
  ) async => AnswerOutcome.fromJson(
    await _send(
      'POST',
      '/topics/$topicId/quiz/answers',
      body: {'questionId': questionId, 'optionIndex': optionIndex},
    ) as Map<String, dynamic>,
  );

  /// Avisa que o relógio do chefão zerou; a API confirma a derrota ou
  /// devolve o tempo que ainda resta.
  Future<TimeoutOutcome> reportTimeout(String topicId) async =>
      TimeoutOutcome.fromJson(
        await _send('POST', '/topics/$topicId/quiz/timeout')
            as Map<String, dynamic>,
      );

  /// Compra uma dica para a pergunta atual da tentativa.
  Future<HintPurchase> buyHint(String topicId) async => HintPurchase.fromJson(
    await _send('POST', '/topics/$topicId/quiz/hints') as Map<String, dynamic>,
  );

  /// Abre um baú guardado e devolve o prêmio sorteado.
  Future<({Crystals prize, Progress progress})> openChest(
    ChestKind kind,
  ) async {
    final json = await _send(
      'POST',
      '/chests/${kind.name}/open',
    ) as Map<String, dynamic>;
    return (
      prize: Crystals.fromJson(json['prize'] as Map<String, dynamic>),
      progress: Progress.fromJson(json['progress'] as Map<String, dynamic>),
    );
  }

  /// Sem [scope], a API mostra a turma de quem tem uma e o global dos demais.
  Future<Ranking> getRanking([RankingScope? scope]) async => Ranking.fromJson(
    await _send('GET', '/ranking${scope == null ? '' : '?scope=${scope.key}'}')
        as Map<String, dynamic>,
  );

  /// O perfil público de um jogador, pelo id que vem no ranking.
  Future<PlayerProfile> getPlayer(String id) async => PlayerProfile.fromJson(
    await _send('GET', '/players/$id') as Map<String, dynamic>,
  );

  /// Entra na turma [code] do ranking semanal.
  Future<Ranking> joinClass(String code) async => Ranking.fromJson(
    await _send('PUT', '/ranking/class', body: {'code': code})
        as Map<String, dynamic>,
  );

  Future<Ranking> leaveClass() async => Ranking.fromJson(
    await _send('DELETE', '/ranking/class') as Map<String, dynamic>,
  );

  /// Compra a lição com cristais.
  Future<Progress> unlockLesson(String topicId) async => Progress.fromJson(
    await _send('POST', '/topics/$topicId/unlock') as Map<String, dynamic>,
  );

  /// Paga para jogar de novo sem esperar depois de uma derrota.
  Future<Progress> skipCooldown(String topicId) async => Progress.fromJson(
    await _send('POST', '/topics/$topicId/skip-cooldown')
        as Map<String, dynamic>,
  );

  Future<({List<ShopItem> items, Progress progress})> getShop() async =>
      _shop(await _send('GET', '/shop'));

  Future<({List<ShopItem> items, Progress progress})> buyItem(
    String itemId,
  ) async => _shop(
    await _send('POST', '/shop/${Uri.encodeComponent(itemId)}/purchases'),
  );

  /// Põe em uso (ou tira) um cosmético comprado.
  Future<({List<ShopItem> items, Progress progress})> toggleEquip(
    String itemId,
  ) async =>
      _shop(await _send('POST', '/shop/${Uri.encodeComponent(itemId)}/equip'));

  ({List<ShopItem> items, Progress progress}) _shop(dynamic json) => (
    items: _mapList(
      (json as Map<String, dynamic>)['items'] as List,
      ShopItem.fromJson,
    ),
    progress: Progress.fromJson(json['progress'] as Map<String, dynamic>),
  );

  /// Uma página do histórico (lazy loading), do mais recente ao mais antigo.
  Future<List<QuizResult>> getHistoryPage({
    required int offset,
    required int limit,
  }) async {
    final json = await _send('GET', '/history?limit=$limit&offset=$offset');
    return _mapList(json as List, QuizResult.fromJson);
  }

  Future<List<QuizResult>> getHistory() async {
    final json = await _send('GET', '/history') as List;
    return _mapList(json, QuizResult.fromJson);
  }

  List<T> _mapList<T>(List json, T Function(Map<String, dynamic>) fromJson) =>
      json.map((item) => fromJson(item as Map<String, dynamic>)).toList();

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$_baseUrl$path'));
    final token = this.token;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request))
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Os dados demoraram demais para carregar.');
    } on http.ClientException {
      throw const ApiException('Não foi possível carregar os dados do jogo.');
    }

    final text = utf8.decode(response.bodyBytes);
    final json = text.isEmpty ? null : jsonDecode(text);
    if (response.statusCode >= 400) {
      throw ApiException(
        _errorMessage(json) ?? 'Erro inesperado (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    return json;
  }

  /// O NestJS devolve `message` como texto ou como lista de textos.
  String? _errorMessage(dynamic json) {
    if (json is! Map) return null;
    final message = json['message'];
    if (message is String) return message;
    if (message is List) return message.join('\n');
    return null;
  }
}
