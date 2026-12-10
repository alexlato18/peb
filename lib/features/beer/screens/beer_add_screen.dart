import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import '../data/beer_countries.dart';
import '../data/beer_repository.dart';
import '../widgets/beer_style.dart';

class BeerAddScreen extends StatefulWidget {
  const BeerAddScreen({super.key,required this.profileId,required this.repo});
  final String profileId;
  final BeerRepository repo;
  @override State<BeerAddScreen> createState()=>_BeerAddScreenState();
}
class _BeerAddScreenState extends State<BeerAddScreen> {
  final formKey=GlobalKey<FormState>();
  final nameCtrl=TextEditingController();
  final breweryCtrl=TextEditingController();
  final styleCtrl=TextEditingController();
  final abvCtrl=TextEditingController();
  String country='ES';
  bool saving=false;
  @override void dispose(){nameCtrl.dispose();breweryCtrl.dispose();styleCtrl.dispose();abvCtrl.dispose();super.dispose();}

  Future<void> save() async {
    if (!formKey.currentState!.validate() || saving) return;
    final av = abvCtrl.text.trim().replaceAll(',','.');
    final abv=av.isEmpty?null:double.tryParse(av);
    if (av.isNotEmpty && (abv==null || abv < 0 || abv > 80)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Graduación inválida.')));
      return;
    }
    setState(()=>saving=true);
    try {
      final id=await widget.repo.createBeer(profileId:widget.profileId,
        name:nameCtrl.text,brewery:breweryCtrl.text,countryCode:country,
        style:styleCtrl.text.isEmpty?null:styleCtrl.text,abv:abv);
      if (!mounted)return;
      Navigator.pop(context,id);
    } catch (e) {
      if (!mounted)return;
      final msg=e is FirebaseFunctionsException?e.message:e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(msg??'No se pudo añadir la cerveza')));
    } finally {if(mounted)setState(()=>saving=false);}
  }

  @override Widget build(BuildContext context)=>Theme(
    data:beerTheme(Theme.of(context)),
    child:Scaffold(
      appBar:AppBar(title:const Text('Nueva cerveza')),
      body:SafeArea(child:Form(key:formKey,child:ListView(
        padding:const EdgeInsets.all(18),children:[
          const Icon(Icons.add_circle_outline,color:BeerPalette.gold,size:46),
          const SizedBox(height:12),
          const Text('Amplía el álbum de todos',textAlign:TextAlign.center,
            style:TextStyle(fontSize:21,fontWeight:FontWeight.w800)),
          const SizedBox(height:8),
          const Text('Primero busca si ya existe. Al añadirla aparecerá como pendiente en los álbumes del resto de PEB.',
            textAlign:TextAlign.center,style:TextStyle(color:BeerPalette.muted,fontSize:13)),
          const SizedBox(height:24),
          TextFormField(controller:nameCtrl,textCapitalization:TextCapitalization.words,
            maxLength:100,decoration:const InputDecoration(labelText:'Nombre de la cerveza *'),
            validator:(v)=>(v?.trim().length??0)<2?'Escribe al menos 2 caracteres':null),
          const SizedBox(height:6),
          TextFormField(controller:breweryCtrl,maxLength:100,
            textCapitalization:TextCapitalization.words,
            decoration:const InputDecoration(labelText:'Fabricante / cervecería *'),
            validator:(v)=>(v?.trim().length??0)<2?'Indica la cervecería':null),
          const SizedBox(height:6),
          DropdownButtonFormField<String>(value:country,isExpanded:true,
            dropdownColor:BeerPalette.surface2,
            decoration:const InputDecoration(labelText:'País de origen *'),
            items:BeerCountries.sortedCodes.map((code)=>DropdownMenuItem(
              value:code,child:Text('${BeerCountries.flag(code)} ${BeerCountries.name(code)}',
                maxLines:1,overflow:TextOverflow.ellipsis))).toList(),
            onChanged:(v)=>setState(()=>country=v??'ES')),
          const SizedBox(height:18),
          TextFormField(controller:styleCtrl,maxLength:60,
            decoration:const InputDecoration(labelText:'Estilo (opcional)',hintText:'Lager, IPA, stout...')),
          const SizedBox(height:6),
          TextFormField(controller:abvCtrl,keyboardType:const TextInputType.numberWithOptions(decimal:true),
            decoration:const InputDecoration(labelText:'Alcohol % (opcional)',hintText:'5,2')),
          const SizedBox(height:18),
          BeerPanel(child:Row(children:[
            const Icon(Icons.info_outline,color:BeerPalette.gold),
            const SizedBox(width:12),
            const Expanded(child:Text('No se duplicará una cerveza con el mismo nombre, fabricante y país. Después podrás registrar tu degustación.',
              style:TextStyle(fontSize:12,color:BeerPalette.muted))),
          ])),
          const SizedBox(height:20),
          SizedBox(width:double.infinity,child:beerButton(saving?'Guardando...':'Añadir al catálogo',saving?null:save)),
        ],
      ))),
    ),
  );
}
