import 'market_presentation_v11.dart';
import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'market_cart.dart';
import '../models/market_listing_model.dart';

int marketMinor(MarketListingModel item) => item.attrs['priceMinor'] is int && (item.attrs['_v4']==true || item.attrs['_live']==true) ? item.attrs['priceMinor'] as int : item.price*100;
String marketTl(int minor) => '${(minor/100).toStringAsFixed(2).replaceAll('.', ',')} TL';
class MarketSingleCartPage extends StatefulWidget {
  const MarketSingleCartPage({super.key});
  @override State<MarketSingleCartPage> createState()=>_State();
}
class _State extends State<MarketSingleCartPage> {
  bool busy=false;
  bool canVerify(CartLine l)=>l.item.attrs['_live']==true && !marketOnRequest(l.item) && l.qty==l.qty.round() && marketPriceReady(l.item);
  Future<void> verify() async {
    final lines=MarketCart.lines.where(canVerify).toList();
    if(lines.isEmpty)return;
    final cities=lines.map((l)=>l.item.attrs['_orderCity']).toSet();
    if(cities.length!=1){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Farklı şehirlerdeki ürünleri ayrı ayrı teyit edin.')));return;}
    setState(()=>busy=true);
    try {
      final u=FirebaseAuth.instance.currentUser;
      if(u==null)throw StateError('Önce giriş yapın.');
      await u.getIdToken(true);
      final r=await FirebaseFunctions.instance.httpsCallable('marketPreviewOrder').call({'city':cities.first,'items':[for(final l in lines){'id':l.item.attrs['_docId'],'variantId':l.item.attrs['_variantId'],'qty':l.qty.toInt()}]});
      final total=(r.data as Map)['totalKurus'] as num;
      if(mounted) await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('Teyit edilen ürünler'),content:Text('Toplam: ${marketTl(total.round())}\nDiğer ürünler için tedarik teyidi gerekli. Ödeme kapalı.'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Tamam'))]));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Teyit yapılamadı: $e')));}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){final lines=MarketCart.lines;final total=lines.fold<int>(0,(s,l)=>s+marketLineMinor(l.item,l.qty));return Scaffold(appBar:AppBar(title:const Text('Sepetim'),actions:[IconButton(onPressed:busy?null:()=>setState(MarketCart.clear),icon:const Icon(Icons.delete_outline))]),body:lines.isEmpty?const Center(child:Text('Sepetiniz boş')):Column(children:[Expanded(child:ListView(children:[for(final l in lines) Card(child:ListTile(title:Text(l.item.title),subtitle:Text('${marketTl(marketMinor(l.item))} × ${marketQty(l.qty)}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:busy?null:()=>setState(()=>MarketCart.setQty(l.item.id,l.qty-marketStep(l.item)<1?0:l.qty-marketStep(l.item))),icon:const Icon(Icons.remove)),Text('${marketQty(l.qty)}'),IconButton(onPressed:busy || (marketProduce(l.item) && l.qty+marketStep(l.item)>marketAvailable(l.item,includeCart:true))?null:()=>setState(()=>MarketCart.setQty(l.item.id,l.qty+marketStep(l.item))),icon:const Icon(Icons.add))])))])),Padding(padding:const EdgeInsets.all(16),child:Column(children:[Text('Tahmini toplam: ${marketTl(total)}'),const Text('Fiyat ve tedarik teyidi gerekir. Ödeme henüz açık değil.'),if(lines.any((l)=>marketOnRequest(l.item)||l.qty!=l.qty.round())) const Text('Sipariş üzerine ve kesirli miktarlar için tedarik teyidi gerekli.'),if(lines.any(canVerify)) FilledButton(onPressed:busy?null:verify,child:const Text('Uygun ürünlerin fiyatını teyit et'))]))]));}
}
