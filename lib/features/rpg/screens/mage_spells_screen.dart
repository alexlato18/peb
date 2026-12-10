import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../fish/models/fish_definitions.dart';
import '../../../social/screens/social_video_player_screen.dart';
import '../data/rpg_item_catalog.dart';

import '../../../data/profile_repository.dart';
import '../../../models/profile.dart';
import '../data/mage_spell_catalog.dart';
import '../models/mage_spell_model.dart';
import '../models/rpg_character_model.dart';
import '../services/mage_spell_service.dart';
import '../services/rpg_character_service.dart';

class MageSpellsScreen extends StatefulWidget {
  const MageSpellsScreen({
    super.key,
    required this.currentProfileId,
    required this.characterLevel,
    required this.profileRepository,
  });

  final String currentProfileId;
  // Conservado por compatibilidad con el home que ya pasa este parámetro.
  final int characterLevel;
  final ProfileRepository profileRepository;

  @override
  State<MageSpellsScreen> createState() => _MageSpellsScreenState();
}

class _MageSpellsScreenState extends State<MageSpellsScreen> {
  final MageSpellService _service = MageSpellService();
  final RpgCharacterService _characterService = RpgCharacterService();
  String? _busyId;

  Future<void> _learn(MageSpellModel spell) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Aprender ${spell.name}'),
        content: Text('Tier ${spell.tier} · Nivel ${spell.requiredLevel} mínimo.\n\n'
            '${spell.description}\n\nConsumirás 1 punto de aprendizaje. '
            'La elección es permanente.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Aprender')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyId = spell.id);
    try {
      await _service.learn(mageId: widget.currentProfileId, spellId: spell.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Aprendido: ${spell.name}')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo aprender: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<String?> _chooseOption(String title, List<(String,String)> options) async {
    if (!mounted || options.isEmpty) return null;
    return showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      backgroundColor: const Color(0xFF23352D),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      children: [
        for (final option in options.take(80)) SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, option.$1),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(option.$2, style: const TextStyle(color: Colors.white))),
        ),
      ],
    ));
  }

  // El TextField gestiona internamente su controlador y lo destruye cuando
  // termina la transición del diálogo. No se debe disponer un controlador
  // externo justo después de showDialog(): la ruta aún puede estar montada.
  Future<String?> _writeText(String title, String hint, {int maxLength = 80}) async {
    if (!mounted) return null;
    var input = '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(title),
          content: TextField(
            autofocus: true,
            maxLength: maxLength,
            maxLines: maxLength > 120 ? 5 : 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: hint),
            onChanged: (value) => refresh(() => input = value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: input.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, input.trim()),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
    if (result == null || result.isEmpty) return null;
    return result;
  }

  /// Selector para Censura arcana: texto, fotografías, GIF y vídeos.
  /// Filtramos la consulta por autor EN FIRESTORE para que 80 mensajes
  /// recientes de otros jugadores no oculten los del objetivo.
  Future<String?> _choosePostToCensor(Profile author) async {
    if (!mounted) return null;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('groups')
          .doc('peb')
          .collection('social_posts')
          .where('authorId', isEqualTo: author.id)
          .limit(200)
          .get();
      if (!mounted) return null;

      final posts = snapshot.docs.toList()
        ..sort((a, b) {
          final aTime = a.data()['createdAt'];
          final bTime = b.data()['createdAt'];
          final aMillis = aTime is Timestamp ? aTime.millisecondsSinceEpoch : 0;
          final bMillis = bTime is Timestamp ? bTime.millisecondsSinceEpoch : 0;
          return bMillis.compareTo(aMillis);
        });

      if (posts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${author.name} todavía no tiene publicaciones.'),
        ));
        return null;
      }

      return showDialog<String>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: const Color(0xFF1A2A24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.visibility_off_outlined,
                          color: Color(0xFFFFC875)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Censura arcana',
                                style: TextStyle(color: Colors.white,
                                    fontSize: 17, fontWeight: FontWeight.w700)),
                            Text('${author.name} · ${posts.length} publicaciones',
                                style: const TextStyle(color: Colors.white70,
                                    fontSize: 12)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancelar',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white24, height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: posts.length,
                    itemBuilder: (_, index) {
                      final post = posts[index];
                      final data = post.data();
                      final type = (data['mediaType'] ?? 'text')
                          .toString().toLowerCase();
                      final mediaUrl = (data['mediaUrl'] ?? '').toString();
                      final message = (data['text'] ?? '').toString().trim();
                      final isImage = type == 'image' || type == 'gif';
                      final isVideo = type == 'video';
                      final kindLabel = type == 'gif' ? 'GIF'
                          : isVideo ? 'Vídeo'
                          : isImage ? 'Foto' : 'Texto';
                      final icon = isVideo ? Icons.play_circle_outline
                          : isImage ? Icons.photo_outlined
                          : Icons.article_outlined;
                      final ts = data['createdAt'];
                      final date = ts is Timestamp ? ts.toDate().toLocal() : null;
                      final dateLabel = date == null ? ''
                          : '${date.day.toString().padLeft(2, '0')}/'
                            '${date.month.toString().padLeft(2, '0')}/'
                            '${date.year}';
                      return Card(
                        color: const Color(0xFF25392F),
                        margin: const EdgeInsets.only(bottom: 10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.pop(dialogContext, post.id),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Icon(icon, size: 18,
                                      color: const Color(0xFFFFC875)),
                                  const SizedBox(width: 7),
                                  Text(kindLabel,
                                      style: const TextStyle(
                                          color: Color(0xFFFFC875),
                                          fontWeight: FontWeight.w700)),
                                  const Spacer(),
                                  Text(dateLabel,
                                      style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 11)),
                                ]),
                                if (isImage && mediaUrl.isNotEmpty) ...[
                                  const SizedBox(height: 9),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      mediaUrl,
                                      width: double.infinity,
                                      height: 156,
                                      fit: BoxFit.cover,
                                      cacheWidth: 760,
                                      errorBuilder: (_, __, ___) => Container(
                                        height: 100,
                                        color: Colors.black26,
                                        alignment: Alignment.center,
                                        child: const Text('Imagen no disponible',
                                            style: TextStyle(color: Colors.white70)),
                                      ),
                                    ),
                                  ),
                                ],
                                if (isVideo) ...[
                                  const SizedBox(height: 9),
                                  Container(
                                    height: 96,
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Center(
                                      child: mediaUrl.isEmpty
                                          ? const Text('Vídeo no disponible',
                                              style: TextStyle(color: Colors.white70))
                                          : TextButton.icon(
                                              icon: const Icon(Icons.play_circle_fill),
                                              label: const Text('Ver vídeo'),
                                              onPressed: () => Navigator.of(dialogContext)
                                                  .push(MaterialPageRoute<void>(
                                                    builder: (_) => SocialVideoPlayerScreen(
                                                        videoUrl: mediaUrl),
                                                  )),
                                            ),
                                    ),
                                  ),
                                ],
                                if ((isImage || isVideo) && mediaUrl.isEmpty) ...[
                                  const SizedBox(height: 8),
                                  const Text('Archivo multimedia sin enlace',
                                      style: TextStyle(color: Colors.white60)),
                                ],
                                const SizedBox(height: 8),
                                Text(message.isEmpty
                                    ? (type == 'text'
                                        ? 'Publicación sin texto'
                                        : '$kindLabel sin descripción')
                                    : message,
                                    maxLines: 5,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white)),
                                const SizedBox(height: 5),
                                const Text('Toca esta publicación para censurarla',
                                    style: TextStyle(color: Colors.white54,
                                        fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar las publicaciones: $e'),
        ));
      }
      return null;
    }
  }

  Future<void> _cast(MageSpellModel spell, List<Profile> profiles) async {
    Profile? target;
    String? details;
    String? option;
    // Los hechizos que necesitan un destinatario permiten elegirlo aquí.
    if (spell.requiresTarget) {
      final id = await _chooseOption('Objetivo de ${spell.name}',[
        for (final p in profiles.where((p)=>p.id!=widget.currentProfileId))
          (p.id,p.name),
      ]);
      if(id==null) return;
      for(final p in profiles){if(p.id==id){target=p;break;}}
    }
    if(spell.effect==MageSpellEffect.fakePost){
      details=await _writeText('Mensaje falso','¿Qué quieres publicar?',maxLength:500);
      if(details==null) return;
    }
    if(spell.effect==MageSpellEffect.temporaryName){
      details=await _writeText('Nuevo nombre','Alias durante una semana',maxLength:35);
      if(details==null) return;
    }
    if(spell.effect==MageSpellEffect.postCensor){
      option=await _choosePostToCensor(target!);
      if(option==null) return;
    }
    if(spell.effect==MageSpellEffect.animalTheft){
      final animals=await FirebaseFirestore.instance.collection('groups').doc('peb')
          .collection('profiles').doc(target!.id).collection('farm_animals').get();
      option=await _chooseOption('Animal que vas a robar',[
        for(final doc in animals.docs)
          (doc.id,getFishDefinitionById((doc.data()['animalId']??doc.data()['fishId']??'').toString()).name),
      ]);
      if(option==null) return;
    }
    if(spell.effect==MageSpellEffect.disarm){
      final gear=await _service.getEquippedChoices(
        mageId:widget.currentProfileId,targetId:target!.id);
      option=await _chooseOption('Equipamiento a desarmar',[
        for(final item in gear)
          (item['id']!,RpgItemCatalog.findById(item['itemDefinitionId']!)?.name??'Objeto'),
      ]);
      if(option==null) return;
    }
    if(spell.effect==MageSpellEffect.summonItem){
      option=await _chooseOption('Rareza del objeto',const [
        ('common','Común · CD 2 días'),('uncommon','Poco común · CD 5 días'),
        ('rare','Raro · CD 10 días'),('epic','Épico · CD 20 días'),
        ('legendary','Legendario · CD 45 días'),
      ]);
      if(option==null) return;
    }
    if(spell.effect==MageSpellEffect.overcast){
      option=await _chooseOption('Hechizo que quieres imitar',[
        for(final s in MageSpellCatalog.spells)
          if(s.id!=spell.id && s.effect!=MageSpellEffect.randomSpell)
            (s.id,'Tier ${s.tier} · ${s.name}'),
      ]);
      if(option==null) return;
      final copy=MageSpellCatalog.findById(option)!;
      if(copy.requiresTarget){
        final id=await _chooseOption('Objetivo del hechizo imitado',[
          for (final p in profiles.where((p)=>p.id!=widget.currentProfileId))
            (p.id,p.name),
        ]);
        if(id==null) return;
        for(final p in profiles){if(p.id==id){target=p;break;}}
      }
      if(copy.effect==MageSpellEffect.fakePost){
        details=await _writeText('Mensaje falso','Texto del mensaje',maxLength:500);
        if(details==null) return;
      }
      if(copy.effect==MageSpellEffect.temporaryName){
        details=await _writeText('Nuevo nombre','Nuevo nombre temporal',maxLength:35);
        if(details==null) return;
      }
      String? innerOption;
      if(copy.effect==MageSpellEffect.summonItem){
        innerOption=await _chooseOption('Rareza del objeto a invocar',const [
          ('common','Común'),('uncommon','Poco común'),('rare','Raro'),
          ('epic','Épico'),('legendary','Legendario'),
        ]);
      }
      if(copy.effect==MageSpellEffect.postCensor){
        innerOption=await _choosePostToCensor(target!);
      }
      if(copy.effect==MageSpellEffect.animalTheft){
        final animals=await FirebaseFirestore.instance.collection('groups').doc('peb')
            .collection('profiles').doc(target!.id).collection('farm_animals').get();
        innerOption=await _chooseOption('Animal a robar',[
          for(final doc in animals.docs)
            (doc.id,getFishDefinitionById((doc.data()['animalId']??doc.data()['fishId']??'').toString()).name),
        ]);
      }
      if(copy.effect==MageSpellEffect.disarm){
        final gear=await _service.getEquippedChoices(
          mageId:widget.currentProfileId,targetId:target!.id);
        innerOption=await _chooseOption('Objeto equipado',[
          for(final item in gear)
            (item['id']!,RpgItemCatalog.findById(item['itemDefinitionId']!)?.name??'Objeto'),
        ]);
      }
      if([MageSpellEffect.summonItem,MageSpellEffect.postCensor,
          MageSpellEffect.animalTheft,MageSpellEffect.disarm].contains(copy.effect)){
        if(innerOption==null)return;
        option='$option|$innerOption';
      }
    }
    if(spell.effect==MageSpellEffect.randomSpell){
      // Azar también puede requerir objetivo. Si sale un hechizo que precisa
      // configuración específica, el servicio informa y no consume cooldown.
      final id=await _chooseOption('Objetivo opcional de Azar',[
        ('','Ninguno'),
        for(final p in profiles.where((p)=>p.id!=widget.currentProfileId))
          (p.id,p.name),
      ]);
      if(id==null) return;
      for(final p in profiles){if(p.id==id){target=p;break;}}
      if(target!=null){
        details=await _writeText('Texto opcional','Para mensaje falso o nombre',maxLength:35);
      }
    }
    if(!mounted)return;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('Lanzar ${spell.name}'),
      content:Text('${spell.description}\n\nCooldown base: ${spell.cooldownDays} días. '
        'Las cartas IRL se guardan en tu mochila para canjearlas después.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Lanzar'))],
    ));
    if(ok!=true||!mounted)return;
    setState(()=>_busyId=spell.id);
    try{
      final result=await _service.cast(mageId:widget.currentProfileId,
        spell:spell,targetId:target?.id,targetName:target?.name,
        details:details,option:option);
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text(result),duration:const Duration(seconds:5)));
    }catch(e){
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text('No se pudo lanzar: $e')));
    }finally{if(mounted)setState(()=>_busyId=null);}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101C19),
      appBar: AppBar(backgroundColor:const Color(0xFF192A25),
        foregroundColor:Colors.white,title:const Text('Grimorio · PEB')),
      body: StreamBuilder<RpgCharacterModel?>(
        stream: _characterService.watchCharacter(widget.currentProfileId),
        builder: (context, characterSnap) {
          if (!characterSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final level = characterSnap.data!.level;
          return StreamBuilder<List<String>>(
            stream: _service.watchLearnedSpells(widget.currentProfileId),
            builder: (context, learnedSnap) {
              final learned = learnedSnap.data ?? <String>[];
              final freePoints = MageSpellCatalog.learningSlotsAtLevel(level) - learned.length;
              return StreamBuilder<Map<String, DateTime>>(
                stream: _service.watchCooldowns(widget.currentProfileId),
                builder: (context, cooldownsSnap) {
                  final cooldowns = cooldownsSnap.data ?? {};
                  return StreamBuilder<List<Profile>>(
                    stream: widget.profileRepository.watchProfiles(),
                    builder: (context, profilesSnap) {
                      final profiles = profilesSnap.data ?? [];
                      return ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          Card(color:const Color(0xFF23352D),child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Nivel $level · Puntos para aprender: $freePoints',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color:Colors.white)),
                              const SizedBox(height: 6),
                              const Text('Ganas 1 punto en los niveles 1, 5, 10, 15, '
                                  '20, 25, 30 y 35. Puedes elegir cualquier hechizo '
                                  'de un tier disponible. Los que no elijas siguen cerrados.'),
                              const SizedBox(height: 6),
                              const Text('Escudo y Espejo se aplican por acuerdo en la vida real; '
                                  'la app registra los usos y lanzamientos, no resuelve las defensas.'),
                            ]),
                          )),
                          for (var tier = 1; tier <= 6; tier++) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 18, 8, 6),
                              child: Text('Tier $tier · Nivel mínimo '
                                  '${MageSpellCatalog.spells.firstWhere((s) => s.tier == tier).requiredLevel}',
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color:Colors.white)),
                            ),
                            for (final spell in MageSpellCatalog.spells.where((s) => s.tier == tier))
                              _spellCard(spell, level, learned.contains(spell.id), freePoints,
                                  cooldowns[spell.id], profiles),
                          ],
                        ],
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _spellCard(MageSpellModel spell, int level, bool known, int freePoints,
      DateTime? availableAt, List<Profile> profiles) {
    final tierOpen = level >= spell.requiredLevel;
    final remaining = availableAt?.difference(DateTime.now());
    final cooling = remaining != null && remaining > Duration.zero;
    final durationText = cooling
        ? '${remaining.inDays} d ${remaining.inHours.remainder(24)} h restantes'
        : 'Disponible';
    final canLearn = !known && tierOpen && freePoints > 0 && _busyId == null;
    final canCast = known && !cooling && _busyId == null &&
        (!spell.requiresTarget || profiles.any((p) => p.id != widget.currentProfileId));
    final colors = [
      const Color(0xFF86BBA5),const Color(0xFF79B6DD),
      const Color(0xFFC4A5EA),const Color(0xFFEDA97F),
      const Color(0xFFE39A9D),const Color(0xFFFFD27D),
    ];
    final accent=colors[spell.tier-1];
    return Container(
      margin:const EdgeInsets.symmetric(vertical:5),
      decoration:BoxDecoration(color:const Color(0xFF21332D),
        borderRadius:BorderRadius.circular(17),
        border:Border.all(color:known?accent.withOpacity(.6):Colors.white12)),
      child:Padding(padding:const EdgeInsets.all(13),child:Row(children:[
        Container(width:42,height:42,
          decoration:BoxDecoration(color:accent.withOpacity(.15),borderRadius:BorderRadius.circular(12)),
          child:Icon(known?Icons.auto_awesome: tierOpen?Icons.menu_book_outlined:Icons.lock_outline,
            color:accent,size:22)),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(spell.name,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:15)),
          const SizedBox(height:4),
          Text(spell.description,style:const TextStyle(color:Color(0xFFC7D2C8),fontSize:12)),
          const SizedBox(height:6),
          Text('CD ${spell.cooldownDays} d  ·  ${known ? durationText : tierOpen ? 'Sin aprender' : 'Tier bloqueado'}',
            style:TextStyle(color:accent,fontSize:11,fontWeight:FontWeight.w600)),
        ])),
        const SizedBox(width:6),
        FilledButton(onPressed:known?(canCast?()=>_cast(spell,profiles):null):
            (canLearn?()=>_learn(spell):null),
          style:FilledButton.styleFrom(backgroundColor:accent,
            foregroundColor:const Color(0xFF13211D),
            padding:const EdgeInsets.symmetric(horizontal:12)),
          child:Text(known?'Lanzar':'Aprender',style:const TextStyle(fontSize:12))),
      ])),
    );
  }
}
