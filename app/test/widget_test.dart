import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiz_ortografia/main.dart';
import 'package:quiz_ortografia/services/api_client.dart';
import 'package:quiz_ortografia/widgets/achievement_toaster.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _topic(String id, String title, String category) => {
  'id': id,
  'title': title,
  'category': category,
  'summary': 'Resumo de $title.',
  'explanation': 'Explicação de $title.',
  'rules': [
    {
      'form': 'mas',
      'usage': 'Indica oposição.',
      'examples': ['Estudei, mas não passei.'],
    },
  ],
  'tip': 'Troque por "porém".',
};

/// A trilha, em ordem: a próxima lição ainda não concluída é sempre grátis.
final _topics = {
  'mas-mais': _topic('mas-mais', 'Mas ou mais', 'Palavras parecidas'),
  'mal-mau': _topic('mal-mau', 'Mal ou mau', 'Palavras parecidas'),
  // Lição paga: custa 20 cristais amarelos para quem quer pular até ela.
  'crase': _topic('crase', 'Crase', 'Acentuação'),
};

const _bossId = 'chefao:palavras-parecidas';

const _question = {
  'statement': 'Queria ir, ___ não posso.',
  'options': ['mais', 'mas', 'más'],
};

const _academia = {
  'id': 'academia',
  'image': 1,
  'title': 'Entrou para a Academia',
  'description': 'Crie sua conta.',
};

const _firstQuiz = {
  'id': 'primeira-missao',
  'image': 2,
  'title': 'Primeira missão cumprida',
  'description': 'Conclua sua primeira lição.',
};

/// API falsa em memória, com as mesmas rotas e regras essenciais do backend:
/// é ela quem conta corações, cobra cristais e decide o fim da lição.
class _FakeApi {
  _FakeApi({this.questionCount = 1});

  /// Perguntas de cada lição; todas iguais, com ids q1, q2... A opção certa
  /// é sempre a de índice 1 ("mas"), e a dica elimina a de índice 2 ("más").
  final int questionCount;

  /// Espera depois de uma derrota; 0 imita o nível 1, que não tem espera.
  int waitMinutes = 5;

  final favorites = <String>{};
  final history = <Map<String, dynamic>>[];
  final unlocked = <String>{};
  final owned = <String>{};
  final cooldowns = <String, DateTime>{};
  final failures = <String, int>{};
  final equipped = <String, String>{};
  final chests = {'common': 0, 'rare': 0};
  bool dailyChestEarned = false;
  String? classCode;

  /// Dicas usadas na tentativa em andamento de cada lição.
  final hintsUsed = <String, int>{};

  /// A primeira dica elimina uma opção; as seguintes revelam pistas.
  Map<String, dynamic> _hints(String topicId) {
    final used = hintsUsed[topicId] ?? 0;
    return {
      'used': used,
      'max': 3,
      'price': {'yellow': 3},
      'clues': [for (var i = 1; i < used; i++) 'Pista $i da lição'],
    };
  }

  bool _completed(String topicId) =>
      history.any((item) => item['topicId'] == topicId);

  String? get nextLessonId {
    for (final id in _topics.keys) {
      if (!_completed(id)) return id;
    }
    return null;
  }

  final attempts = <String, ({int answered, int mistakes})>{};
  var wallet = {'yellow': 0, 'blue': 0, 'golden': 1};
  int shields = 0;
  int registrations = 0;
  String avatar = '';
  String name = 'Ana';
  bool privacyAccepted = true;
  String? deletionAt;
  String? typedConfirmation;

  Map<String, dynamic> get user => {
    'id': 'ana@ifba.edu.br',
    'name': name,
    'email': 'ana@ifba.edu.br',
    'avatar': avatar,
    'privacyAccepted': privacyAccepted,
    'deletionAt': deletionAt,
  };

  static const privacy = {
    'version': '1',
    'updatedAt': '2026-10-13',
    'controller': {'name': 'Equipe de teste', 'contact': 'dados@teste.dev'},
    'deletion': {'graceDays': 30, 'confirmation': 'APAGAR MINHA CONTA'},
    'sections': [
      {
        'title': 'Quais dados guardamos',
        'paragraphs': ['Nome, e-mail e progresso no jogo.'],
      },
    ],
  };

  bool _locked(String topicId) => topicId == _bossId
      ? !(_completed('mas-mais') && _completed('mal-mau'))
      : topicId == 'crase' &&
            !unlocked.contains(topicId) &&
            nextLessonId != topicId;

  Map<String, dynamic> _stage(String id) => {
    'topicId': id,
    'stars': _completed(id) ? 5 : 0,
    'bestScore': 0,
    'total': questionCount,
    'attempts': history.where((item) => item['topicId'] == id).length,
    'locked': _locked(id),
    'unlockPrice': _locked(id) && id == 'crase' ? {'yellow': 20} : null,
    'failures': failures[id] ?? 0,
    'reward': _completed(id) ? null : {'yellow': 15, 'blue': 3, 'golden': 0},
    'reviewDue': false,
    'nextReviewDay': null,
    'cooldownUntil': cooldowns[id]?.toUtc().toIso8601String(),
  };

  bool _afford(Map<String, int> price) =>
      price.entries.every((entry) => wallet[entry.key]! >= entry.value);

  void _pay(Map<String, int> price) => wallet = {
    for (final entry in wallet.entries)
      entry.key: entry.value - (price[entry.key] ?? 0),
  };

  Map<String, dynamic> get progress {
    final xp = history.fold<int>(0, (sum, item) => sum + (item['xp'] as int));
    return {
      'xp': xp,
      'level': 1,
      'levelTitle': 'Aprendiz',
      'xpInLevel': xp,
      'xpPerLevel': 100,
      'levelPath': {
        'xpPerCorrect': 10,
        'xpPerfectBonus': 20,
        'levelUpReward': {'blue': 1},
        'steps': [
          for (final (level, title, minutes) in [
            (1, 'Aprendiz', 0),
            (2, 'Aprendiz', 5),
            (3, 'Escriba', 15),
          ])
            {
              'level': level,
              'title': title,
              'xpRequired': (level - 1) * 100,
              'cooldownMinutes': minutes,
            },
        ],
      },
      'quizzes': history.length,
      'perfects': 0,
      'stars': history.isEmpty ? 0 : 5,
      'maxStars': 10,
      'streak': {
        'days': history.isEmpty ? 0 : 1,
        'best': history.isEmpty ? 0 : 1,
        'lessonsToday': history.length,
      },
      'wallet': wallet,
      'shields': shields,
      'maxShields': 2,
      'ownedAvatars': [
        'clarice',
        'graciliano',
        if (owned.contains('avatar:cecilia')) 'cecilia',
      ],
      'skipCooldownPrice': {'yellow': 10},
      'chests': chests,
      'missions': [
        {
          'id': 'licoes',
          'title': 'Conclua 2 lições',
          'progress': history.length < 2 ? history.length : 2,
          'goal': 2,
          'done': history.length >= 2,
        },
      ],
      'dailyChest': 'common',
      'dailyChestEarned': dailyChestEarned,
      'extraHearts': 0,
      'maxExtraHearts': 3,
      'xpBoostUntil': null,
      'equipped': {'frame': equipped['frame'], 'title': equipped['title']},
      'nextLessonId': nextLessonId,
      'stages': [for (final id in _topics.keys) _stage(id)],
      'bosses': [
        {
          ..._stage(_bossId),
          'title': 'Chefão: Palavras parecidas',
          'category': 'Palavras parecidas',
          'chest': _completed(_bossId) ? null : 'rare',
        },
      ],
      'badges': _badges,
      'achievements': [
        {..._academia, 'unlocked': true, 'exclusive': false},
        {..._firstQuiz, 'unlocked': history.isNotEmpty, 'exclusive': false},
      ],
    };
  }

  /// Recorte pedido na última consulta ao ranking; nulo deixa a API escolher.
  String? rankingScope;

  List<Map<String, dynamic>> get _badges => [
    {
      'id': 'insignia:palavras-parecidas',
      'title': 'Insígnia dos Gêmeos',
      'category': 'Palavras parecidas',
      'symbol': '≈',
      'color': '#7C3AED',
      'earned': _completed(_bossId),
    },
  ];

  Map<String, dynamic> get ranking {
    final scope = rankingScope ?? (classCode == null ? 'global' : 'class');
    return {
      'scope': scope,
      'classCode': classCode,
      'daysLeft': 3,
      'entries': [
        if (scope == 'global' || classCode != null) ...[
          {
            'id': 'bia',
            'position': 1,
            'name': 'Bia',
            'avatar': 'clarice',
            'frame': 'ouro',
            'level': 4,
            'badges': 1,
            'xp': 70,
            'me': false,
          },
          {
            'id': 'ana',
            'position': 2,
            'name': 'Ana',
            'avatar': avatar,
            'frame': null,
            'level': 1,
            'badges': 0,
            'xp': 30 * history.length,
            'me': true,
          },
        ],
      ],
    };
  }

  /// O perfil público da Bia, a rival do ranking.
  Map<String, dynamic> get rival => {
    'id': 'bia',
    'name': 'Bia',
    'avatar': 'clarice',
    'equipped': {'frame': 'ouro', 'title': 'Fera da crase'},
    'level': 4,
    'levelTitle': 'Escriba',
    'xp': 340,
    'weekXp': 70,
    'quizzes': 9,
    'perfects': 4,
    'stars': 12,
    'maxStars': 15,
    'streak': {'days': 5, 'best': 8},
    'badges': [
      {..._badges.single, 'earned': true},
    ],
    'achievements': [
      {..._academia, 'unlocked': true, 'exclusive': false},
      {
        'id': 'chefao-palavras-parecidas',
        'image': null,
        'badge': {'symbol': '≈', 'color': '#7C3AED'},
        'title': 'Chefão derrotado: Palavras parecidas',
        'description': 'Vença o chefão da categoria.',
        'unlocked': true,
        'exclusive': false,
      },
    ],
    'achievementsTotal': 3,
    'me': false,
  };

  Map<String, dynamic> get shop => {
    'items': [
      {
        'id': 'escudo',
        'type': 'shield',
        'title': 'Escudo de ofensiva',
        'description': 'Protege sua ofensiva.',
        'price': {'yellow': 50},
        'owned': shields,
        'maxOwned': 2,
        'canBuy': shields < 2 && _afford({'yellow': 50}),
      },
      {
        'id': 'titulo:fera-da-crase',
        'type': 'cosmetic',
        'slot': 'title',
        'value': 'Fera da Crase',
        'title': 'Título: Fera da Crase',
        'description': 'Aparece no lugar do título do seu nível.',
        'price': {'golden': 1},
        'equipped': equipped['title'] == 'Fera da Crase',
        'owned': owned.contains('titulo:fera-da-crase') ? 1 : 0,
        'maxOwned': 1,
        'canBuy':
            !owned.contains('titulo:fera-da-crase') && _afford({'golden': 1}),
      },
      {
        'id': 'avatar:cecilia',
        'type': 'avatar',
        'avatar': 'cecilia',
        'title': 'Personagem: Cecília',
        'description': 'Desbloqueia a Cecília.',
        'price': {'blue': 1},
        'owned': owned.contains('avatar:cecilia') ? 1 : 0,
        'maxOwned': 1,
        'canBuy': !owned.contains('avatar:cecilia') && _afford({'blue': 1}),
      },
    ],
    'progress': progress,
  };

  late final client = MockClient((request) async {
    final path = request.url.path;
    final segments = request.url.pathSegments;
    final method = request.method;
    final authed = request.headers['Authorization'] == 'Bearer token-teste';
    final body = request.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;

    http.Response json(Object? data, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    http.Response error(int status, String message) =>
        json({'message': message}, status);

    if (path == '/topics') {
      return json([
        for (final topic in _topics.values)
          {
            for (final key in ['id', 'title', 'category', 'summary'])
              key: topic[key],
          },
      ]);
    }
    if (segments.length == 2 && segments[0] == 'topics') {
      return json(_topics[segments[1]]);
    }
    if (path == '/privacy') return json(privacy);
    if (path == '/auth/login' || path == '/auth/register') {
      if (path == '/auth/register') {
        if (body['acceptedPrivacy'] != true) {
          return error(400, 'Aceite a Política de Privacidade.');
        }
        registrations++;
        avatar = body['avatar'] as String;
      }
      return json({'token': 'token-teste', 'user': user});
    }
    if (!authed) return error(401, 'Faça login.');

    if (path == '/auth/me') {
      if (method == 'PATCH') {
        if (body['name'] == 'Chibata') {
          return error(400, 'Este nome não é permitido.');
        }
        avatar = body['avatar'] as String? ?? avatar;
        name = body['name'] as String? ?? name;
      }
      return json(user);
    }
    if (path == '/auth/me/privacy') {
      privacyAccepted = true;
      return json(user);
    }
    if (path == '/auth/me/export') {
      return json({
        'account': {'name': name, 'email': 'ana@ifba.edu.br'},
        'game': {'favorites': favorites.toList()},
      });
    }
    if (path == '/auth/me/deletion') {
      if (method == 'DELETE') {
        deletionAt = null;
      } else {
        typedConfirmation = body['confirmation'] as String?;
        deletionAt = '2026-11-12T15:00:00.000Z';
      }
      return json(user);
    }
    if (path == '/progress') {
      if (method == 'DELETE') {
        history.clear();
        favorites.clear();
        unlocked.clear();
        owned.clear();
        cooldowns.clear();
        failures.clear();
        hintsUsed.clear();
        equipped.clear();
        chests.updateAll((kind, count) => 0);
        dailyChestEarned = false;
        attempts.clear();
        shields = 0;
        wallet = {'yellow': 0, 'blue': 0, 'golden': 1};
        if (avatar == 'cecilia') avatar = 'clarice';
      }
      return json(progress);
    }
    if (path == '/favorites') {
      return json([for (final id in favorites) _topics[id]]);
    }
    if (segments[0] == 'favorites') {
      method == 'PUT'
          ? favorites.add(segments[1])
          : favorites.remove(segments[1]);
      return http.Response('', 204);
    }
    if (path == '/history') return json(history.reversed.toList());
    if (path == '/shop') return json(shop);
    if (segments[0] == 'shop') {
      final id = segments[1];
      if (segments[2] == 'equip') {
        equipped.containsKey('title')
            ? equipped.remove('title')
            : equipped['title'] = 'Fera da Crase';
        return json(shop);
      }
      final price = switch (id) {
        'escudo' => {'yellow': 50},
        'titulo:fera-da-crase' => {'golden': 1},
        _ => {'blue': 1},
      };
      if (!_afford(price)) return error(402, 'Cristais insuficientes.');
      _pay(price);
      id == 'escudo' ? shields++ : owned.add(id);
      // Cosmético comprado já sai em uso.
      if (id == 'titulo:fera-da-crase') equipped['title'] = 'Fera da Crase';
      return json(shop);
    }
    if (segments[0] == 'chests') {
      final kind = segments[1];
      if (chests[kind]! < 1) return error(409, 'Você não tem este baú.');
      chests[kind] = chests[kind]! - 1;
      wallet = {...wallet, 'yellow': wallet['yellow']! + 10};
      return json({
        'kind': kind,
        'prize': {'yellow': 10, 'blue': 0, 'golden': 0},
        'progress': progress,
      });
    }
    if (segments[0] == 'ranking') {
      rankingScope = request.url.queryParameters['scope'];
      if (segments.length == 2) {
        classCode = method == 'PUT'
            ? (body['code'] as String).toUpperCase()
            : null;
        rankingScope = 'class';
      }
      return json(ranking);
    }
    if (segments[0] == 'players') return json(rival);

    final topicId = segments[1];
    final title = topicId == _bossId
        ? 'Chefão: Palavras parecidas'
        : _topics[topicId]!['title'] as String;
    switch (segments.sublist(2).join('/')) {
      case 'unlock':
        if (!_afford({'yellow': 20})) {
          return error(402, 'Cristais insuficientes.');
        }
        _pay({'yellow': 20});
        unlocked.add(topicId);
        return json(progress);

      case 'skip-cooldown':
        if (!_afford({'yellow': 10})) {
          return error(402, 'Cristais insuficientes.');
        }
        _pay({'yellow': 10});
        cooldowns.remove(topicId);
        return json(progress);

      case 'quiz':
        if (_locked(topicId)) return error(403, 'Desbloqueie esta lição.');
        if (cooldowns.containsKey(topicId)) {
          return error(409, 'Esta lição está em espera.');
        }
        if (!attempts.containsKey(topicId)) hintsUsed.remove(topicId);
        final attempt = attempts[topicId] ??= (answered: 0, mistakes: 0);
        return json({
          'topicId': topicId,
          'topicTitle': title,
          'boss': topicId == _bossId,
          'questions': [
            for (var i = 1; i <= questionCount; i++)
              {
                ..._question,
                'id': 'q$i',
                // A dica eliminou "más" na pergunta em que foi usada.
                'eliminated': [
                  if (i == attempt.answered + 1 &&
                      (hintsUsed[topicId] ?? 0) > 0)
                    2,
                ],
              },
          ],
          'answered': attempt.answered,
          'heartsLeft': 3 - attempt.mistakes,
          'maxHearts': 3,
          'hints': _hints(topicId),
          'timer': topicId == _bossId
              ? {'totalSeconds': 180, 'secondsLeft': 3}
              : null,
        });

      case 'quiz/timeout':
        attempts.remove(topicId);
        return json({
          'status': 'failed',
          'timer': {'totalSeconds': 180, 'secondsLeft': 0},
          'failure': {
            'penalty': {'yellow': 0, 'blue': 0, 'golden': 0},
            'cooldownUntil': null,
            'skipPrice': {'yellow': 10},
            'timedOut': true,
          },
          'progress': progress,
        });

      case 'quiz/hints':
        if (!_afford({'yellow': 3})) {
          return error(402, 'Cristais insuficientes.');
        }
        _pay({'yellow': 3});
        final used = hintsUsed[topicId] = (hintsUsed[topicId] ?? 0) + 1;
        return json({
          'questionId': 'q${attempts[topicId]!.answered + 1}',
          'eliminated': [2],
          'clue': used == 1 ? null : 'Pista ${used - 1} da lição',
          'hints': _hints(topicId),
          'progress': progress,
        });

      case 'quiz/answers':
        var attempt = attempts[topicId]!;
        if (body['questionId'] != 'q${attempt.answered + 1}') {
          return error(400, 'Responda a próxima pergunta.');
        }
        final correct = body['optionIndex'] == 1;
        attempt = attempts[topicId] = (
          answered: attempt.answered + 1,
          mistakes: attempt.mistakes + (correct ? 0 : 1),
        );
        final outcome = {
          'correct': correct,
          'correctIndex': 1,
          'explanation': 'Há oposição entre as ideias.',
          'heartsLeft': 3 - attempt.mistakes,
          'extraHeartUsed': false,
        };

        if (attempt.mistakes >= 3) {
          attempts.remove(topicId);
          final penalty = wallet['yellow']! < 5 ? wallet['yellow']! : 5;
          _pay({'yellow': penalty});
          final until = waitMinutes == 0
              ? null
              : DateTime.now().add(Duration(minutes: waitMinutes));
          if (until != null) cooldowns[topicId] = until;
          failures[topicId] = (failures[topicId] ?? 0) + 1;
          return json({
            ...outcome,
            'status': 'failed',
            'failure': {
              'penalty': {'yellow': penalty, 'blue': 0, 'golden': 0},
              'cooldownUntil': until?.toUtc().toIso8601String(),
              'skipPrice': {'yellow': 10},
            },
            'progress': progress,
          });
        }
        if (attempt.answered < questionCount) {
          return json({...outcome, 'status': 'playing'});
        }

        attempts.remove(topicId);
        final isFirst = history.isEmpty;
        // Só a primeira conclusão de cada lição paga cristais.
        final kind = _completed(topicId) ? 'replay' : 'first';
        final crystals = {
          'yellow': kind == 'first' ? 20 : 0,
          'blue': kind == 'first' ? 1 : 0,
          'golden': 0,
        };
        wallet = {
          for (final entry in wallet.entries)
            entry.key: entry.value + crystals[entry.key]!,
        };
        final result = {
          'id': 'r${history.length + 1}',
          'topicId': topicId,
          'topicTitle': title,
          'score': questionCount - attempt.mistakes,
          'total': questionCount,
          'answeredAt': '2026-10-10T12:00:00.000Z',
          'xp': 30,
        };
        history.add(result);
        // A segunda lição do dia fecha a missão e rende o baú, uma vez.
        final chestEarned = history.length >= 2 && !dailyChestEarned;
        if (chestEarned) {
          dailyChestEarned = true;
          chests['common'] = chests['common']! + 1;
        }
        return json({
          ...outcome,
          'status': 'completed',
          'result': {
            ...result,
            'corrections': <Object>[],
            'xpEarned': 30,
            'crystalsEarned': crystals,
            'kind': kind,
            'xpBoosted': false,
            'chestsEarned': [if (chestEarned) 'common'],
            'nextLessonId': nextLessonId,
            'stars': attempt.mistakes == 0 ? 5 : 4,
            'leveledUp': false,
            'streakExtended': isFirst,
            'newAchievements': [
              if (isFirst) {..._firstQuiz, 'unlocked': true},
            ],
          },
          'progress': progress,
        });
    }
    return error(404, 'Rota não encontrada.');
  });
}

Future<_FakeApi> _pumpApp(WidgetTester tester, {int questionCount = 1}) async {
  SharedPreferences.setMockInitialValues({});
  // Tela de celular, que é onde o app roda.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final fake = _FakeApi(questionCount: questionCount);
  await tester.pumpWidget(
    QuizOrtografiaApp(
      api: ApiClient(httpClient: fake.client, baseUrl: 'http://api.test'),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _fillCredentials(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'E-mail'),
    'ana@ifba.edu.br',
  );
  await tester.enterText(find.widgetWithText(TextFormField, 'Senha'), '1234');
}

/// Notificação de conquista com o título [title].
Finder _toast(String title) => find.descendant(
  of: find.byType(AchievementToaster),
  matching: find.ancestor(
    of: find.text('Conquista desbloqueada!'),
    matching: find.widgetWithText(InkWell, title),
  ),
);

/// A partir da tela de login, cria uma conta nova.
Future<void> _register(WidgetTester tester) async {
  await tester.tap(find.text('Não tem conta? Cadastre-se'));
  await tester.pumpAndSettle();
  // Dois personagens são iniciais; os outros dois só na loja.
  expect(find.text('Na loja'), findsNWidgets(2));
  await tester.tap(find.text('Graciliano'));
  await tester.enterText(find.widgetWithText(TextFormField, 'Nome'), 'Ana');
  await _fillCredentials(tester);
  // Sem aceitar a política de privacidade não há conta.
  final create = find.widgetWithText(FilledButton, 'Criar conta');
  await tester.ensureVisible(create);
  await tester.tap(create);
  await tester.pumpAndSettle();
  expect(
    find.text('Para criar a conta, aceite a Política de Privacidade.'),
    findsOneWidget,
  );
  await tester.ensureVisible(find.byType(CheckboxListTile));
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
  await tester.ensureVisible(create);
  await tester.tap(create);
  // Criar a conta já desbloqueia a primeira conquista, anunciada no topo.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  expect(_toast('Entrou para a Academia'), findsOneWidget);
  await tester.pumpAndSettle();
  expect(find.text('Conquista desbloqueada!'), findsNothing);
}

/// A partir da trilha: abre a lição "Mas ou mais", cria a conta e entra nela.
Future<void> _registerAndOpenLesson(WidgetTester tester) async {
  await tester.tap(find.text('Mas ou mais'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Jogar fase'));
  await tester.pumpAndSettle();
  await _register(tester);
}

Future<void> _answer(WidgetTester tester, String option) async {
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Confirmar'));
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('visitante consulta tópicos e explicações sem login', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.text('Bora jogar?'), findsOneWidget);
    expect(find.text('PALAVRAS PARECIDAS'), findsOneWidget);
    // A explicação de uma lição paga também é pública.
    await tester.tap(find.text('Crase'));
    await tester.pumpAndSettle();

    expect(find.text('Explicação de Crase.'), findsOneWidget);
    expect(find.text('Estudei, mas não passei.'), findsOneWidget);
  });

  testWidgets('áreas restritas pedem login ao visitante', (tester) async {
    await _pumpApp(tester);

    await _openTab(tester, 'Loja');
    expect(find.textContaining('Entre para ganhar cristais'), findsOneWidget);
    await _openTab(tester, 'Conquistas');
    expect(find.textContaining('Entre para desbloquear'), findsOneWidget);
    await _openTab(tester, 'Ranking');
    expect(find.textContaining('Entre para disputar'), findsOneWidget);

    // Tentar jogar como visitante leva à tela de login.
    await _openTab(tester, 'Trilha');
    await tester.tap(find.text('Mas ou mais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jogar fase'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'E-mail'), findsOneWidget);
  });

  testWidgets('jogador escolhe personagem, joga a fase e ganha recompensas', (
    tester,
  ) async {
    final fake = await _pumpApp(tester);

    await tester.tap(find.text('Mas ou mais'));
    await tester.pumpAndSettle();

    // Favoritar exige login; depois do cadastro o tópico é favoritado.
    await tester.tap(find.byTooltip('Favoritar'));
    await tester.pumpAndSettle();
    await _register(tester);
    expect(fake.registrations, 1);
    expect(fake.avatar, 'graciliano');
    expect(fake.favorites, {'mas-mais'});
    expect(find.byTooltip('Remover dos favoritos'), findsOneWidget);

    await tester.tap(find.text('Jogar fase'));
    await tester.pumpAndSettle();
    expect(find.text('Queria ir, ___ não posso.'), findsOneWidget);
    expect(find.bySemanticsLabel('3 de 3 corações'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar'))
          .onPressed,
      isNull,
    );

    // A resposta é conferida na hora pelo servidor. A última já fecha a
    // lição, então a conquista é anunciada ali mesmo.
    await tester.tap(find.text('mas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_toast('Primeira missão cumprida'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Conquista desbloqueada!'), findsNothing);
    expect(find.text('Mandou bem!'), findsOneWidget);
    expect(find.text('Há oposição entre as ideias.'), findsOneWidget);

    await tester.tap(find.text('Ver resultado'));
    await tester.pumpAndSettle();
    expect(find.text('Perfeito!'), findsOneWidget);
    expect(find.text('1 de 1 respostas certas'), findsOneWidget);
    expect(find.text('+30 XP'), findsOneWidget);
    expect(find.bySemanticsLabel('20 amarelos e 1 azul'), findsOneWidget);
    expect(find.bySemanticsLabel('5 de 5 estrelas'), findsOneWidget);
    expect(find.text('Ofensiva de 1 dia!'), findsOneWidget);
    expect(find.text('NOVA CONQUISTA'), findsOneWidget);

    // O resultado puxa para a próxima missão da trilha.
    expect(find.text('Próxima lição'), findsOneWidget);

    // De volta à trilha: carteira na barra, progresso no cartão, fase verde.
    await tester.tap(find.text('Voltar à trilha'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('20 amarelos, 1 azul, 1 dourado'),
      findsOneWidget,
    );
    expect(find.text('Olá, Ana!'), findsOneWidget);
    expect(find.text('Nível 1 · Aprendiz'), findsOneWidget);
    expect(find.text('30/100 XP'), findsOneWidget);
    expect(find.text('dia seguido'), findsOneWidget);
    expect(find.text('lição hoje'), findsOneWidget);
    expect(find.text('Missões de hoje'), findsOneWidget);
    expect(find.text('Conclua 2 lições'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    final card = tester.widget<Card>(
      find.ancestor(of: find.text('Mas ou mais'), matching: find.byType(Card)),
    );
    expect(
      (card.shape! as RoundedRectangleBorder).side.color,
      const Color(0xFF1E9E5A),
    );

    // Repetir a lição não rende cristais, e o app avisa. Mas é a segunda
    // lição do dia: a missão se cumpre e rende um baú.
    await tester.tap(find.text('Mas ou mais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jogar fase'));
    await tester.pumpAndSettle();
    await _answer(tester, 'mas');
    expect(find.text('Combo! 2 acertos seguidos'), findsNothing);
    await tester.tap(find.text('Ver resultado'));
    await tester.pumpAndSettle();
    expect(find.textContaining('não rende cristais'), findsOneWidget);
    expect(find.text('Você ganhou um baú comum!'), findsOneWidget);
    expect(fake.chests['common'], 1);

    // O baú balança até ser aberto; o prêmio vai para a carteira.
    await tester.tap(find.widgetWithText(FilledButton, 'Abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('O que será que tem dentro?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Abrir'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Você ganhou!'), findsOneWidget);
    expect(find.text('10 amarelos para a sua carteira.'), findsOneWidget);
    await tester.tap(find.text('Legal!'));
    await tester.pumpAndSettle();
    expect(fake.chests['common'], 0);
    expect(fake.wallet['yellow'], 30);
    expect(find.text('Baú aberto.'), findsOneWidget);

    await tester.tap(find.text('Voltar à trilha'));
    await tester.pumpAndSettle();
    expect(find.text('Baú conquistado!'), findsOneWidget);

    await _openTab(tester, 'Conquistas');
    expect(find.text('2 de 2 conquistas'), findsOneWidget);
    await tester.tap(find.text('Entrou para a Academia'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Desbloqueada!'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    // Favoritos e histórico ficam dentro do perfil.
    await _openTab(tester, 'Perfil');
    expect(find.text('ana@ifba.edu.br'), findsOneWidget);
    expect(find.text('Baús: 0'), findsOneWidget);

    // Tocar no nível abre a trilha de níveis, com o que cada um pede.
    await tester.tap(find.text('Nível 1 · Aprendiz'));
    await tester.pumpAndSettle();
    expect(find.text('Trilha de níveis'), findsOneWidget);
    expect(find.text('Você está aqui'), findsOneWidget);
    expect(find.text('Sem espera ao perder os corações'), findsOneWidget);
    expect(find.text('Nível 3 · Escriba'), findsOneWidget);
    expect(find.textContaining('200 XP no total'), findsOneWidget);
    expect(find.text('Espera ao perder os corações: 15 min'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Trilha de níveis'), findsNothing);

    await tester.scrollUntilVisible(find.text('Ver histórico'), 200);
    await tester.tap(find.text('Ver histórico'));
    await tester.pumpAndSettle();
    expect(find.text('1/1'), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Meus favoritos'), 200);
    await tester.tap(find.text('Meus favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('Mas ou mais'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Resetar pede confirmação; cancelar não apaga nada.
    await tester.scrollUntilVisible(find.text('Resetar progresso'), 200);
    await tester.tap(find.text('Resetar progresso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(fake.history, hasLength(2));

    await tester.tap(find.text('Resetar progresso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar tudo'));
    await tester.pumpAndSettle();
    expect(fake.history, isEmpty);
    expect(fake.favorites, isEmpty);
    expect(
      find.bySemanticsLabel('0 amarelos, 0 azuis, 1 dourado'),
      findsOneWidget,
    );
    // Zerar não é desbloquear: nenhuma conquista é anunciada.
    expect(find.text('Conquista desbloqueada!'), findsNothing);

    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(find.textContaining('navegando como visitante'), findsOneWidget);

    // A conta criada entra de novo pela tela de login, sem novo cadastro.
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Nome'), findsNothing);
    await _fillCredentials(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(fake.registrations, 1);
    expect(find.text('ana@ifba.edu.br'), findsOneWidget);
    // Entrar em uma conta existente não reanuncia conquistas antigas.
    expect(find.text('Conquista desbloqueada!'), findsNothing);
  });

  testWidgets('cristais compram itens na loja e liberam lições pagas', (
    tester,
  ) async {
    final fake = await _pumpApp(tester);
    await _registerAndOpenLesson(tester);
    await _answer(tester, 'mas');
    await tester.tap(find.text('Ver resultado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar à trilha'));
    await tester.pumpAndSettle();
    expect(fake.wallet, {'yellow': 20, 'blue': 1, 'golden': 1});

    await _openTab(tester, 'Loja');
    expect(find.text('Guardados: 0/2'), findsOneWidget);

    // 20 amarelos não pagam os 50 do escudo: o diálogo não deixa comprar.
    await tester.tap(find.widgetWithText(FilledButton, 'Comprar').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Você ainda não tem cristais suficientes.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.widgetWithText(FilledButton, 'Comprar'),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(fake.shields, 0);

    // 1 azul paga a Cecília, que passa a poder ser usada no perfil.
    await tester.tap(find.widgetWithText(FilledButton, 'Comprar').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Comprar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fake.owned, {'avatar:cecilia'});
    expect(find.text('Você já tem'), findsOneWidget);
    expect(
      find.bySemanticsLabel('20 amarelos, 0 azuis, 1 dourado'),
      findsOneWidget,
    );

    // O título comprado já sai em uso e dá para tirar e pôr de volta.
    await tester.tap(find.widgetWithText(FilledButton, 'Comprar').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Comprar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(fake.equipped, {'title': 'Fera da Crase'});
    expect(find.text('Em uso'), findsOneWidget);
    await tester.tap(find.text('Tirar'));
    await tester.pumpAndSettle();
    expect(fake.equipped, isEmpty);
    await tester.tap(find.text('Usar'));
    await tester.pumpAndSettle();
    expect(find.text('Em uso'), findsOneWidget);

    await _openTab(tester, 'Perfil');
    expect(find.text('Nível 1 · Fera da Crase'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Trocar personagem'), 200);
    await tester.ensureVisible(find.text('Trocar personagem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trocar personagem'));
    await tester.pumpAndSettle();
    expect(find.text('Na loja'), findsOneWidget);
    await tester.tap(find.text('Cecília'));
    await tester.pumpAndSettle();
    expect(fake.avatar, 'cecilia');

    // Lição paga: aparece com o preço na trilha e é liberada com cristais.
    await _openTab(tester, 'Trilha');
    await tester.scrollUntilVisible(find.text('Liberar: '), 200);
    expect(find.text('Liberar: '), findsOneWidget);
    await tester.tap(find.text('Crase'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liberar fase'));
    await tester.pumpAndSettle();
    expect(find.text('Liberar esta fase?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Liberar'));
    await tester.pumpAndSettle();

    expect(fake.unlocked, {'crase'});
    expect(fake.wallet['yellow'], 0);
    expect(find.textContaining('Crase · Pergunta 1 de 1'), findsOneWidget);
  });

  testWidgets(
    'sem corações: penalidade, espera e opção de pagar para refazer',
    (tester) async {
      final fake = await _pumpApp(tester, questionCount: 3);
      await _registerAndOpenLesson(tester);
      fake.wallet = {'yellow': 17, 'blue': 0, 'golden': 1};

      await _answer(tester, 'mais');
      expect(find.text('Quase! Você perdeu um coração'), findsOneWidget);
      expect(find.bySemanticsLabel('2 de 3 corações'), findsOneWidget);

      // Sair da lição não devolve o coração: a tentativa continua no servidor.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jogar fase'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pergunta 2 de 3'), findsOneWidget);
      expect(find.bySemanticsLabel('2 de 3 corações'), findsOneWidget);

      await _answer(tester, 'mais');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // O terceiro erro encerra a tentativa: cobra 5 e põe a lição em espera.
      await _answer(tester, 'mais');
      expect(find.text('Infelizmente, não foi dessa vez'), findsOneWidget);
      expect(find.textContaining('o certo era "mas"'), findsOneWidget);
      expect(find.text('Penalidade: '), findsOneWidget);
      expect(find.text('Esta lição volta em 5 min'), findsOneWidget);
      expect(fake.wallet['yellow'], 12);
      expect(fake.history, isEmpty);

      // Pagar 10 libera uma tentativa nova, do início.
      await tester.tap(find.text('Refazer lição agora'));
      await tester.pumpAndSettle();
      expect(fake.wallet['yellow'], 2);
      expect(find.textContaining('Pergunta 1 de 3'), findsOneWidget);
      expect(find.bySemanticsLabel('3 de 3 corações'), findsOneWidget);

      // Perdendo de novo, o que sobrou não paga outra tentativa imediata.
      for (var i = 0; i < 3; i++) {
        await _answer(tester, 'mais');
        if (i < 2) {
          await tester.tap(find.text('Continuar'));
          await tester.pumpAndSettle();
        }
      }
      expect(fake.wallet['yellow'], 0);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Refazer lição agora'),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.textContaining('não tem cristais para refazer'),
        findsOneWidget,
      );

      // Resta voltar à trilha, onde a lição aparece em espera.
      await tester.ensureVisible(find.text('Voltar ao menu das lições'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voltar ao menu das lições'));
      await tester.pumpAndSettle();
      expect(find.text('Olá, Ana!'), findsOneWidget);
      expect(find.text('Em espera: volta em 5 min'), findsOneWidget);
      expect(find.text('2 tentativas'), findsOneWidget);

      // Tocar na carteira explica cada cristal.
      await tester.tap(find.bySemanticsLabel(RegExp('amarelos, .* dourado')));
      await tester.pumpAndSettle();
      expect(find.text('Seus cristais'), findsOneWidget);
      expect(find.text('Cristal amarelo'), findsOneWidget);
      expect(find.text('Cristal azul'), findsOneWidget);
      expect(find.text('Cristal dourado'), findsOneWidget);
      await tester.ensureVisible(find.text('Entendi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entendi'));
      await tester.pumpAndSettle();
      expect(find.text('Seus cristais'), findsNothing);
      expect(fake.history, isEmpty);

      await tester.tap(find.text('Mas ou mais'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Em espera'));
      await tester.pumpAndSettle();
      expect(find.text('Lição em espera'), findsOneWidget);
      await tester.tap(find.text('Esperar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pergunta'), findsNothing);
    },
  );

  testWidgets('no nível 1, perder os corações não põe a lição em espera', (
    tester,
  ) async {
    final fake = await _pumpApp(tester, questionCount: 3);
    fake.waitMinutes = 0;
    fake.wallet = {'yellow': 9, 'blue': 0, 'golden': 1};
    await _registerAndOpenLesson(tester);
    Future<void> useHint() async {
      expect(find.text('Usar uma dica?'), findsOneWidget);
      await tester.tap(find.text('Usar dica'));
      await tester.pumpAndSettle();
    }

    // A primeira dica elimina uma opção errada da pergunta atual.
    await tester.tap(find.byTooltip('Dicas'));
    await tester.pumpAndSettle();
    await useHint();
    expect(fake.wallet['yellow'], 6);
    expect(find.text('Uma opção errada foi eliminada.'), findsOneWidget);
    await tester.tap(find.text('más'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar'))
          .onPressed,
      isNull,
    );

    // Sem mais o que eliminar, a dica seguinte revela uma pista.
    await tester.tap(find.byTooltip('Dicas'));
    await tester.pumpAndSettle();
    await useHint();
    expect(fake.wallet['yellow'], 3);
    expect(find.text('Pistas desta lição'), findsOneWidget);
    expect(find.text('Pista 1 da lição'), findsOneWidget);
    await tester.tap(find.text('Voltar à lição'));
    await tester.pumpAndSettle();

    // A lâmpada mostra as pistas já vistas e oferece a última dica.
    await tester.tap(find.byTooltip('Dicas'));
    await tester.pumpAndSettle();
    expect(find.text('Pista 1 da lição'), findsOneWidget);
    await tester.tap(find.text('Usar outra dica'));
    await tester.pumpAndSettle();
    await useHint();
    expect(fake.wallet['yellow'], 0);
    expect(find.text('Pista 2 da lição'), findsOneWidget);
    await tester.tap(find.text('Voltar à lição'));
    await tester.pumpAndSettle();

    // Três dicas por tentativa: depois disso, a lâmpada só mostra as pistas.
    await tester.tap(find.byTooltip('Dicas'));
    await tester.pumpAndSettle();
    expect(find.text('Usar outra dica'), findsNothing);
    await tester.tap(find.text('Voltar à lição'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await _answer(tester, 'mais');
      if (i < 2) {
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('Infelizmente, não foi dessa vez'), findsOneWidget);
    expect(find.text('Sem espera no seu nível: tente de novo'), findsOneWidget);
    expect(fake.wallet['yellow'], 0);

    // Refazer não custa cristais, mesmo com a carteira vazia.
    await tester.tap(find.text('Refazer lição'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pergunta 1 de 3'), findsOneWidget);
    expect(fake.wallet['yellow'], 0);
  });

  testWidgets('ranking da semana, turma e chefão da categoria', (tester) async {
    final fake = await _pumpApp(tester);
    await _registerAndOpenLesson(tester);
    await _answer(tester, 'mas');
    await tester.tap(find.text('Ver resultado'));
    await tester.pumpAndSettle();

    // "Próxima lição" abre a explicação da missão seguinte, não o quiz.
    await tester.tap(find.text('Próxima lição'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Mal ou mau'), findsOneWidget);
    expect(find.text('Jogar fase'), findsOneWidget);
    expect(find.textContaining('Pergunta 1 de 1'), findsNothing);
    // Voltar dali cai na trilha, sem passar pela lição anterior.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Jogar fase'), findsNothing);

    // Sem turma, o ranking abre no global.
    await _openTab(tester, 'Ranking');
    expect(find.text('Ranking global'), findsOneWidget);
    expect(find.text('Bia'), findsOneWidget);
    expect(find.text('Nível 4'), findsOneWidget);
    expect(find.text('Ana (você)'), findsOneWidget);
    expect(find.text('30 XP'), findsOneWidget);
    expect(find.textContaining('Termina em 3 dias'), findsOneWidget);

    // Tocar em alguém abre o perfil público, com insígnias e conquistas.
    await tester.tap(find.text('Bia'));
    await tester.pumpAndSettle();
    expect(find.text('Nível 4 · Fera da crase'), findsOneWidget);
    expect(find.text('XP (70 na semana)'), findsOneWidget);
    expect(find.text('Insígnias · 1 de 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Insígnia dos Gêmeos'), findsOneWidget);
    final bossAchievement = find.text('Chefão derrotado: Palavras parecidas');
    await tester.dragUntilVisible(
      bossAchievement,
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    expect(bossAchievement, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A aba da turma convida a entrar em uma; dentro dela, só os colegas.
    await tester.tap(find.text('Turma'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking da turma'), findsOneWidget);
    expect(find.text('Bia'), findsNothing);
    await tester.tap(find.text('Entrar em uma turma'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'turma1');
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(fake.classCode, 'TURMA1');
    expect(find.text('Turma TURMA1'), findsOneWidget);
    expect(find.text('Bia'), findsOneWidget);
    await tester.tap(find.text('Global'));
    await tester.pumpAndSettle();
    expect(find.text('Ranking global'), findsOneWidget);
    await tester.tap(find.text('Turma'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair da turma'));
    await tester.pumpAndSettle();
    expect(fake.classCode, isNull);
    expect(find.text('Ranking da turma'), findsOneWidget);

    // No próprio perfil, a insígnia do chefão ainda está por ganhar.
    await _openTab(tester, 'Perfil');
    expect(find.text('Insígnias · 0 de 1'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Insígnia dos Gêmeos, bloqueada'),
      findsOneWidget,
    );

    // O chefão fecha a categoria e só abre com todas as lições concluídas.
    await _openTab(tester, 'Trilha');
    final boss = find.text('Chefão: Palavras parecidas');
    await tester.scrollUntilVisible(boss, 200);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Prêmio da primeira vitória: baú raro'),
      findsOneWidget,
    );
    await tester.tap(boss);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.textContaining('Conclua todas as lições'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Pergunta'), findsNothing);

    // Com a categoria completa, o chefão vira uma lição jogável.
    fake.history.add({
      'id': 'r9',
      'topicId': 'mal-mau',
      'topicTitle': 'Mal ou mau',
      'score': 1,
      'total': 1,
      'answeredAt': '2026-10-10T12:00:00.000Z',
      'xp': 30,
    });
    await _openTab(tester, 'Conquistas');
    await _openTab(tester, 'Trilha');
    await tester.scrollUntilVisible(boss, 200);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(boss);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Chefão: Palavras parecidas · Pergunta 1 de 1'),
      findsOneWidget,
    );

    // O chefão tem tempo: a barra esvazia e, no zero, a tentativa é perdida.
    expect(find.bySemanticsLabel('Tempo restante: 0:03'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Tempo restante: 0:02'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('O tempo acabou!'), findsOneWidget);
    expect(find.textContaining('Na última pergunta'), findsNothing);
    expect(find.textContaining('Tempo restante'), findsNothing);

    // Refazer começa outra tentativa, com o relógio cheio de novo.
    await tester.tap(find.text('Refazer lição'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Tempo restante: 0:03'), findsOneWidget);
  });

  testWidgets('privacidade: política, dados, nome e exclusão da conta', (
    tester,
  ) async {
    final fake = await _pumpApp(tester);
    Future<void> tapInProfile(String label) async {
      // Um aviso no rodapé cobriria os últimos botões: espera ele sair.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text(label),
        find.byType(ListView).last,
        const Offset(0, -200),
      );
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    // A política pode ser lida antes de criar a conta.
    await _openTab(tester, 'Perfil');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Não tem conta? Cadastre-se'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ler a política'));
    await tester.tap(find.text('Ler a política'));
    await tester.pumpAndSettle();
    expect(find.text('Quais dados guardamos'), findsOneWidget);
    expect(find.textContaining('dados@teste.dev'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Já tenho conta'));
    await tester.pumpAndSettle();
    await _register(tester);
    expect(fake.registrations, 1);

    // Correção: o nome pode ser trocado, e a API recusa palavrão.
    await tapInProfile('Editar nome');
    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Chibata');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Este nome não é permitido.'), findsOneWidget);
    expect(fake.name, 'Ana');
    await tapInProfile('Editar nome');
    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Ana Lima');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(fake.name, 'Ana Lima');

    // Acesso: uma cópia de tudo o que o jogo guarda.
    await tapInProfile('Ver meus dados');
    expect(find.textContaining('"email": "ana@ifba.edu.br"'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Exclusão: só com a frase digitada por inteiro.
    await tapInProfile('Apagar conta e dados');
    expect(find.textContaining('apagada de vez em 30 dias'), findsOneWidget);
    final delete = find.widgetWithText(FilledButton, 'Apagar minha conta');
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    final field = find.widgetWithText(TextField, 'Confirmação');
    await tester.enterText(field, 'apagar');
    await tester.pump();
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await tester.enterText(field, 'apagar minha conta');
    await tester.pump();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(fake.typedConfirmation, 'apagar minha conta');

    // A conta fica bloqueada até a data, e dá para voltar atrás.
    expect(find.text('Conta em exclusão'), findsOneWidget);
    expect(find.textContaining('12/11/2026'), findsOneWidget);
    expect(find.text('Trilha'), findsNothing);
    await tester.tap(find.text('Cancelar exclusão'));
    await tester.pumpAndSettle();
    expect(fake.deletionAt, isNull);
    expect(find.text('Conta em exclusão'), findsNothing);
    // De volta ao perfil, no mesmo ponto em que estava.
    expect(find.text('Apagar conta e dados'), findsOneWidget);

    // Política nova: quem entra precisa aceitar antes de voltar a jogar.
    await tapInProfile('Sair');
    fake.privacyAccepted = false;
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await _fillCredentials(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Li e aceito'), findsOneWidget);
    expect(find.text('Trilha'), findsNothing);
    await tester.tap(find.text('Li e aceito'));
    await tester.pumpAndSettle();
    expect(fake.privacyAccepted, isTrue);
    expect(find.text('Trilha'), findsOneWidget);
  });
}
