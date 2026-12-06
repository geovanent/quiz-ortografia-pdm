/// Personagem jogável. As artes ficam em `assets/characters/<id>/`.
class GameCharacter {
  const GameCharacter(this.id, this.name);

  final String id;
  final String name;

  String get portrait => 'assets/characters/$id/portrait.png';

  /// Ilustração de conquista deste personagem ([number] de 1 a 20).
  String achievementArt(int number) =>
      'assets/characters/$id/conquista$number.png';
}

const characters = [
  GameCharacter('cecilia', 'Cecília'),
  GameCharacter('clarice', 'Clarice'),
  GameCharacter('graciliano', 'Graciliano'),
  GameCharacter('verissimo', 'Veríssimo'),
];

/// Personagens que podem ser escolhidos no cadastro; os demais se compram na
/// loja. A API valida de novo, isto só evita mostrar opções que ela recusaria.
const starterCharacterIds = ['clarice', 'graciliano'];

/// Quem recebe os visitantes, antes de escolherem um personagem.
const hostCharacter = GameCharacter('graciliano', 'Graciliano');

GameCharacter characterById(String id) => characters.firstWhere(
  (character) => character.id == id,
  orElse: () => characters.first,
);
