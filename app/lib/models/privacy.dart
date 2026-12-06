class PrivacySection {
  const PrivacySection({required this.title, required this.paragraphs});

  final String title;
  final List<String> paragraphs;

  factory PrivacySection.fromJson(Map<String, dynamic> json) => PrivacySection(
    title: json['title'] as String,
    paragraphs: (json['paragraphs'] as List).cast<String>(),
  );
}

/// Política de privacidade, como publicada pela API.
class PrivacyPolicy {
  const PrivacyPolicy({
    required this.updatedAt,
    required this.controllerName,
    required this.contact,
    required this.graceDays,
    required this.confirmation,
    required this.sections,
  });

  final DateTime updatedAt;

  /// Quem responde pelos dados e por onde falar com ele.
  final String controllerName;
  final String contact;

  /// Dias entre o pedido de exclusão da conta e a exclusão de fato.
  final int graceDays;

  /// Frase que o jogador precisa digitar para pedir a exclusão.
  final String confirmation;

  final List<PrivacySection> sections;

  factory PrivacyPolicy.fromJson(Map<String, dynamic> json) {
    final controller = json['controller'] as Map<String, dynamic>;
    final deletion = json['deletion'] as Map<String, dynamic>;
    return PrivacyPolicy(
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      controllerName: controller['name'] as String,
      contact: controller['contact'] as String,
      graceDays: deletion['graceDays'] as int,
      confirmation: deletion['confirmation'] as String,
      sections: [
        for (final section in json['sections'] as List)
          PrivacySection.fromJson(section as Map<String, dynamic>),
      ],
    );
  }

  /// Diz se [typed] é a frase de confirmação, sem ligar para caixa ou espaços.
  bool confirms(String typed) =>
      typed.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase() ==
      confirmation;
}
