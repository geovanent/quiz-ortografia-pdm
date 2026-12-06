import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_ortografia/services/reminders.dart';

void main() {
  test('o lembrete toca hoje às 19h só para quem ainda não jogou', () {
    final morning = DateTime(2026, 10, 10, 9, 30);
    final night = DateTime(2026, 10, 10, 21);

    expect(
      nextReminder(morning, playedToday: false),
      DateTime(2026, 10, 10, 19),
    );
    // Já jogou hoje: o próximo aviso é o de amanhã.
    expect(
      nextReminder(morning, playedToday: true),
      DateTime(2026, 10, 11, 19),
    );
    // Passou das 19h: fica para amanhã, mesmo sem ter jogado.
    expect(nextReminder(night, playedToday: false), DateTime(2026, 10, 11, 19));
  });

  test('o texto do lembrete fala da ofensiva em jogo', () {
    expect(reminderBody(0), contains('Comece uma ofensiva'));
    expect(reminderBody(1), contains('ofensiva de 1 dia'));
    expect(reminderBody(12), contains('ofensiva de 12 dias'));
  });
}
