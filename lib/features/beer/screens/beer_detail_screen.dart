import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../models/profile.dart';
import '../data/beer_countries.dart';
import '../data/beer_repository.dart';
import '../models/beer_models.dart';
import '../widgets/beer_style.dart';
import '../widgets/beer_photo_source_sheet.dart';
import 'beer_tasting_form_screen.dart';

class BeerDetailScreen extends StatefulWidget {
  const BeerDetailScreen({super.key,required this.beer,required this.viewer,
    required this.owner,required this.profiles,required this.repo});
  final BeerEntry beer;
  final Profile viewer;
  final Profile owner;
  final List<Profile> profiles;
  final BeerRepository repo;
  @override State<BeerDetailScreen> createState()=>_BeerDetailScreenState();
}
class _BeerDetailScreenState extends State<BeerDetailScreen> {
  bool opinionsExpanded=false;
  bool uploadingCover=false;
  String? _newCoverPath;
  late final Stream<List<BeerTasting>> tastingsStream;
  late final Stream<List<BeerReview>> reviewsStream;
  @override void initState(){
    super.initState();
    tastingsStream=widget.repo.watchTastings(widget.owner.id,widget.beer.id);
    reviewsStream=widget.repo.watchReviews(widget.beer.id);
  }
  bool get own=>widget.viewer.id==widget.owner.id;

  Future<void> openForm([BeerTasting? t]) async {
    await Navigator.push<bool>(context,MaterialPageRoute(
      builder:(_)=>BeerTastingFormScreen(
        repo:widget.repo,profileId:widget.viewer.id,
        beer:widget.beer,existing:t)));
  }
  Future<void> removeTasting(BeerTasting t) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Eliminar degustación'),
      content:const Text('Si es tu única degustación, esta cerveza dejará de contar como descubierta.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Eliminar'))]));
    if(ok!=true)return;
    try { await widget.repo.deleteTasting(profileId:widget.viewer.id,tastingId:t.id); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Error: $e')));}
  }
  Future<void> addCover() async {
    if (uploadingCover) return;
    final source = await showBeerPhotoSourceSheet(context);
    if (!mounted || source == null) return;

    XFile? x;
    try {
      x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo añadir la fotografía: $e')),
      );
      return;
    }
    if (x == null || !mounted) return;
    setState(() => uploadingCover = true);
    try {
      final path=await widget.repo.uploadCatalogCover(widget.viewer.id,widget.beer.id,x);
      if(mounted)setState(()=>_newCoverPath=path);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Foto de catálogo añadida. Aparecerá al actualizar la ficha.')));
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Error: $e')));}
    finally {if(mounted)setState(()=>uploadingCover=false);}
  }

  String nameFor(String id){
    for(final p in widget.profiles){if(p.id==id)return p.name;}
    return 'Miembro de PEB';
  }

  @override Widget build(BuildContext context)=>Theme(data:beerTheme(Theme.of(context)),
    child:Scaffold(
      appBar:AppBar(title:const Text('Ficha cervecera')),
      body:SafeArea(child:StreamBuilder<List<BeerTasting>>(
        stream:tastingsStream,builder:(context,snap){
          if(snap.hasError)return Center(child:Text('Error al leer degustaciones: ${snap.error}'));
          if(!snap.hasData)return const Center(child:CircularProgressIndicator());
          final list=snap.data!;
          final userAvg=list.isEmpty?null:
            list.map((e)=>e.rating).reduce((a,b)=>a+b)/list.length;
          return StreamBuilder<List<BeerReview>>(stream:reviewsStream,
            builder:(context,reviewsSnap){
              final reviews=reviewsSnap.data??<BeerReview>[];
              final groupAvg=reviews.isEmpty?null:
                reviews.map((e)=>e.rating).reduce((a,b)=>a+b)/reviews.length;
              return ListView(padding:const EdgeInsets.fromLTRB(16,6,16,44),children:[
                BeerPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  FutureBuilder<String?>(future:widget.repo.resolveImage(_newCoverPath??widget.beer.coverPath),
                    builder:(context,s)=>BeerArtwork(imageUrl:s.data,height:168,iconSize:65,style:widget.beer.style,name:widget.beer.name)),
                  const SizedBox(height:14),
                  Text(widget.beer.name,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:23)),
                  const SizedBox(height:4),
                  Text(widget.beer.brewery,style:const TextStyle(color:BeerPalette.muted)),
                  const SizedBox(height:12),
                  Wrap(spacing:8,runSpacing:8,children:[
                    _InfoTag('${BeerCountries.flag(widget.beer.countryCode)} ${BeerCountries.name(widget.beer.countryCode)}'),
                    if(widget.beer.style?.isNotEmpty==true)_InfoTag(widget.beer.style!),
                    if(widget.beer.abv!=null)_InfoTag('${widget.beer.abv!.toStringAsFixed(1)} % vol.'),
                  ]),
                  if((_newCoverPath??widget.beer.coverPath)==null)Padding(
                    padding:const EdgeInsets.only(top:10),
                    child:TextButton.icon(onPressed:uploadingCover?null:addCover,
                      icon:const Icon(Icons.add_photo_alternate_outlined,size:19),
                      label:Text(uploadingCover?'Subiendo...':'Aportar foto de la cerveza'))),
                ])),
                const SizedBox(height:14),
                Row(children:[
                  Expanded(child:BeerPanel(child:_ScoreInfo(
                    label:own?'Tu valoración':'Nota de ${widget.owner.name}',
                    score:userAvg,count:list.length))),
                  const SizedBox(width:10),
                  Expanded(child:BeerPanel(child:_ScoreInfo(label:'Media de PEB',
                    score:groupAvg,count:reviews.length,people:true))),
                ]),
                const SizedBox(height:14),
                BeerPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  InkWell(onTap:()=>setState(()=>opinionsExpanded=!opinionsExpanded),
                    borderRadius:BorderRadius.circular(12),child:Row(children:[
                      const Icon(Icons.groups_outlined,color:BeerPalette.gold),
                      const SizedBox(width:10),
                      const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                        Text('Opiniones de PEB',style:TextStyle(fontWeight:FontWeight.w700)),
                        Text('Consultar notas del resto',style:TextStyle(fontSize:11,color:BeerPalette.muted)),
                      ])),
                      Icon(opinionsExpanded?Icons.expand_less:Icons.expand_more,color:BeerPalette.gold),
                    ])),
                  if(opinionsExpanded)...[
                    const Divider(height:22,color:BeerPalette.border),
                    if(reviews.isEmpty)const Text('Todavía no hay valoraciones.',
                      style:TextStyle(color:BeerPalette.muted)),
                    ...reviews.map((r)=>ListTile(
                      contentPadding:EdgeInsets.zero,dense:true,
                      title:Text(nameFor(r.profileId),maxLines:1,overflow:TextOverflow.ellipsis),
                      subtitle:Text('${r.tastingCount} degustaciones',
                        style:const TextStyle(color:BeerPalette.muted,fontSize:11)),
                      trailing:Text('${r.rating.toStringAsFixed(1)}/10',
                        style:const TextStyle(color:BeerPalette.gold,fontWeight:FontWeight.bold)),
                      onTap:(){
                        final matches=widget.profiles.where((p)=>p.id==r.profileId);
                        if(matches.isEmpty)return;
                        Navigator.pushReplacement(context,MaterialPageRoute(
                          builder:(_)=>BeerDetailScreen(beer:widget.beer,
                            viewer:widget.viewer,owner:matches.first,
                            profiles:widget.profiles,repo:widget.repo)));
                      },
                    )),
                  ],
                ])),
                const SizedBox(height:20),
                Row(children:[
                  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    const Text('Historial de degustaciones',
                      style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
                    Text(own?'Tus experiencias':'Experiencias de ${widget.owner.name}',
                      style:const TextStyle(color:BeerPalette.muted,fontSize:12)),
                  ])),
                  if(own)IconButton.filledTonal(
                    tooltip:'Nueva degustación',onPressed:()=>openForm(),
                    icon:const Icon(Icons.add)),
                ]),
                const SizedBox(height:12),
                if(list.isEmpty)BeerPanel(child:Column(children:[
                  const Icon(Icons.lock_outline,size:32,color:BeerPalette.muted),
                  const SizedBox(height:8),
                  Text(own?'Aún no has probado esta cerveza':'Este usuario aún no la ha descubierto',
                    textAlign:TextAlign.center),
                  if(own)Padding(padding:const EdgeInsets.only(top:12),
                    child:beerButton('Registrar primera degustación',()=>openForm())),
                ])),
                ...list.map((t)=>Padding(padding:const EdgeInsets.only(bottom:10),
                  child:_TastingCard(tasting:t,profileId:widget.owner.id,
                    repo:widget.repo,editable:own,onEdit:()=>openForm(t),
                    onDelete:()=>removeTasting(t)))),
                if(own&&list.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),
                  child:beerButton('Añadir otra degustación',()=>openForm())),
              ]);
            });
        })),
    ));
}

class _InfoTag extends StatelessWidget {
  const _InfoTag(this.label);final String label;
  @override Widget build(BuildContext context)=>Container(
    padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),
    decoration:BoxDecoration(color:BeerPalette.surface2,
      borderRadius:BorderRadius.circular(9)),
    child:Text(label,style:const TextStyle(fontSize:11,color:BeerPalette.cream)));
}
class _ScoreInfo extends StatelessWidget {
  const _ScoreInfo({required this.label,required this.score,
    required this.count,this.people=false});
  final String label;final double? score;final int count;final bool people;
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,maxLines:1,overflow:TextOverflow.ellipsis,
      style:const TextStyle(color:BeerPalette.muted,fontSize:11)),
    const SizedBox(height:8),
    Text(score==null?'—':score!.toStringAsFixed(1),
      style:const TextStyle(color:BeerPalette.gold,fontSize:29,fontWeight:FontWeight.w800)),
    const SizedBox(height:3),
    Text(people?'$count usuarios':'$count degustaciones',
      style:const TextStyle(color:BeerPalette.muted,fontSize:10)),
  ]);
}
class _TastingCard extends StatelessWidget {
  const _TastingCard({required this.tasting,required this.profileId,required this.repo,
    required this.editable,required this.onEdit,required this.onDelete});
  final BeerTasting tasting;final String profileId;final BeerRepository repo;
  final bool editable;final VoidCallback onEdit;final VoidCallback onDelete;
  @override Widget build(BuildContext context)=>BeerPanel(child:Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Expanded(child:Text(tasting.dateKey,style:const TextStyle(fontWeight:FontWeight.w700))),
        Text('${tasting.rating.toStringAsFixed(1)}/10',
          style:const TextStyle(color:BeerPalette.gold,fontWeight:FontWeight.w800)),
        if(editable)PopupMenuButton<String>(tooltip:'Editar degustación',
          onSelected:(action) { if (action=='edit') { onEdit(); } else { onDelete(); } },
          itemBuilder:(_)=>const [
            PopupMenuItem(value:'edit',child:Text('Editar')),
            PopupMenuItem(value:'delete',child:Text('Eliminar')),
          ]),
      ]),
      if(tasting.place.isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),
        child:Row(children:[const Icon(Icons.place_outlined,size:15,color:BeerPalette.muted),
          const SizedBox(width:5),Expanded(child:Text(tasting.place,
            style:const TextStyle(fontSize:12,color:BeerPalette.muted)))])),
      if(tasting.comment.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),
        child:Text(tasting.comment)),
      if(tasting.photoExt!=null)Padding(padding:const EdgeInsets.only(top:12),
        child:FutureBuilder<String?>(future:repo.resolveImage(tasting.photoPath(profileId)),
          builder:(context,snap)=>BeerArtwork(imageUrl:snap.data,height:160,iconSize:28))),
    ],
  ));
}
