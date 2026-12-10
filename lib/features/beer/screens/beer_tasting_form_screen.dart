import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/beer_repository.dart';
import '../models/beer_models.dart';
import '../widgets/beer_style.dart';
import '../widgets/beer_photo_source_sheet.dart';

class BeerTastingFormScreen extends StatefulWidget {
  const BeerTastingFormScreen({super.key,required this.repo,
    required this.profileId,required this.beer, this.existing});
  final BeerRepository repo;
  final String profileId;
  final BeerEntry beer;
  final BeerTasting? existing;
  @override State<BeerTastingFormScreen> createState()=>_BeerTastingFormScreenState();
}

class _BeerTastingFormScreenState extends State<BeerTastingFormScreen> {
  final placeCtrl=TextEditingController(),noteCtrl=TextEditingController();
  double rating=7.5;
  DateTime date=DateTime.now();
  XFile? image;
  bool saving=false;
  String get dateKey => '${date.year.toString().padLeft(4,'0')}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';

  @override void initState() {
    super.initState();
    final old=widget.existing;
    if(old!=null){
      rating=old.rating;placeCtrl.text=old.place;noteCtrl.text=old.comment;
      date=DateTime.tryParse(old.dateKey)??DateTime.now();
    }
  }
  @override void dispose(){placeCtrl.dispose();noteCtrl.dispose();super.dispose();}

  Future<void> choosePhoto() async {
    if (saving) return;
    final source = await showBeerPhotoSourceSheet(context);
    if (!mounted || source == null) return;
    try {
      final value = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (mounted && value != null) {
        setState(() => image = value);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo añadir la fotografía: $e')),
      );
    }
  }

  Future<void> save() async {
    if(saving)return;
    setState(()=>saving=true);
    try {
      final tastingId=widget.existing?.id ?? widget.repo.tastingRef(widget.profileId).doc().id;
      String? ext=widget.existing?.photoExt;
      if(image!=null){ext=await widget.repo.uploadTastingPhoto(widget.profileId,tastingId,image!);}
      await widget.repo.saveTasting(profileId:widget.profileId,
        tastingId:tastingId,beerId:widget.beer.id,rating:rating,
        dateKey:dateKey,place:placeCtrl.text,comment:noteCtrl.text,photoExt:ext);
      if(!mounted)return;
      Navigator.pop(context,true);
    }catch(e){
      if(!mounted)return;
      final msg=e is FirebaseFunctionsException?e.message:e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text('No se pudo guardar: ${msg??e}')));
    }finally{if(mounted)setState(()=>saving=false);}
  }

  @override Widget build(BuildContext context)=>Theme(data:beerTheme(Theme.of(context)),
    child:Scaffold(
      appBar:AppBar(title:Text(widget.existing==null?'Nueva degustación':'Editar degustación')),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
        Text(widget.beer.name,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:20)),
        Text(widget.beer.brewery,style:const TextStyle(color:BeerPalette.muted)),
        const SizedBox(height:20),
        BeerPanel(child:Column(children:[
          Row(children:[const Expanded(child:Text('Tu nota',style:TextStyle(fontSize:16,fontWeight:FontWeight.bold))),
            Text('${rating.toStringAsFixed(1)} / 10',style:const TextStyle(
              fontWeight:FontWeight.bold,color:BeerPalette.gold,fontSize:22))]),
          Slider(value:rating,min:0,max:10,divisions:20,label:rating.toStringAsFixed(1),
            activeColor:BeerPalette.gold,onChanged:(v)=>setState(()=>rating=v)),
        ])),
        const SizedBox(height:14),
        BeerPanel(child:InkWell(onTap:()async{
          final chosen=await showDatePicker(context:context,initialDate:date,
            locale:const Locale('es', 'ES'),
            firstDate:DateTime(1950),lastDate:DateTime.now());
          if(chosen!=null)setState(()=>date=chosen);
        },child:Row(children:[
          const Icon(Icons.calendar_today_outlined,color:BeerPalette.gold,size:20),
          const SizedBox(width:12),
          Expanded(child:Text('Fecha: ${date.day}/${date.month}/${date.year}')),
          const Icon(Icons.chevron_right),
        ]))),
        const SizedBox(height:14),
        TextField(controller:placeCtrl,maxLength:120,
          decoration:const InputDecoration(labelText:'Lugar (opcional)',
            prefixIcon:Icon(Icons.place_outlined),hintText:'Bar, ciudad, viaje...')),
        const SizedBox(height:4),
        TextField(controller:noteCtrl,maxLength:1000,maxLines:4,
          decoration:const InputDecoration(labelText:'Comentario (opcional)',
            hintText:'¿Qué te ha parecido?')),
        const SizedBox(height:10),
        BeerPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Foto personal (opcional)',style:TextStyle(fontWeight:FontWeight.bold)),
          const SizedBox(height:9),
          Row(children:[
            const Icon(Icons.photo_camera_outlined,color:BeerPalette.gold),
            const SizedBox(width:10),
            Expanded(child:Text(image?.name ??
              (widget.existing?.photoExt!=null?'Se conservará la foto anterior':'Sin foto'),
              maxLines:2,overflow:TextOverflow.ellipsis,
              style:const TextStyle(color:BeerPalette.muted,fontSize:12))),
            TextButton(onPressed:saving?null:choosePhoto,child:const Text('Añadir foto')),
            if(image!=null)IconButton(icon:const Icon(Icons.close),
              onPressed:()=>setState(()=>image=null)),
          ]),
        ])),
        const SizedBox(height:10),
        const Text('Se guarda en tu historial y cuenta como descubrimiento solo la primera vez.',
          textAlign:TextAlign.center,style:TextStyle(fontSize:12,color:BeerPalette.muted)),
        const SizedBox(height:18),
        SizedBox(width:double.infinity,child:beerButton(
          saving?'Guardando...':'Guardar degustación',saving?null:save,icon:Icons.check_circle_outline)),
      ])),
    ));
}
