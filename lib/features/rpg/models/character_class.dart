enum CharacterClass {
  warrior,
  archer,
  bard,
  rogue,
  mage,
}

extension CharacterClassExtension on CharacterClass {
  String get id {
    switch (this) {
      case CharacterClass.warrior:
        return 'warrior';
      case CharacterClass.archer:
        return 'archer';
      case CharacterClass.bard:
        return 'bard';
      case CharacterClass.rogue:
        return 'rogue';
      case CharacterClass.mage:
        return 'mage';
    }
  }

  String get displayName {
    switch (this) {
      case CharacterClass.warrior:
        return 'Guerrero';
      case CharacterClass.archer:
        return 'Arquero';
      case CharacterClass.bard:
        return 'Bardo';
      case CharacterClass.rogue:
        return 'Rogue';
      case CharacterClass.mage:
        return 'Mago';
    }
  }

  String get description {
    switch (this) {
      case CharacterClass.warrior:
        return 'Tiene mejores estadísticas base y mayor subida por nivel. Desde el nivel 20 resiste un flechazo: necesita dos para recibir el efecto.';
      case CharacterClass.archer:
        return 'Dispara flechas para mandar tragos IRL. Recupera sus flechas cada día y gana más al subir de nivel.';
      case CharacterClass.bard:
        return 'Descuentos en el mercado, bonus en el casino y salvación d20 contra hechizos IRL desde nivel 20.';
      case CharacterClass.rogue:
        return 'Puede realizar un robo semanal a otro usuario.';
      case CharacterClass.mage:
        return 'Desbloqueará hechizos especiales al subir de nivel.';
    }
  }

  static CharacterClass fromId(String id) {
    switch (id) {
      case 'warrior':
        return CharacterClass.warrior;
      case 'archer':
        return CharacterClass.archer;
      case 'bard':
        return CharacterClass.bard;
      case 'rogue':
        return CharacterClass.rogue;
      case 'mage':
        return CharacterClass.mage;
      default:
        return CharacterClass.warrior;
    }
  }
}