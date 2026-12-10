/// Categoría de ejecución, independiente del tier y del cooldown.
enum MageSpellEffect {
  irlCard,
  fakePost,
  temporaryName,
  fortune,
  marketReroll,
  extraFarmPack,
  postCensor,
  animalTheft,
  extraBattle,
  disarm,
  rogueShield,
  appBlock,
  randomSpell,
  summonItem,
  casinoWin,
  overcast,
}

class MageSpellModel {
  final String id;
  final String name;
  final String description;
  final int tier;
  final int cooldownDays;
  final bool requiresTarget;
  final MageSpellEffect effect;

  const MageSpellModel({
    required this.id, required this.name, required this.description,
    required this.tier, required this.cooldownDays,
    required this.requiresTarget, required this.effect,
  });

  int get requiredLevel => switch (tier) {
    1 => 1, 2 => 5, 3 => 10, 4 => 15, 5 => 20, 6 => 30,
    _ => 999,
  };
}
