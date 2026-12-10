import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../data/profile_repository.dart';
import '../../../models/profile.dart';

/// Tablón público para hechizos y canjes sociales (Escudo / Espejo incluidos).
/// Se muestran los registros, no un resultado automático de sus efectos IRL.
class MageSpellHistoryScreen extends StatelessWidget {
  const MageSpellHistoryScreen({super.key, required this.profileRepository});
  final ProfileRepository profileRepository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Magia y canjes de PEB')),
      body: StreamBuilder<List<Profile>>(
        stream: profileRepository.watchProfiles(),
        builder: (context, peopleSnap) {
          final names = <String, String>{
            for (final p in peopleSnap.data ?? <Profile>[]) p.id: p.name,
          };
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('mageSpellCasts')
                .orderBy('createdAt', descending: true).limit(50).snapshots(),
            builder: (context, castSnap) {
              if (castSnap.hasError) {
                return Center(child: Text('Error cargando hechizos: ${castSnap.error}'));
              }
              if (!castSnap.hasData) return const Center(child: CircularProgressIndicator());
              final casts = castSnap.data!.docs;
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance.collection('rpgConsumableUses')
                    .orderBy('usedAt', descending: true).limit(100).snapshots(),
                builder: (context, itemSnap) {
                  if (itemSnap.hasError) {
                    return Center(child: Text('Error cargando canjes: ${itemSnap.error}'));
                  }
                  if (!itemSnap.hasData) return const Center(child: CircularProgressIndicator());
                  final manualUses = itemSnap.data!.docs.where((doc) =>
                      doc.data()['effectType'] == 'manual').toList();
                  if (casts.isEmpty && manualUses.isEmpty) {
                    return const Center(child: Text('Todavía no hay lanzamientos ni canjes.'));
                  }
                  return ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Text('Hechizos lanzados', style: Theme.of(context).textTheme.titleLarge),
                      if (casts.isEmpty) const ListTile(title: Text('No hay hechizos lanzados.')),
                      for (final doc in casts)
                        _castTile(doc.data(), names),
                      const SizedBox(height: 12),
                      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
                        stream:FirebaseFirestore.instance.collection('mageCardRedemptions')
                          .orderBy('redeemedAt',descending:true).limit(50).snapshots(),
                        builder:(context, cards){
                          final docs=cards.data?.docs??[];
                          return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                            Text('Cartas IRL canjeadas',
                              style:Theme.of(context).textTheme.titleLarge),
                            for(final card in docs) ListTile(
                              leading:const Icon(Icons.style_rounded),
                              title:Text((card.data()['name']??'Carta').toString()),
                              subtitle:Text('Canjeada por ${names[card.data()['ownerId']]??card.data()['ownerId']}'),
                            ),
                          ]);
                        },
                      ),
                      const SizedBox(height:12),
                      Text('Protecciones y canjes sociales',
                          style: Theme.of(context).textTheme.titleLarge),
                      const Text('Escudo y Espejo se resuelven en persona: '
                          'el tablón no determina qué hechizo fue bloqueado o reflejado.'),
                      if (manualUses.isEmpty)
                        const ListTile(title: Text('No hay canjes sociales.')),
                      for (final doc in manualUses)
                        _useTile(doc.data(), names),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _castTile(Map<String, dynamic> data, Map<String, String> names) {
    final mageId = data['mageId'] as String? ?? '';
    final targetId = data['targetId'] as String?;
    final caster = names[mageId] ?? mageId;
    final target = targetId == null ? null :
        (names[targetId] ?? data['targetName'] as String? ?? targetId);
    final date = data['createdAt'];
    final dateText = date is Timestamp
        ? '${date.toDate().day}/${date.toDate().month}/${date.toDate().year}'
        : 'Reciente';
    return Card(child: ListTile(
      leading: const Icon(Icons.auto_awesome),
      title: Text(data['spellName'] as String? ?? 'Hechizo'),
      subtitle: Text('$caster${target == null ? '' : ' → $target'} · $dateText\n'
          '${data['result'] ?? data['description'] ?? ''}'),
      isThreeLine: true,
    ));
  }

  Widget _useTile(Map<String, dynamic> data, Map<String, String> names) {
    final userId = data['userId'] as String? ?? '';
    final date = data['usedAt'];
    final dateText = date is Timestamp
        ? '${date.toDate().day}/${date.toDate().month}/${date.toDate().year}'
        : 'Reciente';
    return Card(child: ListTile(
      leading: const Icon(Icons.shield_outlined),
      title: Text(data['itemName'] as String? ?? 'Canje social'),
      subtitle: Text('${names[userId] ?? userId} · $dateText\n'
          'Canje registrado; resolución presencial pendiente.'),
      isThreeLine: true,
    ));
  }
}
