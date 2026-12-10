import 'package:flutter/material.dart';
import '../../../data/profile_repository.dart';
import '../../../models/profile.dart';
import '../data/beer_countries.dart';
import '../data/beer_repository.dart';
import '../data/beer_search.dart';
import '../models/beer_models.dart';
import '../widgets/beer_style.dart';
import 'beer_add_screen.dart';
import 'beer_detail_screen.dart';

/// El selector de perfiles replica el de la granja, pero mantiene un estado
/// de álbum independiente. No modifica la sesión ni el perfil autenticado.
class BeerPassportScreen extends StatefulWidget {
  const BeerPassportScreen({super.key, required this.currentProfile,
    required this.profileRepository});
  final Profile currentProfile;
  final ProfileRepository profileRepository;
  @override State<BeerPassportScreen> createState() => _BeerPassportScreenState();
}

class _BeerPassportScreenState extends State<BeerPassportScreen> {
  final repo = BeerRepository();
  late final Stream<List<BeerEntry>> _beerStream;
  late final Stream<List<BeerStats>> _statsStream;
  late final Stream<List<Profile>> _profilesStream;
  final _query = TextEditingController();
  final Map<String, Stream<Set<String>>> _unlockStreams = {};
  List<Profile> _knownProfiles = [];
  String? _selectedProfileId;
  String? _country;
  int _status = 0; // 0 todas, 1 descubiertas, 2 restantes

  @override void initState() {
    super.initState();
    _selectedProfileId = widget.currentProfile.id;
    _beerStream = repo.watchCatalog();
    _statsStream = repo.watchStats();
    _profilesStream = widget.profileRepository.watchProfiles();
    _query.addListener(() => setState(() {}));
  }
  @override void dispose() { _query.dispose(); super.dispose(); }

  void _goToProfile(List<Profile> profiles,int delta) {
    if (profiles.isEmpty) return;
    final current = profiles.indexWhere((p) => p.id == _selectedProfileId);
    final next = ((current < 0 ? 0 : current) + delta + profiles.length) % profiles.length;
    setState(() { _selectedProfileId = profiles[next].id; });
  }

  Future<void> _addBeer() async {
    final id = await Navigator.push<String>(context,
      MaterialPageRoute(builder: (_) => BeerAddScreen(profileId:widget.currentProfile.id,
        repo:repo)));
    if (!mounted || id == null) return;
    try {
      final doc = await repo.catalog.doc(id).get();
      if (!mounted || !doc.exists) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => BeerDetailScreen(
        beer:BeerEntry.fromDoc(doc),viewer:widget.currentProfile,
        owner:widget.currentProfile,profiles:_knownProfiles.isEmpty? <Profile>[widget.currentProfile] : _knownProfiles,repo:repo)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('No se pudo abrir la ficha: $e')));
    }
  }

  @override Widget build(BuildContext context) => Theme(
    data:beerTheme(Theme.of(context)),
    child:Scaffold(
      appBar:AppBar(
        title:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Pasaporte Cervecero', style:TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
          Text('PEB · Colección mundial',style:TextStyle(color:BeerPalette.muted,fontSize:11)),
        ]),
        actions:[IconButton(tooltip:'Añadir cerveza al catálogo',icon:const Icon(Icons.add_circle_outline),
          onPressed:_addBeer)],
      ),
      body: StreamBuilder<List<Profile>>(
        stream:_profilesStream,
        builder:(context, profilesSnap) {
          final profiles = profilesSnap.data?.isNotEmpty == true
              ? profilesSnap.data! : <Profile>[widget.currentProfile];
          _knownProfiles = profiles;
          final index = profiles.indexWhere((p) => p.id == _selectedProfileId);
          final owner = profiles[index < 0 ? 0 : index];
          return StreamBuilder<List<BeerEntry>>(
            stream:_beerStream,
            builder:(context, beersSnap) {
              if (beersSnap.hasError) return _error('No se pudo cargar el catálogo',beersSnap.error);
              if (!beersSnap.hasData) return const Center(child:CircularProgressIndicator());
              final beers = beersSnap.data!;
              return StreamBuilder<List<BeerStats>>(
                stream:_statsStream,
                builder:(context, statsSnap) {
                  final stats = statsSnap.data ?? <BeerStats>[];
                  return StreamBuilder<Set<String>>(
                    key:ValueKey(owner.id),
                    stream:_unlockStreams.putIfAbsent(owner.id,()=>repo.watchUnlocked(owner.id)),
                    builder:(context, unlockSnap) {
                      if (unlockSnap.hasError) return _error('No se pudo leer el álbum',unlockSnap.error);
                      if (!unlockSnap.hasData) return const Center(child:CircularProgressIndicator());
                      final unlocked = unlockSnap.data!;
                      final countries = beers.map((b) => b.countryCode).toSet().toList()
                        ..sort((a,b)=>BeerCountries.name(a).compareTo(BeerCountries.name(b)));
                      final selectedCountry = countries.contains(_country) ? _country : null;
                      final scoped = beers.where((b) => selectedCountry == null || b.countryCode == selectedCountry).toList();
                      final total = scoped.length;
                      final mine = scoped.where((b)=>unlocked.contains(b.id)).length;
                      final ranking = [...profiles]..sort((a,b) {
                        int count(Profile p) => stats.where((s)=>s.profileId==p.id)
                          .fold<int>(0,(prev,s)=>s.countFor(selectedCountry)+prev);
                        final cmp = count(b).compareTo(count(a));
                        return cmp != 0 ? cmp : a.name.compareTo(b.name);
                      });
                      final rank = ranking.indexWhere((p)=>p.id==owner.id)+1;
                      final query = BeerSearch.normalize(_query.text.trim());
                      final filtered = scoped.where((beer) {
                        if (query.isNotEmpty && !BeerSearch.normalize(beer.name).contains(query)) return false;
                        final has = unlocked.contains(beer.id);
                        return _status == 0 || (_status == 1 ? has : !has);
                      }).toList();

                      return CustomScrollView(slivers:[
                        SliverToBoxAdapter(child:Padding(
                          padding:const EdgeInsets.fromLTRB(14,8,14,16),child:Column(
                            crossAxisAlignment:CrossAxisAlignment.start,children:[
                              BeerPanel(padding:const EdgeInsets.symmetric(horizontal:8,vertical:10),child:Row(children:[
                                IconButton(onPressed:()=>_goToProfile(profiles,-1),
                                  icon:const Icon(Icons.chevron_left_rounded,color:BeerPalette.gold)),
                                Expanded(child:Column(children:[
                                  Text(owner.id==widget.currentProfile.id?'TU ÁLBUM':'ÁLBUM DE',
                                    style:const TextStyle(color:BeerPalette.muted,fontSize:10,letterSpacing:1.6)),
                                  Text(owner.name,maxLines:1,overflow:TextOverflow.ellipsis,
                                    style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),
                                ])),
                                IconButton(onPressed:()=>_goToProfile(profiles,1),
                                  icon:const Icon(Icons.chevron_right_rounded,color:BeerPalette.gold)),
                              ])),
                              const SizedBox(height:12),
                              BeerPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                Row(children:[
                                  const Icon(Icons.public_rounded,color:BeerPalette.gold,size:21),
                                  const SizedBox(width:8),
                                  Expanded(child:DropdownButtonHideUnderline(child:DropdownButton<String?>(
                                    value:selectedCountry,isExpanded:true,
                                    dropdownColor:BeerPalette.surface,
                                    items:[
                                      const DropdownMenuItem<String?>(value:null,child:Text('Todo el mundo')),
                                      ...countries.map((code)=>DropdownMenuItem<String?>(
                                        value:code,child:Text('${BeerCountries.flag(code)}  ${BeerCountries.name(code)}',
                                          maxLines:1,overflow:TextOverflow.ellipsis))),
                                    ],
                                    onChanged:(v)=>setState(()=>_country=v),
                                  ))),
                                ]),
                                const SizedBox(height:10),
                                Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
                                  Expanded(child:RichText(text:TextSpan(children:[
                                    TextSpan(text:'$mine',style:const TextStyle(fontSize:25,
                                      fontWeight:FontWeight.w800,color:BeerPalette.cream)),
                                    TextSpan(text:' / $total cervezas',style:const TextStyle(
                                      fontSize:13,color:BeerPalette.muted)),
                                  ]))),
                                  Text(total==0?'0 %':'${(mine*100/total).toStringAsFixed(1)} %',
                                    style:const TextStyle(color:BeerPalette.gold,
                                      fontWeight:FontWeight.w800,fontSize:19)),
                                ]),
                                const SizedBox(height:9),
                                ClipRRect(borderRadius:BorderRadius.circular(9),
                                  child:LinearProgressIndicator(value:total==0?0:mine/total,
                                    minHeight:7,backgroundColor:BeerPalette.surface2,
                                    color:BeerPalette.gold)),
                                const SizedBox(height:12),
                                InkWell(onTap:()=>_rankingSheet(context,ranking,stats,selectedCountry,total),
                                  child:Row(children:[
                                    const Icon(Icons.emoji_events_outlined,color:BeerPalette.gold,size:18),
                                    const SizedBox(width:8),
                                    Expanded(child:Text(rank<=5?'Top $rank de PEB · ${profiles.length} jugadores':'Puesto $rank de ${profiles.length} en PEB',
                                      style:const TextStyle(fontWeight:FontWeight.w600,fontSize:12))),
                                    const Text('Ver ranking',style:TextStyle(color:BeerPalette.gold,fontSize:12)),
                                    const Icon(Icons.chevron_right,color:BeerPalette.gold,size:16),
                                  ])),
                              ])),
                              const SizedBox(height:12),
                              Row(children:[
                                Expanded(child:TextField(controller:_query,
                                  decoration:const InputDecoration(prefixIcon:Icon(Icons.search),
                                    hintText:'Buscar cerveza por nombre',isDense:true),)),
                              ]),
                              const SizedBox(height:10),
                              _StatusSwitch(value:_status,onChanged:(v)=>setState(()=>_status=v)),
                              const SizedBox(height:16),
                              Text('${filtered.length} cervezas',style:const TextStyle(
                                color:BeerPalette.muted,fontSize:12)),
                            ],
                          ),
                        )),
                        if (filtered.isEmpty) SliverToBoxAdapter(child:Padding(
                          padding:const EdgeInsets.all(28),child:Column(children:[
                            const Icon(Icons.sports_bar_outlined,color:BeerPalette.muted,size:44),
                            const SizedBox(height:10),
                            Text(beers.isEmpty?'El catálogo está vacío. Carga el catálogo inicial o añade la primera cerveza.':
                              'No hay cervezas con esta selección.',textAlign:TextAlign.center,
                              style:const TextStyle(color:BeerPalette.muted)),
                            if (beers.isEmpty) Padding(padding:const EdgeInsets.only(top:14),
                              child:beerButton('Añadir cerveza',_addBeer)),
                          ]))),
                        SliverPadding(padding:const EdgeInsets.fromLTRB(14,0,14,90),
                          sliver:SliverGrid.builder(
                            itemCount:filtered.length,
                            gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount:2,crossAxisSpacing:10,mainAxisSpacing:10,
                              childAspectRatio:.88),
                            itemBuilder:(context,i) {
                              final beer = filtered[i];
                              return _BeerTile(beer:beer,unlocked:unlocked.contains(beer.id),
                                repo:repo,onTap:()=>Navigator.push(context,
                                  MaterialPageRoute(builder:(_)=>BeerDetailScreen(
                                    beer:beer,viewer:widget.currentProfile,
                                    owner:owner,profiles:profiles,repo:repo))));
                            },
                          ),
                        ),
                      ]);
                    },
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton:FloatingActionButton.extended(
        backgroundColor:BeerPalette.gold,foregroundColor:BeerPalette.background,
        onPressed:_addBeer,icon:const Icon(Icons.add),label:const Text('Nueva cerveza')),
    ),
  );

  Widget _error(String label,Object? error) => Center(child:Padding(
    padding:const EdgeInsets.all(24),child:Text('$label\n$error',textAlign:TextAlign.center)));

  void _rankingSheet(BuildContext context,List<Profile> ranking,
    List<BeerStats> stats,String? country,int total) {
    int count(Profile p) => stats.where((s)=>s.profileId==p.id)
      .fold<int>(0,(prev,s)=>prev+s.countFor(country));
    showModalBottomSheet<void>(context:context,isScrollControlled:true,
      backgroundColor:BeerPalette.surface,showDragHandle:true,
      builder:(ctx)=>SafeArea(child:Padding(
        padding:const EdgeInsets.fromLTRB(20,0,20,26),child:Column(
          mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(country==null?'Ranking mundial':
            'Ranking de ${BeerCountries.name(country)}',style:const TextStyle(
              fontWeight:FontWeight.bold,fontSize:20)),
          const SizedBox(height:12),
          ...ranking.take(10).toList().asMap().entries.map((entry) {
            final n=entry.key, p=entry.value, qty=count(p);
            return ListTile(dense:true,contentPadding:EdgeInsets.zero,
              leading:CircleAvatar(backgroundColor:BeerPalette.surface2,
                child:Text('${n+1}',style:const TextStyle(color:BeerPalette.gold))),
              title:Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis),
              subtitle:Text('$qty cervezas'),
              trailing:Text(total==0?'0 %':'${(qty*100/total).toStringAsFixed(1)} %',
                style:const TextStyle(color:BeerPalette.gold,fontWeight:FontWeight.bold)));
          }),
        ]))));
  }
}

class _StatusSwitch extends StatelessWidget {
  const _StatusSwitch({required this.value,required this.onChanged});
  final int value; final ValueChanged<int> onChanged;
  @override Widget build(BuildContext context) => Row(children:[
    for (final (i,title) in [(0,'Todas'),(1,'Descubiertas'),(2,'Restantes')])
      Expanded(child:Padding(padding:EdgeInsets.only(right:i==2?0:5),
        child:InkWell(onTap:()=>onChanged(i),borderRadius:BorderRadius.circular(12),
          child:AnimatedContainer(duration:const Duration(milliseconds:170),
            padding:const EdgeInsets.symmetric(vertical:11,horizontal:2),
            decoration:BoxDecoration(
              color:i==value?BeerPalette.gold:BeerPalette.surface,
              borderRadius:BorderRadius.circular(12),
              border:Border.all(color:i==value?BeerPalette.gold:BeerPalette.border)),
            child:Text(title,textAlign:TextAlign.center,
              style:TextStyle(fontSize:11.5,fontWeight:FontWeight.w700,
                color:i==value?BeerPalette.background:BeerPalette.cream)))))),
  ]);
}

class _BeerTile extends StatelessWidget {
  const _BeerTile({required this.beer,required this.unlocked,
    required this.onTap,required this.repo});
  final BeerEntry beer; final bool unlocked;final VoidCallback onTap;
  final BeerRepository repo;
  @override Widget build(BuildContext context) => InkWell(onTap:onTap,
    borderRadius:BorderRadius.circular(18),
    child:Container(
      padding:const EdgeInsets.all(10),
      decoration:BoxDecoration(color:BeerPalette.surface,
        borderRadius:BorderRadius.circular(18),
        border:Border.all(color:unlocked?BeerPalette.gold.withOpacity(.4):BeerPalette.border)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(child:FutureBuilder<String?>(future:repo.resolveImage(beer.coverPath),
          builder:(context,snap)=>BeerArtwork(imageUrl:snap.data,
            height:double.infinity,iconSize:40,style:beer.style,name:beer.name))),
        const SizedBox(height:7),
        Text(beer.name,maxLines:2,overflow:TextOverflow.ellipsis,
          style:const TextStyle(fontSize:12.5,fontWeight:FontWeight.w800)),
        const SizedBox(height:3),
        Text('${BeerCountries.flag(beer.countryCode)} ${beer.brewery}',
          maxLines:1,overflow:TextOverflow.ellipsis,
          style:const TextStyle(color:BeerPalette.muted,fontSize:10)),
        const SizedBox(height:6),
        Row(children:[
          Icon(unlocked?Icons.check_circle:Icons.radio_button_unchecked,
            size:14,color:unlocked?BeerPalette.green:BeerPalette.muted),
          const SizedBox(width:5),
          Flexible(child:Text(unlocked?'Descubierta':'Pendiente',
            maxLines:1,overflow:TextOverflow.ellipsis,
            style:TextStyle(fontSize:10,fontWeight:FontWeight.w600,
              color:unlocked?BeerPalette.green:BeerPalette.muted))),
        ]),
      ]),
    ),
  );
}
