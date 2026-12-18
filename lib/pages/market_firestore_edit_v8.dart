import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/market_listing_model.dart';

Future<void> _checkAdmin() async {
  final u=FirebaseAuth.instance.currentUser;
  if(u==null || (await u.getIdTokenResult(true)).claims?['marketAdmin']!=true) throw StateError('marketAdmin yetkisi gerekli.');
}
Future<void> hideFirestoreMarket(MarketListingModel item) async {
  await _checkAdmin();
  final db=FirebaseFirestore.instance; final id=item.attrs['_docId'] as String;
  if(item.attrs['_v4']==true){final b=db.batch();b.update(db.collection('market_private_listings_v4').doc(id),{'status':'draft','updatedAt':FieldValue.serverTimestamp()});b.delete(db.collection('market_public_listings_v4').doc(id));await b.commit();}
  else {await db.collection('market_products_v2').doc(id).update({'visible':false});}
}
class MarketFirestoreEditV8 extends StatefulWidget {
  const MarketFirestoreEditV8({super.key,required this.item}); final MarketListingModel item;
  @override State<MarketFirestoreEditV8> createState()=>_EditState();
}
class _EditState extends State<MarketFirestoreEditV8>{
  final fields=<String,TextEditingController>{}; bool busy=false; String error='';
  bool get v4=>widget.item.attrs['_v4']==true;
  static const labels={'title':'Ürün adı','price':'Satış fiyatı (TL)','oldPrice':'Eski fiyat (TL)','description':'Açıklama','manufacturer':'Marka','productModel':'Model','manufacturerPartNumber':'Parça kodu','color':'Renk','size':'Ölçü','condition':'Durum','warranty':'Garanti','barcode':'Barkod','oemReferences':'OEM (satır başına bir kod)','photos':'Fotoğraf HTTPS adresleri (satır başına bir adres)','attributes':'Teknik özellikler (JSON nesnesi)'};
  @override void initState(){super.initState();final a=widget.item.attrs;for(final k in labels.keys){dynamic v=a[k];if(k=='title')v=widget.item.title;if(k=='price')v=(a['priceMinor'] is int?(a['priceMinor'] as int)/100:widget.item.price).toString();if(k=='oldPrice')v=(widget.item.oldPrice).toString();if(k=='manufacturer')v=widget.item.brand;if(k=='productModel')v=a[k]??a['model'];if(k=='photos')v=widget.item.photoUrls.join('\n');if(k=='oemReferences')v=v is List?v.join('\n'):'';if(k=='attributes')v=jsonEncode(v is Map?v:{});fields[k]=TextEditingController(text:v?.toString()??'');}}
  @override void dispose(){for(final c in fields.values)c.dispose();super.dispose();}
  String val(String k)=>fields[k]!.text.trim();
  int? money(String k){final n=double.tryParse(val(k).replaceAll(',','.'));return n==null||!n.isFinite||n<0?null:(n*100).round();}
  Future<void> save() async {setState(()=>busy=true);try{await _checkAdmin();final price=money('price');final current=widget.item.attrs['priceMinor'] is int?widget.item.attrs['priceMinor'] as int:widget.item.price*100;final old=price!=null&&price!=current?current:money('oldPrice');if(price==null||price<=0||old==null||val('title').isEmpty)throw StateError('Ürün adı ve geçerli fiyat gerekli.');final photos=val('photos').split('\n').map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();if(photos.isEmpty||photos.any((s)=>!s.startsWith('https://')))throw StateError('Geçerli fotoğraf adresi gerekli.');final db=FirebaseFirestore.instance;final id=widget.item.attrs['_docId'] as String;final attrs=jsonDecode(val('attributes'));if(attrs is! Map<String,dynamic>)throw StateError('Teknik özellikler JSON nesnesi olmalı.');if(attrs.keys.any((k)=>RegExp(r'supplier|cost|tedarik|alış|alis|profit|kâr|kar oran|sourceurl',caseSensitive:false).hasMatch(k)))throw StateError('Özel bilgiler teknik özelliklere yazılmaz.');final oem=val('oemReferences').split('\n').map((s)=>s.trim()).where((s)=>s.isNotEmpty).toList();if(v4){if(val('description').isEmpty)throw StateError('Açıklama gerekli.');final changes=<String,dynamic>{for(final k in ['title','description','manufacturer','productModel','manufacturerPartNumber','color','size','condition','warranty','barcode'])k:val(k),'priceMinor':price,'oldPriceMinor':old,'previousPriceMinor':old,'listingImageUrls':photos,'attributes':attrs,'oemReferences':oem,'updatedAt':FieldValue.serverTimestamp()};final b=db.batch();b.update(db.collection('market_private_listings_v4').doc(id),changes);b.update(db.collection('market_public_listings_v4').doc(id),changes);await b.commit();}else{if(photos.length!=1)throw StateError('Bu katalog ürünü tek fotoğraf destekler.');await db.collection('market_products_v2').doc(id).update({'name':val('title'),'price':price/100,'previousPriceMinor':price!=current?current:(widget.item.attrs['previousPriceMinor']??0),'description':val('description'),'brand':val('manufacturer'),'model':val('productModel'),'imageUrl':photos.first});}if(mounted)Navigator.pop(context,widget.item.copyWith(title:val('title'),price:price~/100,oldPrice:old~/100,brand:val('manufacturer'),photoUrls:photos,attrs:{...widget.item.attrs,'priceMinor':price,'previousPriceMinor':old,'description':val('description'),'productModel':val('productModel'),'manufacturerPartNumber':val('manufacturerPartNumber'),'color':val('color'),'size':val('size'),'warranty':val('warranty'),'barcode':val('barcode'),'attributes':attrs,'oemReferences':oem}));}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>busy=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('İlanı düzenle')),body:ListView(padding:const EdgeInsets.all(16),children:[for(final e in labels.entries)if(v4||['title','price','description','manufacturer','productModel','photos'].contains(e.key))Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:fields[e.key],enabled:!busy,maxLines:['description','photos','attributes','oemReferences'].contains(e.key)?4:1,decoration:InputDecoration(labelText:e.value,border:const OutlineInputBorder()))),const Text('Yalnızca kullanım izni olan gerçek ürün fotoğraflarını kullanın. Araç uyumu doğrulaması yönetim uygulamasında yapılır.'),FilledButton(onPressed:busy?null:save,child:const Text('Kaydet')),if(busy)const LinearProgressIndicator(),Text(error)]));
}
