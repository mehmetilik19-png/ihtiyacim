import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

const foodCategories = <String>{'Sebze','Meyve','Bakliyat','Temel gıda','Kahvaltılık','İçecek','Atıştırmalık','Konserve ve dondurulmuş'};
String groupOf(String c) => (c == 'Sebze' || c == 'Meyve') ? c : foodCategories.contains(c) ? 'Gıda' : c.split(' / ').first;
bool excluded(String c) => c.toLowerCase().contains('evcil hayvan');
const provinces = 'Adana,Adıyaman,Afyonkarahisar,Ağrı,Amasya,Ankara,Antalya,Artvin,Aydın,Balıkesir,Bilecik,Bingöl,Bitlis,Bolu,Burdur,Bursa,Çanakkale,Çankırı,Çorum,Denizli,Diyarbakır,Edirne,Elazığ,Erzincan,Erzurum,Eskişehir,Gaziantep,Giresun,Gümüşhane,Hakkari,Hatay,Isparta,Mersin,İstanbul,İzmir,Kars,Kastamonu,Kayseri,Kırklareli,Kırşehir,Kocaeli,Konya,Kütahya,Malatya,Manisa,Kahramanmaraş,Mardin,Muğla,Muş,Nevşehir,Niğde,Ordu,Rize,Sakarya,Samsun,Siirt,Sinop,Sivas,Tekirdağ,Tokat,Trabzon,Tunceli,Şanlıurfa,Uşak,Van,Yozgat,Zonguldak,Aksaray,Bayburt,Karaman,Kırıkkale,Batman,Şırnak,Bartın,Ardahan,Iğdır,Yalova,Karabük,Kilis,Osmaniye,Düzce';
const groups = ['Sebze','Meyve','Gıda','Hırdavat','Oto yedek parça','Beyaz eşya','Elektronik','Küçük ev aletleri','Temizlik','Kişisel bakım','Giyim','Mutfak','Bebek','Kırtasiye','Spor ve outdoor','Bahçe','Ev tekstili','Aydınlatma ve elektrik','Hobi ve oyuncak','Mobilya','Yapı ve alet'];
const icons = [Icons.shopping_basket,Icons.build,Icons.directions_car,Icons.kitchen,Icons.devices,Icons.blender,Icons.cleaning_services,Icons.spa,Icons.checkroom,Icons.restaurant,Icons.child_friendly,Icons.edit,Icons.sports_soccer,Icons.yard,Icons.bed,Icons.lightbulb,Icons.toys,Icons.chair,Icons.handyman];

class MarketV2 extends StatefulWidget {
  const MarketV2({super.key,required this.city});
  final String city;
  @override State<MarketV2> createState()=>_MarketV2State();
}
class _MarketV2State extends State<MarketV2>{
  late String city=provinces.split(',').contains(widget.city)?widget.city:'Ankara';
  String? group = 'Sebze';
  String query='';
  bool admin=false,preview=false,busy=false;
  final cart=<String,Map<String,dynamic>>{};
  final db=FirebaseFirestore.instance;
  @override void initState(){
    super.initState();
    FirebaseAuth.instance.currentUser?.getIdTokenResult().then((t){if(mounted)setState(()=>admin=t.claims?['marketAdmin']==true);});
  }
  Future<void> quote() async {
    setState(()=>busy=true);
    try{
      final user = FirebaseAuth.instance.currentUser;

if (user == null) {
  if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sepetinizi onaylamak için hesabınıza giriş yapın.'),
      ),
    );
  }
  return;
}

await user.getIdToken(true);

final r=await FirebaseFunctions.instance.httpsCallable('marketPreviewOrder').call({'city':city,'items':cart.values.toList()});
      if(!mounted)return;
      final total=(r.data as Map)['totalKurus'] as num;
      await showDialog(context:context,builder:(c)=>AlertDialog(title:const Text('Sepet doğrulandı'),content:Text('Toplam: ${(total/100).toStringAsFixed(2)} TL\nÖdeme henüz kapalı.'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Tamam'))]));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Sepet doğrulanamadı: $e')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> add(QueryDocumentSnapshot<Map<String,dynamic>> d) async {
    final p=d.data();
    final variants=(p['variants'] as List?)??[];
    String? variantId;
    if(variants.isNotEmpty){
      variantId=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:const Text('Seçenek seçin'),children:[for(final v in variants.where((v)=>(v['stock'] as num? ?? 0)>0))SimpleDialogOption(onPressed:()=>Navigator.pop(c,v['id'].toString()),child:Text("${v['color']} / ${v['size']}"))]));
      if(variantId==null)return;
    }
    if(!mounted)return;
    final key='${d.id}:${variantId??""}';
    setState(()=>cart[key]={'id':d.id,'variantId':variantId,'qty':(cart[key]?['qty'] as int? ?? 0)+1});
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sepete eklendi')));
  }
  @override Widget build(BuildContext context){
    return Scaffold(backgroundColor:const Color(0xfff1f5fc),appBar:AppBar(title:const Text('Dilediğin Market'),actions:[IconButton(onPressed:busy||cart.isEmpty?null:quote,icon:const Icon(Icons.shopping_cart)),IconButton(onPressed:()=>setState(()=>cart.clear()),icon:const Icon(Icons.delete_outline))]),body:Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:Row(children:[const Icon(Icons.location_on),const SizedBox(width:8),Expanded(child:DropdownButton<String>(isExpanded:true,value:city,items:provinces.split(',').map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(s){if(s!=null)setState((){city=s;cart.clear();});}))])),
      if(admin) SwitchListTile(value:preview,title:const Text('Yönetici: taslakları göster'),onChanged:(v)=>setState(()=>preview=v)),
      Padding(
  padding: const EdgeInsets.all(12),
  child: TextField(
    onChanged: (v) => setState(() => query = v),
    decoration: InputDecoration(
      hintText: 'Ürün, marka veya model ara...',
      prefixIcon: const Icon(Icons.search),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),
  ),
),
SizedBox(
  height: 55,
  child: Row(
    children: [
      IconButton(
        icon: const Icon(Icons.menu),
        onPressed: () async {
          final selected = await showModalBottomSheet<String>(
            context: context,
            builder: (c) => ListView(
              children: [
                const ListTile(
                  title: Text('Kategoriler'),
                ),
                for (final g in ['Tümü', ...groups])
                  ListTile(
                    title: Text(g),
                    onTap: () => Navigator.pop(c, g),
                  ),
              ],
            ),
          );

          if (mounted && selected != null) {
            setState(() {
              group = selected == 'Tümü' ? null : selected;
            });
          }
        },
      ),
      Expanded(
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final g in ['Tümü', ...groups])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(g),
                  selected: (group ?? 'Tümü') == g,
                  onSelected: (_) => setState(() {
                    group = g == 'Tümü' ? null : g;
                  }),
                ),
              ),
          ],
        ),
      ),
    ],
  ),
),
Expanded(
  child: StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
    stream: db.collection('market_cities_v2').doc(city).snapshots(),
    builder: (context, area) {
      final foodEnabled = area.data?.data()?['enabled'] == true;

      final ref = db.collection('market_products_v2');

      return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream: admin && preview
            ? ref.snapshots()
            : ref.where('visible', isEqualTo: true).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('Ürünler yüklenemedi: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final list = snap.data!.docs.where((d) {
            final p = d.data();
            final cat = (p['category'] ?? '').toString();

            if (excluded(cat)) return false;
            if (group != null && groupOf(cat) != group) {
              return false;
            }

            if (foodCategories.contains(cat)) {
              if (!foodEnabled || p['city'] != city) {
                return false;
              }
            }

            final search =
                "${p['name']} ${p['brand']} ${p['model']} ${p['partNumber']} $cat";

            return search.toLowerCase().contains(query.toLowerCase());
          }).toList();

          if (list.isEmpty) {
            return const Center(
              child: Text('Gösterilecek ürün bulunamadı.'),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text('${list.length} ürün bulundu'),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(5),
                  gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.58,
                    ),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final d = list[i];
                    final p = d.data();
                    final url = (p['imageUrl'] ?? '').toString();
                    final live =
                        p['active'] == true && p['ready'] == true;

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => showDialog(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: Text('${p['name']}'),
                            content: SingleChildScrollView(
                              child: Text(
                                '${p['description'] ?? ''}',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: const Text('Kapat'),
                              ),
                            ],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Center(
                                  child: url.isEmpty
                                    ? const Icon(
                                        Icons.inventory_2_outlined,
                                        size: 60,
                                        color: Colors.blue,
                                      )
                                    : Image.network(
                                        url,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_,__,___) =>
                                          const Icon(Icons.image),
                                      ),
                                ),
                              ),
                              Text(
                                '${p['name']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                '${p['category']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                live
                                    ? "${p['price']} TL / ${p['unit']}"
                                    : '',
                                style: TextStyle(
                                  color: live
                                      ? Colors.green
                                      : Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (live && !preview) SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => add(d), child: const Text('Sepete ekle'))),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      );
    },
  ),
)
    ]));
  }
}


