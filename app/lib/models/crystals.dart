/// Os três tipos de cristal, do mais comum ao mais raro.
enum CrystalKind {
  yellow('amarelo', 'amarelos'),
  blue('azul', 'azuis'),
  golden('dourado', 'dourados');

  const CrystalKind(this.singular, this.plural);

  final String singular;
  final String plural;

  String label(int amount) => amount == 1 ? singular : plural;
}

/// Uma quantia de cristais: o saldo da carteira, um preço ou uma recompensa.
class Crystals {
  const Crystals({this.yellow = 0, this.blue = 0, this.golden = 0});

  final int yellow;
  final int blue;
  final int golden;

  /// Aceita mapas parciais: preços só trazem os tipos que cobram.
  factory Crystals.fromJson(Map<String, dynamic>? json) => Crystals(
    yellow: json?['yellow'] as int? ?? 0,
    blue: json?['blue'] as int? ?? 0,
    golden: json?['golden'] as int? ?? 0,
  );

  int of(CrystalKind kind) => switch (kind) {
    CrystalKind.yellow => yellow,
    CrystalKind.blue => blue,
    CrystalKind.golden => golden,
  };

  bool get isEmpty => yellow == 0 && blue == 0 && golden == 0;

  /// Só os tipos com quantia maior que zero, na ordem de raridade.
  List<(CrystalKind, int)> get parts => [
    for (final kind in CrystalKind.values)
      if (of(kind) > 0) (kind, of(kind)),
  ];

  bool covers(Crystals price) =>
      CrystalKind.values.every((kind) => of(kind) >= price.of(kind));

  /// Ex.: "20 amarelos e 2 azuis".
  String describe() {
    final texts = [
      for (final (kind, amount) in parts) '$amount ${kind.label(amount)}',
    ];
    if (texts.length <= 1) return texts.join();
    return '${texts.sublist(0, texts.length - 1).join(', ')} e ${texts.last}';
  }
}
