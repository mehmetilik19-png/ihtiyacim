import 'package:flutter/material.dart';
import '../models/market_listing_model.dart';
import 'market_single_cart.dart';
import 'market_cart.dart';
bool marketProduce(MarketListingModel x)=>['Sebze','Meyve'].contains(x.attrs['category']??x.categoryMain);
String marketUnit(MarketListingModel x)=>x.attrs['unit']=='adet'?'adet':'kg';
String marketUnitSuffix(MarketListingModel x)=>marketProduce(x)?'/${marketUnit(x)}':'';
int marketPrevious(MarketListingModel x){final a=x.attrs;final m=a['previousPriceMinor']??a['oldPriceMinor'];if(m is num&&m>0)return m.round();final v=a['oldPrice']??a['old_price']??a['eskiFiyat']??a['listPrice'];return x.oldPrice>0?x.oldPrice*100:v is num?v.round()*100:0;}
bool marketOnRequest(MarketListingModel x) => x.attrs['supplyMode']=='on_request' || (marketProduce(x) && x.attrs['_live']==true && x.attrs['supplyMode']!='in_stock');
bool marketPriceReady(MarketListingModel x) => marketMinor(x)>0 && (!marketProduce(x) || marketMinor(x)>100 || x.attrs['priceConfirmed']==true);
num marketStep(MarketListingModel x) => marketProduce(x) && marketUnit(x)=='kg' ? 0.5 : 1;
String marketQty(num q) => q==q.round() ? q.round().toString() : q.toStringAsFixed(1).replaceAll('.', ',');
int marketLineMinor(MarketListingModel x,num qty) => (marketMinor(x)*qty).round();
num marketAvailable(MarketListingModel x,{bool includeCart=false}) {
  if(!marketPriceReady(x))return 0;
  final s=x.attrs['stock'];
  final num limit=marketOnRequest(x)?1000000:(s is num?s:0);
  final used=includeCart?0:MarketCart.lines.where((l)=>l.item.id==x.id).fold<num>(0,(n,l)=>n+l.qty);
  return (limit-used).clamp(0,1000000);
}
Future<num?> marketChooseQuantity(BuildContext context,MarketListingModel x)async {
  num qty=1; final max=marketAvailable(x); final step=marketStep(x);
  return showDialog<num>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>AlertDialog(title:Text(x.title),content:Column(mainAxisSize:MainAxisSize.min,children:[if(!marketPriceReady(x))const Text('Fiyat belirlenecek.') else if(max<1)const Text('Satılabilir miktar kalmadı.') else ...[if(marketOnRequest(x))const Text('Sipariş üzerine tedarik'),Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:qty-step>=1?()=>set(()=>qty-=step):null,icon:const Icon(Icons.remove)),Text('${marketQty(qty)} ${marketUnit(x)}'),IconButton(onPressed:qty+step<=max?()=>set(()=>qty+=step):null,icon:const Icon(Icons.add))]),Text('Toplam: ${marketTl(marketLineMinor(x,qty))}')]]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Vazgeç')),FilledButton(onPressed:max>=1?()=>Navigator.pop(c,qty):null,child:const Text('Sepete Ekle'))])));
}
