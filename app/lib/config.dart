import 'package:flutter/foundation.dart';

/// Endereço da API NestJS (`servicos/`, `docker compose up`).
///
/// Para outro endereço, rode com `--dart-define=API_URL=http://IP:3333`
/// (por exemplo, um celular de verdade na mesma rede do computador).
const _apiUrlFromEnv = String.fromEnvironment('API_URL');

String get apiBaseUrl {
  if (_apiUrlFromEnv.isNotEmpty) return _apiUrlFromEnv;
  // No emulador Android, o computador é 10.0.2.2; nos demais, localhost.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3333';
  }
  return 'http://localhost:3333';
}
