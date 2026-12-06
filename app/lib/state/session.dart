import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/crystals.dart';
import '../models/progress.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/reminders.dart';

/// Sessão do jogador: usuário logado, favoritos e progresso no jogo.
class Session extends ChangeNotifier {
  Session(this._api, [this._reminders = const NoReminders()]);

  static const _tokenKey = 'session.token';
  static const _userKey = 'session.user';

  final ApiClient _api;
  final Reminders _reminders;

  User? _user;
  Set<String> _favoriteIds = {};
  Progress? _progress;

  /// Conquistas que o jogador já tinha da última vez que vimos o progresso.
  /// Nulo logo após entrar em uma conta existente: nesse momento tudo o que
  /// vier desbloqueado é antigo e não deve ser anunciado.
  Set<String>? _knownAchievements;
  final _unlocked = StreamController<Achievement>.broadcast();

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  Set<String> get favoriteIds => _favoriteIds;

  /// Nulo para visitantes e enquanto o progresso ainda não foi carregado.
  Progress? get progress => _progress;

  /// Emite cada conquista no momento em que é desbloqueada.
  Stream<Achievement> get unlockedAchievements => _unlocked.stream;

  bool isFavorite(String topicId) => _favoriteIds.contains(topicId);

  /// Recupera a sessão salva no aparelho, se houver.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final userJson = prefs.getString(_userKey);
    if (token == null || userJson == null) return;

    _api.token = token;
    _user = User.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
    notifyListeners();
    await _loadPlayerData();
  }

  Future<void> login({required String email, required String password}) async {
    await _start(await _api.login(email: email, password: password));
  }

  /// Cria a conta e já entra com ela.
  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String avatar,
    required bool acceptedPrivacy,
  }) async {
    final result = await _api.register(
      name: name,
      email: email,
      password: password,
      avatar: avatar,
      acceptedPrivacy: acceptedPrivacy,
    );
    // Conta nova começa sem nada: o que vier desbloqueado é novidade.
    _knownAchievements = {};
    await _start(result);
  }

  Future<void> _start(({String token, User user}) result) async {
    _api.token = result.token;
    _user = result.user;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, result.token);
    await prefs.setString(_userKey, jsonEncode(result.user.toJson()));

    notifyListeners();
    await _loadPlayerData();
  }

  Future<void> changeAvatar(String avatar) async {
    await _setUser(await _api.changeAvatar(avatar));
    notifyListeners();
  }

  Future<void> rename(String name) async {
    await _setUser(await _api.rename(name));
    notifyListeners();
  }

  Future<void> acceptPrivacy() async {
    await _setUser(await _api.acceptPrivacy());
    notifyListeners();
  }

  /// Agenda a exclusão da conta; [confirmation] é a frase digitada.
  Future<void> requestDeletion(String confirmation) async {
    await _setUser(await _api.requestDeletion(confirmation));
    notifyListeners();
  }

  Future<void> cancelDeletion() async {
    await _setUser(await _api.cancelDeletion());
    notifyListeners();
  }

  /// Jogo novo: apaga histórico, favoritos e conquistas do jogador.
  Future<void> resetProgress() async {
    final progress = await _api.resetProgress();
    _favoriteIds = {};
    // Um personagem comprado na loja se perde no reset.
    await _setUser(await _api.getMe());
    applyProgress(progress);
  }

  Future<void> unlockLesson(String topicId) async =>
      applyProgress(await _api.unlockLesson(topicId));

  Future<void> skipCooldown(String topicId) async =>
      applyProgress(await _api.skipCooldown(topicId));

  /// Abre um baú guardado e devolve o prêmio sorteado.
  Future<Crystals> openChest(ChestKind kind) async {
    final result = await _api.openChest(kind);
    applyProgress(result.progress);
    return result.prize;
  }

  /// Recarrega o progresso (missões, revisões e esperas mudam com o relógio).
  Future<void> refreshProgress() async {
    if (!isLoggedIn) return;
    try {
      applyProgress(await _api.getProgress());
    } on ApiException {
      // Sem rede: fica com o que já tinha.
    }
  }

  Future<void> _setUser(User user) async {
    _user = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  /// Usado após um quiz, cuja resposta já traz o progresso atualizado.
  void applyProgress(Progress progress) {
    _setProgress(progress);
    notifyListeners();
  }

  Future<void> logout() async {
    _api.token = null;
    _user = null;
    _favoriteIds = {};
    _progress = null;
    _knownAchievements = null;
    unawaited(_reminders.cancel());
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  /// Atualiza a tela na hora e desfaz a mudança se a API recusar.
  Future<void> toggleFavorite(String topicId) async {
    final wasFavorite = isFavorite(topicId);
    _setFavorite(topicId, !wasFavorite);
    try {
      if (wasFavorite) {
        await _api.removeFavorite(topicId);
      } else {
        await _api.addFavorite(topicId);
      }
    } on ApiException catch (error) {
      _setFavorite(topicId, wasFavorite);
      if (error.isUnauthorized) await logout();
      rethrow;
    }
  }

  void _setFavorite(String topicId, bool favorite) {
    _favoriteIds = {..._favoriteIds};
    if (favorite) {
      _favoriteIds.add(topicId);
    } else {
      _favoriteIds.remove(topicId);
    }
    notifyListeners();
  }

  Future<void> _loadPlayerData() async {
    try {
      final (favorites, progress) = await (
        _api.getFavorites(),
        _api.getProgress(),
      ).wait;
      _favoriteIds = favorites.map((topic) => topic.id).toSet();
      _setProgress(progress);
      notifyListeners();
      await _refreshUser();
    } on ParallelWaitError catch (error) {
      // Sessão salva que o servidor não aceita mais: volta a ser visitante.
      // Em falha de rede, mantém o login e segue sem esses dados.
      final errors = [error.errors.$1, error.errors.$2];
      if (errors.any((e) => e is ApiException && e.isUnauthorized)) {
        await logout();
      }
    }
  }

  /// Relê a conta: o aceite da política e um pedido de exclusão podem ter
  /// mudado em outro aparelho.
  Future<void> _refreshUser() async {
    try {
      final user = await _api.getMe();
      if (!isLoggedIn) return;
      await _setUser(user);
      notifyListeners();
    } on ApiException {
      // Sem rede: fica com o que já tinha.
    }
  }

  void _setProgress(Progress progress) {
    final unlocked = progress.achievements.where((item) => item.unlocked);
    final known = _knownAchievements;
    if (known != null) {
      unlocked.where((item) => !known.contains(item.id)).forEach(_unlocked.add);
    }
    _knownAchievements = {for (final item in unlocked) item.id};
    _progress = progress;
    // O lembrete do dia acompanha a ofensiva: só insiste em quem não jogou.
    unawaited(
      _reminders.sync(
        playedToday: progress.lessonsToday > 0,
        streakDays: progress.streakDays,
      ),
    );
  }

  @override
  void dispose() {
    _unlocked.close();
    super.dispose();
  }
}
