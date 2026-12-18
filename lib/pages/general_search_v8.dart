import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/ilan_model.dart';
import '../models/engelsiz_is_model.dart';
import '../models/ustam_model.dart';
import 'market_page.dart';
import 'market_customer_v4.dart';
import 'can_dostum_detay_page.dart';
import 'esya_ilan_detay_page.dart';
import 'engelsiz_is_detay_page.dart';
import 'ustam_detay_page.dart';
class GeneralSearchV8 extends StatefulWidget{
 const GeneralSearchV8({super.key,required this.query});final String query;
 @override State<GeneralSearchV8> createState()=>_SearchState();
}
class _SearchState extends State<GeneralSearchV8>{
 late final Future<List<Widget>> results=load();
 Future<List<Widget>> load() async{
 final rows=<Widget>[];final errors=<String>[];
 for(final path in ['esya_paylas/items','can_dostum/items','engelsiz_is/listings','ustam/items']){
 try{final raw=(await FirebaseDatabase.instance.ref(path).get()).value;if(raw is! Map)continue;
 for(final e in raw.entries){if(e.value is! Map)continue;final m=Map<dynamic,dynamic>.from(e.value as Map);if((m['status']??'active')!='active')continue;final id=e.key.toString();final code=path.startsWith('esya')?'UAV-$id':path.startsWith('can')?'CD-$id':path.startsWith('engelsiz')?'EI-$id':'UST-$id';final title=(m['title']??'').toString();if(!marketMatches('$title ${m['category']??''} ${m['job']??''} ${m['desc']??''} $code ${m['ilanCode']??''}',widget.query))continue;
 final Widget page;final String group;
 if(path.startsWith('esya')){page=EsyaIlanDetayPage(ilan:IlanModel.fromMap(id,m));group='Ücretsiz Al & Ver';}else if(path.startsWith('can')){page=CanDostumDetayPage(ilan:IlanModel.fromMap(id,m));group='Can Dostum';}else if(path.startsWith('engelsiz')){page=EngelsizIsDetayPage(item:EngelsizIsModel.fromMap(id,m));group='Engelsiz İş';}else{page=UstamDetayPage(ustam:UstamModel.fromMap(id,m));group='Ustam';}
 rows.add(ListTile(title:Text(title),subtitle:Text(group),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>page))));}
 }catch(_){errors.add(path);}}
 if(errors.isNotEmpty)rows.add(const ListTile(title:Text('Bazı bölümlerin sonuçları yüklenemedi.')));return rows;
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('Ara: ${widget.query}')),body:ListView(children:[ListTile(leading:const Icon(Icons.shopping_cart_outlined),title:Text('Market: ${widget.query}'),subtitle:const Text('Eşleşen ürünleri ve ilanları göster'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>MarketPage(initialSearch:widget.query)))),const Divider(),FutureBuilder<List<Widget>>(future:results,builder:(c,s)=>s.hasError?const Text('Arama tamamlanamadı.'):!s.hasData?const Center(child:CircularProgressIndicator()):s.data!.isEmpty?const ListTile(title:Text('Diğer bölümlerde eşleşen ilan yok.')):Column(children:s.data!))]));
}
