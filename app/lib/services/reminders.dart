import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Lembrete diário para o jogador não perder a ofensiva.
abstract class Reminders {
  /// Reagenda o lembrete com o estado atual do jogador.
  Future<void> sync({required bool playedToday, required int streakDays});

  /// Cancela o lembrete (ao sair da conta).
  Future<void> cancel();
}

/// Usado nos testes e em plataformas sem notificações.
class NoReminders implements Reminders {
  const NoReminders();

  @override
  Future<void> sync({
    required bool playedToday,
    required int streakDays,
  }) async {}

  @override
  Future<void> cancel() async {}
}

/// Quando o lembrete deve tocar: hoje às [hour] horas, se o jogador ainda não
/// jogou e a hora não passou; senão, amanhã.
DateTime nextReminder(
  DateTime now, {
  required bool playedToday,
  int hour = 19,
}) {
  final today = DateTime(now.year, now.month, now.day, hour);
  return !playedToday && now.isBefore(today)
      ? today
      : today.add(const Duration(days: 1));
}

/// O texto do lembrete, conforme a ofensiva que estará em jogo.
String reminderBody(int streakDays) => switch (streakDays) {
  0 => 'Que tal uma lição rápida hoje? Comece uma ofensiva!',
  1 => 'Sua ofensiva de 1 dia está em risco. Uma lição rápida resolve!',
  _ =>
    'Sua ofensiva de $streakDays dias está em risco. '
        'Uma lição rápida resolve!',
};

/// Notificação local, agendada no próprio aparelho: um único lembrete, que é
/// reagendado sempre que o progresso muda.
class LocalReminders implements Reminders {
  static const _id = 1;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _ready;

  /// Inicializa o plugin e pede permissão uma única vez.
  Future<bool> _init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      return true;
    } catch (error) {
      // Sem notificações (permissão negada, plataforma sem suporte): o jogo
      // segue normalmente, só sem o lembrete.
      debugPrint('Lembretes indisponíveis: $error');
      return false;
    }
  }

  @override
  Future<void> sync({
    required bool playedToday,
    required int streakDays,
  }) async {
    if (!await (_ready ??= _init())) return;
    try {
      await _plugin.cancel(id: _id);
      await _plugin.zonedSchedule(
        id: _id,
        title: 'QuizOrtografia',
        body: reminderBody(streakDays),
        // O instante é absoluto: 19h no relógio do aparelho.
        scheduledDate: tz.TZDateTime.from(
          nextReminder(DateTime.now(), playedToday: playedToday),
          tz.UTC,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'lembrete-diario',
            'Lembrete diário',
            channelDescription: 'Avisa quando a ofensiva está em risco.',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error) {
      debugPrint('Não foi possível agendar o lembrete: $error');
    }
  }

  @override
  Future<void> cancel() async {
    if (!await (_ready ??= _init())) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (error) {
      debugPrint('Não foi possível cancelar o lembrete: $error');
    }
  }
}
