import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _s(dynamic v) => (v ?? '').toString().trim();
String _key(dynamic v) => _s(v).toLowerCase().replaceAll('ı','i').replaceAll('İ','i').replaceAll(RegExp(r'\s+'),' ');
List<Map<String,dynamic>> verifiedFits(dynamic raw) => raw is List ? raw.whereType<Map>().map((f)=>Map<String,dynamic>.from(f)).where((f)=>f['verified']==true && _s(f['make']).isNotEmpty && _s(f['model']).isNotEmpty && f['yearFrom'] is int && f['yearTo'] is int && (f['yearFrom'] as int)<=(f['yearTo'] as int)).toList() : [];
class GarageVehicle {
  const GarageVehicle(this.make,this.model,this.year,this.body,this.engine);
  final String make,model,body,engine;
  final int year;
  String get label => '$make $model • $year • $body • $engine';
  Map<String,dynamic> toJson()=>{'make':make,'model':model,'year':year,'body':body,'engine':engine};
  bool matches(dynamic raw)=>verifiedFits(raw).any((f)=>_key(f['make'])==_key(make)&&_key(f['model'])==_key(model)&&(f['yearFrom'] as int)<=year&&(f['yearTo'] as int)>=year&&_s(f['body']).isNotEmpty&&_s(f['engineCode']).isNotEmpty&&_key(f['body'])==_key(body)&&_key(f['engineCode'])==_key(engine));
  static Future<GarageVehicle?> load() async {try{final p=await SharedPreferences.getInstance();final raw=p.getString('market_garage_v9');if(raw==null)return null;final d=jsonDecode(raw) as Map;return GarageVehicle(d['make'] as String,d['model'] as String,d['year'] as int,d['body'] as String,d['engine'] as String);}catch(_){return null;}}
  static Future<void> save(GarageVehicle? v) async {final p=await SharedPreferences.getInstance();if(v==null){await p.remove('market_garage_v9');}else{await p.setString('market_garage_v9',jsonEncode(v.toJson()));}}
}
class GaragePicker extends StatefulWidget {
 const GaragePicker({super.key,required this.fits,this.current});
 final List<Map<String,dynamic>> fits;
 final GarageVehicle? current;
 @override State<GaragePicker> createState()=>_GaragePickerState();
}
class _GaragePickerState extends State<GaragePicker>{
 String make='',model='',body='',engine=''; int? year;
 @override void initState(){super.initState();final v=widget.current;if(v!=null){make=v.make;model=v.model;year=v.year;body=v.body;engine=v.engine;}}
 Widget pick(String label,String value,Iterable<String> values,ValueChanged<String> change){final opts=values.where((x)=>x.isNotEmpty).toSet().toList()..sort();return DropdownButtonFormField<String>(isExpanded:true,value:opts.contains(value)?value:null,decoration:InputDecoration(labelText:label),items:opts.map((x)=>DropdownMenuItem(value:x,child:Text(x,overflow:TextOverflow.ellipsis))).toList(),onChanged:opts.isEmpty?null:(x){if(x!=null)setState(()=>change(x));});}
 @override Widget build(BuildContext context){final rows=widget.fits.where((f)=>_s(f['body']).isNotEmpty&&_s(f['engineCode']).isNotEmpty).toList();final a=rows.where((f)=>_s(f['make'])==make);final b=a.where((f)=>_s(f['model'])==model);final years=<String>{for(final f in b)for(int y=(f['yearFrom'] as int).clamp(1900,2100).toInt();y<=(f['yearTo'] as int).clamp(1900,2100).toInt();y++)y.toString()};final c=b.where((f)=>year!=null&&(f['yearFrom'] as int)<=year!&&(f['yearTo'] as int)>=year!);final d=c.where((f)=>_s(f['body'])==body);final valid=d.any((f)=>_s(f['engineCode'])==engine&&engine.isNotEmpty);return Scaffold(appBar:AppBar(title:const Text('Garajım • Araç seç')),body:ListView(padding:const EdgeInsets.all(16),children:[const Text('Seçenekler yayınlanmış, doğrulanmış araç kayıtlarından gelir. Eksik kayıtlar uyumlu sayılmaz.'),if(rows.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('Henüz motor ve kasa bilgisi tam olan doğrulanmış ilan yok.')),pick('Marka',make,rows.map((f)=>_s(f['make'])),(v){make=v;model='';year=null;body='';engine='';}),pick('Model / nesil',model,a.map((f)=>_s(f['model'])),(v){model=v;year=null;body='';engine='';}),pick('Model yılı',year?.toString()??'',years,(v){year=int.tryParse(v);body='';engine='';}),pick('Kasa / versiyon',body,c.map((f)=>_s(f['body'])),(v){body=v;engine='';}),pick('Motor kodu',engine,d.map((f)=>_s(f['engineCode'])),(v){engine=v;}),const SizedBox(height:20),FilledButton(onPressed:valid?()=>Navigator.pop(context,GarageVehicle(make,model,year!,body,engine)):null,child:const Text('Aracımı kaydet')),const SizedBox(height:12),const Text('Sipariş öncesi OEM ve şasi üzerinden son kontrol gereklidir.') ]));}
}
