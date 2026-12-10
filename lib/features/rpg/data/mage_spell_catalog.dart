import '../models/mage_spell_model.dart';

/// Hechizos aprobados PEB. Las cartas IRL se crean en la mochila sin
/// interpretar ni automatizar su contenido presencial.
class MageSpellCatalog {
  static const List<int> learningLevels = [1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80];
  static int learningSlotsAtLevel(int level) =>
      learningLevels.where((milestone) => level >= milestone).length;

  static const List<MageSpellModel> spells = [
    // TIER I
    MageSpellModel(id:'mensaje_falso',name:'Mensaje falso',description:'Publica un mensaje en el muro con la identidad visible de otro usuario. Queda constancia interna del autor real.',tier:1,cooldownDays:7,requiresTarget:true,effect:MageSpellEffect.fakePost),
    MageSpellModel(id:'cambio_nombre',name:'Cambio de nombre',description:'Cambia durante 7 días el nombre visible de un perfil.',tier:1,cooldownDays:14,requiresTarget:true,effect:MageSpellEffect.temporaryName),
    MageSpellModel(id:'galleta_suerte',name:'Galleta de la suerte',description:'Recibe una predicción ridícula del Oráculo PEB.',tier:1,cooldownDays:1,requiresTarget:false,effect:MageSpellEffect.fortune),
    MageSpellModel(id:'reroll_tienda',name:'Reroll de tienda',description:'Obtén un reroll gratuito de la tienda RPG.',tier:1,cooldownDays:3,requiresTarget:false,effect:MageSpellEffect.marketReroll),
    // TIER II
    MageSpellModel(id:'ponme_cubata',name:'Ponme un cubata',description:'Carta presencial. Se guarda en tu inventario hasta que la canjees.',tier:2,cooldownDays:14,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'te_pongo_cubata',name:'Te pongo un cubata',description:'Carta presencial. Se guarda en tu inventario hasta que la canjees.',tier:2,cooldownDays:14,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'sobre_extra_tcg',name:'Sobre extra TCG',description:'Obtén un sobre extra de cinco animales, del que conservarás uno.',tier:2,cooldownDays:10,requiresTarget:false,effect:MageSpellEffect.extraFarmPack),
    MageSpellModel(id:'censura_arcana',name:'Censura arcana',description:'Oculta durante 24 horas una publicación del muro elegida por el Mago, sin borrarla.',tier:2,cooldownDays:7,requiresTarget:true,effect:MageSpellEffect.postCensor),
    // TIER III
    MageSpellModel(id:'robo_tcg',name:'Robo TCG',description:'Roba un animal de la granja de otro jugador para llevarlo a la tuya.',tier:3,cooldownDays:21,requiresTarget:true,effect:MageSpellEffect.animalTheft),
    MageSpellModel(id:'norma_una_hora',name:'Norma durante una hora',description:'Carta presencial. Se guarda hasta su canje.',tier:3,cooldownDays:14,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'batalla_extra',name:'Batalla extra',description:'Recibes un crédito para repetir la batalla diaria RPG.',tier:3,cooldownDays:7,requiresTarget:false,effect:MageSpellEffect.extraBattle),
    MageSpellModel(id:'desarme',name:'Desarme',description:'Inhabilita una pieza equipada del objetivo para su siguiente batalla, máximo 48 horas.',tier:3,cooldownDays:10,requiresTarget:true,effect:MageSpellEffect.disarm),
    // TIER IV
    MageSpellModel(id:'del_uno_al_que',name:'Del 1 al que',description:'Carta presencial. Se guarda hasta su canje.',tier:4,cooldownDays:21,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'escudo_rogue',name:'Escudo Rogue',description:'Durante 48 horas bloqueas el próximo robo Rogue, que contará como habilidad consumida.',tier:4,cooldownDays:10,requiresTarget:false,effect:MageSpellEffect.rogueShield),
    MageSpellModel(id:'ronda_juego_beber',name:'Ronda de juego para beber',description:'Carta presencial. Se guarda hasta su canje.',tier:4,cooldownDays:21,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'block_app',name:'Block App',description:'Bloquea el acceso de un perfil a la app durante 48 horas.',tier:4,cooldownDays:30,requiresTarget:true,effect:MageSpellEffect.appBlock),
    // TIER V
    MageSpellModel(id:'del_uno_al_dos',name:'Del 1 al 2',description:'Carta presencial. Se guarda hasta su canje.',tier:5,cooldownDays:30,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'apuesta_forzada',name:'Apuesta forzada',description:'Carta presencial. Se guarda hasta su canje.',tier:5,cooldownDays:30,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'azar',name:'Azar',description:'Lanza un hechizo aleatorio.',tier:5,cooldownDays:14,requiresTarget:false,effect:MageSpellEffect.randomSpell),
    MageSpellModel(id:'invocar_objeto',name:'Invocar objeto',description:'Invoca al azar un objeto de la rareza elegida. A mayor rareza, mayor cooldown.',tier:5,cooldownDays:3,requiresTarget:false,effect:MageSpellEffect.summonItem),
    // TIER VI
    MageSpellModel(id:'hidalgo',name:'Hidalgo',description:'Carta IRL que queda en el inventario hasta su canje.',tier:6,cooldownDays:30,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'manipulacion_pruebas',name:'Manipulación de pruebas',description:'Carta IRL que queda en el inventario hasta su canje.',tier:6,cooldownDays:45,requiresTarget:false,effect:MageSpellEffect.irlCard),
    MageSpellModel(id:'dado_trucado',name:'Dado trucado',description:'Garantiza un resultado ganador en la siguiente apuesta de casino elegible.',tier:6,cooldownDays:45,requiresTarget:false,effect:MageSpellEffect.casinoWin),
    MageSpellModel(id:'exceso_medios',name:'Exceso de medios',description:'Lanza un hechizo que no tengas aprendido, con triple cooldown. No puede duplicarse a sí mismo.',tier:6,cooldownDays:1,requiresTarget:false,effect:MageSpellEffect.overcast),
  ];
  static MageSpellModel? findById(String id) {
    for (final spell in spells) { if (spell.id == id) return spell; }
    return null;
  }
}
