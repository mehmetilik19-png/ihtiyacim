import 'market_garage_v9.dart';
import 'market_presentation_v11.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'market_customer_v4.dart';
import 'market_v2.dart' show foodCategories, provinces;
import 'market_single_cart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';


import 'package:ihtiyacim/models/market_listing_model.dart';
import 'package:ihtiyacim/pages/market_cart.dart';

import '../services/market_rtdb_service.dart';


import 'market_detay_page.dart';
import 'market_ilan_ekle_page.dart';
import 'market_filter_sheet.dart';

const String ADMIN_EMAIL = 'mehmetilik19@gmail.com';

class MarketPage extends StatefulWidget {
  const MarketPage({super.key, this.initialSearch = ''});
  final String initialSearch;

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  final _service = MarketRtdbService();

  late String _search = widget.initialSearch;
  late final _searchController = TextEditingController(text: widget.initialSearch);
  String _city = 'Ankara';
  late Stream<DocumentSnapshot<Map<String,dynamic>>> _areaStream = FirebaseFirestore.instance.collection('market_cities_v2').doc(_city).snapshots();
  @override void dispose(){_searchController.dispose();super.dispose();}
  GarageVehicle? _vehicle;
  bool _vehicleOnly = false;
  @override void initState(){super.initState();GarageVehicle.load().then((v){if(mounted)setState(()=>_vehicle=v);});}
  Future<void> _chooseVehicle(List<MarketListingModel> all) async {
    final v=await Navigator.push<GarageVehicle>(context,MaterialPageRoute(builder:(_)=>GaragePicker(fits:all.where((x)=>x.attrs['_v4']==true && getMainOf(x)=='Oto Parça').expand((x)=>verifiedFits(x.attrs['fitments'])).toList(),current:_vehicle)));
    if(v==null||!mounted)return;
    await GarageVehicle.save(v);
    if(!mounted)return;
    setState((){_vehicle=v;_vehicleOnly=true;});
  }
  String _category = '';
  String _part = '';
  String _partName = '';
  int _retryGeneration = 0;
  late var _legacy = _service.streamListings();
  late var _published = FirebaseFirestore.instance.collection(publicListingsV4).where('visible', isEqualTo: true).snapshots();
  late var _catalog = FirebaseFirestore.instance.collection('market_products_v2').where('visible', isEqualTo: true).snapshots();
  late var _gifts = streamGiftDesigns();
  late var _favorites = streamFavoriteIds();
  String selectedSubChip = 'Hepsi';
  MarketFilterResult _filter = const MarketFilterResult();
  bool _showFavoritesOnly = false;

  String _s(dynamic v) => (v ?? '').toString().trim();

  bool get isAdmin {
    final u = FirebaseAuth.instance.currentUser;
    final email = (u?.email ?? '').trim().toLowerCase();
    return email.isNotEmpty && email == ADMIN_EMAIL;
  }

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  DatabaseReference? get _favRef {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return null;
    return FirebaseDatabase.instance.ref('users/$uid/market_favorites');
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Stream<Set<String>> streamFavoriteIds() {
    final ref = _favRef;
    if (ref == null) return Stream.value(<String>{});

    return ref.onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return <String>{};
      final ids = <String>{};

      raw.forEach((k, v) {
        if (v != null && v != false) ids.add(k.toString());
      });

      return ids;
    });
  }

  Future<void> toggleFavorite(MarketListingModel x) async {
    final ref = _favRef;
    if (ref == null) return;

    final itemRef = ref.child(x.id);
    final snap = await itemRef.get();
    final exists = snap.exists && snap.value != null && snap.value != false;

    if (exists) {
      await itemRef.remove();
    } else {
      final cover = x.photoUrls.isNotEmpty ? x.photoUrls.first : '';
      await itemRef.set({
        'id': x.id,
        'title': x.title,
        'price': marketMinor(x)/100,
        'photo': cover,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  void addToCart(MarketListingModel x, {num qty = 1}) {
    MarketCart.add(x, qty: qty);
    setState(() {});
    _snack('Sepete eklendi ✅  (${MarketCart.lines.length})');
  }

  Stream<List<MarketListingModel>> streamGiftDesigns() {
    final ref = FirebaseDatabase.instance.ref('gift_designs');

    return ref.onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return <MarketListingModel>[];

      final list = <MarketListingModel>[];

      raw.forEach((key, value) {
        if (value is Map) {
          list.add(
            MarketListingModel.fromMap(
              key.toString(),
              Map<dynamic, dynamic>.from(value),
            ),
          );
        }
      });

      list.removeWhere((x) => x.attrs['active'] == false);
      return list;
    });
  }

  String getMainOf(MarketListingModel x) {
    if (x.isGift) return 'Hediyelik Eşya';

    final m = _s(x.attrs['main']);
    return _main(m.isNotEmpty ? m : _s(x.categoryMain));
  }

  String getSubOf(MarketListingModel x) {
    if (x.isGift) {
      final t = _s(x.attrs['giftType']);
      if (t.isNotEmpty) return t;

      final sub = _s(x.categorySub);
      return sub.isNotEmpty ? sub : 'Hediyelik';
    }

    final main = getMainOf(x);
    final a = x.attrs;

    if (main == 'Oto Parça') {
      final g = _s(a['group']);
      if (g.isNotEmpty) return g;
      return _s(x.categorySub);
    }

    final sub = _s(a['sub']);
    if (sub.isNotEmpty) return sub;

    return _s(x.categorySub);
  }

  String getBrandOf(MarketListingModel x) {
    if (x.isGift) return '';

    final b = _s(x.attrs['brand']);
    return b.isNotEmpty ? b : _s(x.brand);
  }

  int _intVal(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.round();
    return int.tryParse(v.toString()) ?? 0;
  }

  int oldPriceOf(MarketListingModel x) {
    return _intVal(
      x.attrs['oldPrice'] ??
          x.attrs['old_price'] ??
          x.attrs['eskiFiyat'] ??
          x.attrs['listPrice'],
    );
  }

  String ilanCodeOf(MarketListingModel x) {
    final code = _s(
      x.attrs['ilanCode'] ??
          x.attrs['listingCode'] ??
          x.attrs['code'],
    );

    if (code.isNotEmpty) return code;

    final cleanId = x.id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final short = cleanId.length > 6
        ? cleanId.substring(cleanId.length - 6).toUpperCase()
        : cleanId.toUpperCase();

    return 'MKT-$short';
  }

  void _retryMarket() {
    setState(() {
      _legacy = _service.streamListings();
      _published = FirebaseFirestore.instance.collection(publicListingsV4).where('visible', isEqualTo: true).snapshots();
      _catalog = FirebaseFirestore.instance.collection('market_products_v2').where('visible', isEqualTo: true).snapshots();
      _areaStream = FirebaseFirestore.instance.collection('market_cities_v2').doc(_city).snapshots();
      _gifts = streamGiftDesigns();
      _favorites = streamFavoriteIds();
      _retryGeneration++;
    });
  }

  String _sourceError(String source, Object? error) {
    final code = error is FirebaseException ? error.code : error.runtimeType.toString();
    debugPrint('MARKET $source: $error');
    return '$source: $code';
  }

  Widget _categoryChip(String label, bool selected, VoidCallback action) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, maxLines: 1),
        selected: selected,
        selectedColor: Colors.black,
        checkmarkColor: Colors.white,
        labelStyle: TextStyle(color: selected ? Colors.white : null, fontWeight: FontWeight.w700),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        onSelected: (_) => action(),
      ),
    );
  }

  void _selectCategory(String value) {
    setState(() {
      _category = value;
      selectedSubChip = 'Hepsi';
      _part = '';
      _partName = '';
      _filter = const MarketFilterResult();
    });
  }

  bool pass(MarketListingModel x, Set<String> favIds) {
    if (_showFavoritesOnly && !favIds.contains(x.id)) return false;
    if (_category.isNotEmpty && getMainOf(x) != _category) return false;
    if (_category=='Oto Parça' && _vehicleOnly && _vehicle!=null && (x.attrs['_v4']!=true || !_vehicle!.matches(x.attrs['fitments']))) return false;
    if (_part.isNotEmpty) {
      if (x.attrs['_catalog'] == true || marketText(x.attrs['catalogProductId']) != _part) return false;
    }
    if (_search.isNotEmpty && !marketMatches('${x.title} ${x.brand} ${x.categoryPath} ${x.attrs['productModel']} ${x.attrs['model']} ${x.attrs['oemReferences']} ${x.attrs['manufacturerPartNumber']} ${x.attrs['fitments']} ${x.ilanCode}', _search)) return false;
    if (x.attrs['_catalog'] == true && (_filter.minPrice != null || _filter.maxPrice != null || (_filter.brand ?? '').isNotEmpty || (_filter.model ?? '').isNotEmpty || _filter.year != null)) return false;
    final model = _filter.model ?? '';
    final brand = _filter.brand ?? '';
    if (x.attrs['_v4'] == true && (model.isNotEmpty || brand.isNotEmpty || _filter.year != null) && getMainOf(x) == 'Oto Parça') {
      if (!marketMaps(x.attrs['fitments']).any((f) => f['verified'] == true && (brand.isEmpty || marketKey(f['make']) == marketKey(brand)) && (model.isEmpty || marketKey(f['model']) == marketKey(model)) && (_filter.year == null || (f['yearFrom'] is int && f['yearTo'] is int && (f['yearFrom'] as int) <= _filter.year! && (f['yearTo'] as int) >= _filter.year!)))) return false;
    } else {
      if (model.isNotEmpty && marketKey(x.attrs['vehicleModel'] ?? x.attrs['model']) != marketKey(model)) return false;
      if (_filter.year != null && _intVal(x.attrs['year']) != _filter.year) return false;
    }
    if ((_filter.group ?? '').isNotEmpty && marketKey(getSubOf(x)) != marketKey(_filter.group)) return false;
    if ((_filter.part ?? '').isNotEmpty && !marketKey('${x.title} ${x.attrs['part']}').contains(marketKey(_filter.part))) return false;

    if (selectedSubChip != 'Hepsi') {
      if (getSubOf(x) != selectedSubChip) return false;
    }

    if ((_filter.main ?? '').isNotEmpty && marketKey(getMainOf(x)) != marketKey(_filter.main)) {
      return false;
    }

    if ((_filter.sub ?? '').isNotEmpty && marketKey(getSubOf(x)) != marketKey(_filter.sub)) {
      return false;
    }

    if (!x.isGift && (_filter.brand ?? '').isNotEmpty && !(x.attrs['_v4'] == true && getMainOf(x) == 'Oto Parça')) {
      if (marketKey(getBrandOf(x)) != marketKey(_filter.brand)) return false;
    }

    if ((_filter.city ?? '').isNotEmpty && _s(x.city) != _filter.city) {
      return false;
    }

    if (_filter.minPrice != null && marketMinor(x) < _filter.minPrice!*100) return false;
    if (_filter.maxPrice != null && marketMinor(x) > _filter.maxPrice!*100) return false;

    return true;
  }

  Future<void> openFilterSheet() async {
    final res = await showModalBottomSheet<MarketFilterResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => MarketFilterSheet(initial: _filter),
    );

    if (res != null && mounted) setState(() => _filter = res);
  }

  String tl(int v) => '$v TL';

  String _main(String cat) {
    final first = cat.split(' / ').first;
    switch (marketKey(first)) {
      case 'oto yedek parca':
      case 'oto parca': return 'Oto Parça';
      case 'beyaz esya': return 'Beyaz Eşya';
      case 'hirdavat':
      case 'yapi ve alet':
      case 'hirdavat yapi market': return 'Hırdavat & Yapı Market';
      default: return first;
    }
  }
  MarketListingModel _row(String id, Map<String,dynamic> d, {required bool listing}) {
    final cat = marketText(d['category']);
    final minor = d['priceMinor'];
    final live = !listing && d['active']==true && d['ready']==true && d['price'] is num && (d['price'] as num)>0;
    final photos = listing ? marketStrings(d['listingImageUrls']) : <String>[if (marketText(d['imageUrl']).startsWith('https://')) marketText(d['imageUrl'])];
    final attrs = <String,dynamic>{...d, if (listing) '_v4':true else if(live) '_live':true else '_catalog':true, if(live) 'priceMinor':((d['price'] as num)*100).round(), '_docId':id, '_orderCity':_city, 'main':_main(cat), 'sub':cat.split(' / ').last, 'brand':marketText(d['manufacturer'] ?? d['brand'])};
    return MarketListingModel(id: '${listing ? "v4" : "cat"}_$id', title: marketText(d[listing?'title':'name']), ilanCode: 'MKT-${listing?'V4':'CAT'}-$id', oldPrice: listing && d['oldPriceMinor'] is int ? (d['oldPriceMinor'] as int) ~/ 100 : 0, price: listing && minor is int ? minor ~/ 100 : live ? (d['price'] as num).floor() : 0, condition: d['condition']=='İkinci el / çıkma'?'2el':'1el', categoryMain:_main(cat), categorySub:cat.split(' / ').last, brand:marketText(d['manufacturer'] ?? d['brand']), categoryId:'', categoryPath:cat, attrs:attrs, city:marketText(d['city']), createdAt: d['updatedAt'] is Timestamp ? (d['updatedAt'] as Timestamp).millisecondsSinceEpoch : 0, photoUrls:photos);
  }
  Future<void> _addItem(MarketListingModel x, {num? quantity}) async {
    if (marketProduce(x) && x.attrs['_live']==true) {
      if(!marketPriceReady(x)){_snack('Fiyat henüz belirlenmedi.');return;}
      final qty=quantity ?? await marketChooseQuantity(context,x);
      if(qty==null||!mounted)return;
      if(qty<1 || qty>marketAvailable(x) || qty % marketStep(x)!=0){_snack('Yeterli stok yok.');return;}
      addToCart(x,qty:qty);return;
    }
    if(x.attrs['_catalog']==true){_openItem(x);return;}
    if(x.attrs['_live']==true){
      final variants=x.attrs['variants'];
      if(variants is List && variants.isNotEmpty){
        final opts=variants.whereType<Map>().where((v)=>v['stock'] is num && (v['stock'] as num)>0 && v['id']!=null).toList();
        final chosen=await showDialog<Map>(context:context,builder:(c)=>SimpleDialog(title:const Text('Seçenek seçin'),children:[if(opts.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Stokta seçenek yok')),for(final v in opts)SimpleDialogOption(onPressed:()=>Navigator.pop(c,v),child:Text('${v['color']??''} / ${v['size']??''}'))]));
        if(chosen==null||!mounted)return;
        final vId=chosen['id'].toString();
        final data={...x.attrs,'_variantId':vId};
        x=MarketListingModel(id:'${x.id}:$vId',title:'${x.title} ${chosen['color']??''} ${chosen['size']??''}',price:x.price,condition:x.condition,categoryMain:x.categoryMain,categorySub:x.categorySub,brand:x.brand,categoryId:x.categoryId,categoryPath:x.categoryPath,attrs:data,city:x.city,createdAt:x.createdAt,photoUrls:x.photoUrls);
      }
    }
    if(mounted)addToCart(x);
  }
  void _openItem(MarketListingModel x) {
    if (x.attrs['_catalog'] == true) {
      setState(() { _part = marketText(x.attrs['_docId']); _partName = x.title; _category = getMainOf(x); _filter=const MarketFilterResult(); _search = ''; _searchController.clear(); selectedSubChip = 'Hepsi'; });
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => MarketDetayPage(item:x,onAdd: (row)=>_addItem(row,quantity: row.attrs['_chosenQty'] as num?)))).then((_) {if(mounted)setState((){});});
  }
  Future<void> _chooseCategory(List<String> categories, List<MarketListingModel> all) async {
    final choice=await showModalBottomSheet<List<String>>(context:context,isScrollControlled:true,builder:(c)=>SafeArea(child:SizedBox(height:MediaQuery.of(c).size.height*.72,child:ListView(children:[
      const ListTile(title:Text('Kategoriler',style:TextStyle(fontWeight:FontWeight.bold))),
      ListTile(title:const Text('Tüm ürünler'),onTap:()=>Navigator.pop(c,<String>['','Hepsi'])),
      for(final cat in categories) ExpansionTile(title:Text(cat),children:[ListTile(title:Text('Tüm $cat ürünleri'),onTap:()=>Navigator.pop(c,<String>[cat,'Hepsi'])),for(final sub in (all.where((x)=>getMainOf(x)==cat).map(getSubOf).where((x)=>x.isNotEmpty&&x!=cat).toSet().toList()..sort())) ListTile(title:Text(sub),onTap:()=>Navigator.pop(c,<String>[cat,sub]))]),
    ]))));
    if(choice==null||!mounted)return;
    _selectCategory(choice[0]);setState(()=>selectedSubChip=choice[1]);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MarketListingModel>>(
      key: ValueKey(_retryGeneration),
      stream: _legacy,
      builder: (context, snapListings) {
        if (snapListings.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }



        final normalAll = snapListings.data ?? [];

        return StreamBuilder<List<MarketListingModel>>(
          stream: _gifts,
          builder: (context, snapGifts) {
            final giftsAll = snapGifts.data ?? [];
            return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:_published,builder:(context,pub) {
            return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:_catalog,builder:(context,cat) {
            return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:_areaStream,builder:(context,area){
            final real = (pub.data?.docs ?? []).where((d)=>d.data()['status']=='published' && d.data()['priceMinor'] is int && (d.data()['priceMinor'] as int)>0).map((d)=>_row(d.id,d.data(),listing:true));
            final catalog = (cat.data?.docs ?? []).where((d)=>marketText(d.data()['name']).isNotEmpty && !marketKey(d.data()['category']).contains('evcil hayvan') && (!foodCategories.contains(d.data()['category']) || (area.data?.data()?['enabled']==true && d.data()['city']==_city))).map((d)=>_row(d.id,d.data(),listing:false));
            final all = <MarketListingModel>[...normalAll,...giftsAll,...real,...catalog].where((x)=>x.photoUrls.any((u)=>u.trim().isNotEmpty)).toList();
            final categories = <String>{...all.map(getMainOf).where((x)=>x.isNotEmpty), 'Sebze','Meyve'}.toList()..sort();

            return StreamBuilder<Set<String>>(
              stream: _favorites,
              builder: (context, snapFavs) {
                final favIds = snapFavs.data ?? <String>{};


                final failures = <String>[
                  if (snapListings.hasError) _sourceError('market_listings', snapListings.error),
                  if (snapGifts.hasError) _sourceError('gift_designs', snapGifts.error),
                  if (pub.hasError) _sourceError('market_public_listings_v4', pub.error),
                  if (cat.hasError) _sourceError('market_products_v2', cat.error),
                  if (area.hasError) _sourceError('market_cities_v2', area.error),
                  if (snapFavs.hasError) _sourceError('market_favorites', snapFavs.error),
                ];
                final items = all.where((x) => pass(x, favIds)).toList()
                  ..sort((a, b) {
                    final ac=a.attrs['_catalog']==true?1:0;final bc=b.attrs['_catalog']==true?1:0;
                    return ac!=bc?ac.compareTo(bc):b.createdAt.compareTo(a.createdAt);
                  });

                return Scaffold(
                  appBar: AppBar(
                    title: const Text('Market'),
                    actions: [
                      IconButton(
                        tooltip: _showFavoritesOnly
                            ? 'Tüm ilanları göster'
                            : 'Favorileri göster',
                        onPressed: () {
                          setState(() {
                            _showFavoritesOnly = !_showFavoritesOnly;
                          });
                        },
                        icon: Icon(
                          _showFavoritesOnly
                              ? Icons.favorite
                              : Icons.favorite_border,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sepet',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const MarketSingleCartPage(),
                            ),
                          ).then((_) => setState(() {}));
                        },
                        icon: const Icon(Icons.shopping_cart_outlined),
                      ),
                      if (isAdmin)
                        IconButton(
                          tooltip: 'İlan Ekle',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MarketIlanEklePage(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.add),
                        ),
                    ],
                  ),
                  body: Column(
                    children: [
                      if (failures.isNotEmpty) Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(children: [
                          Expanded(child: Text(isAdmin ? failures.join('\n') : 'Bazı ürünler şu anda yüklenemiyor.', style: Theme.of(context).textTheme.bodySmall)),
                          TextButton(onPressed: _retryMarket, child: const Text('Tekrar dene')),
                        ]),
                      ),
                      Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[IconButton(tooltip:'Kategoriler',onPressed:()=>_chooseCategory(categories,all),icon:const Icon(Icons.menu)),Expanded(child:TextField(controller:_searchController,onChanged:(v)=>setState(()=>_search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Ürün ara...')))])),
                      if(_category.isNotEmpty) ListTile(dense:true,title:Text(selectedSubChip=='Hepsi'?_category:'$_category / $selectedSubChip'),trailing:IconButton(icon:const Icon(Icons.close),onPressed:()=>_selectCategory(''))),
                      if(_category=='Oto Parça') ListTile(dense:true,leading:const Icon(Icons.directions_car),title:Text(_vehicle?.label??'Garajım • Aracını seç'),subtitle:Text(_vehicleOnly?'Yalnızca kayıtla eşleşen parçalar':'Tüm parçalar • OEM teyidi gerekli'),onTap:()=>_chooseVehicle(all),trailing:_vehicle==null?const Icon(Icons.chevron_right):Switch(value:_vehicleOnly,onChanged:(v)=>setState(()=>_vehicleOnly=v))),
                      if(_category.isEmpty || foodCategories.contains(_category)) Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:DropdownButton<String>(isExpanded:true,value:_city,items:provinces.split(',').map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(c){if(c!=null)setState((){_city=c;_areaStream=FirebaseFirestore.instance.collection('market_cities_v2').doc(c).snapshots();});})),
                      if(_part.isNotEmpty) Row(children:[
                        TextButton.icon(onPressed:()=>setState((){_part='';_partName='';_filter=const MarketFilterResult();}),icon:const Icon(Icons.arrow_back),label:const Text('Tüm parçalar')),
                        Expanded(child:Text(_partName, maxLines:2, overflow:TextOverflow.ellipsis)),
                      ]),
                      Expanded(
                        child: items.isEmpty
                            ? Center(child: Text(failures.isNotEmpty ? 'İlanlar tam yüklenemedi. Tekrar deneyin.' : _part.isNotEmpty?'Bu ürüne ait yayınlanmış ilan henüz yok.':(_category=='Oto Parça' && _vehicleOnly?'Aracınız için doğrulanmış eşleşme bulunamadı.':'İlan bulunamadı.')))
                            : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.76,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final x = items[i];
                            final cover = x.photoUrls.isNotEmpty
                                ? x.photoUrls.first
                                : null;
                            final isFav = favIds.contains(x.id);
                            final catalogOnly=x.attrs['_catalog']==true;
                            final old=marketPrevious(x);
                            final now=marketMinor(x);
                            final discount=old>now && now>0;
                            final rise=old>0 && now>old;
                            return InkWell(onTap:()=>_openItem(x),borderRadius:BorderRadius.circular(12),child:Container(
                              clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:Theme.of(context).cardColor,borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.grey.withOpacity(.24))),
                              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                Expanded(child:Stack(fit:StackFit.expand,children:[
                                  if(cover!=null) Image.network(cover,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined))) else const Center(child:Icon(Icons.image_outlined)),
                                  Positioned(top:6,right:6,child:Material(color:Colors.white,shape:const CircleBorder(),child:IconButton(visualDensity:VisualDensity.compact,tooltip:'Favori',onPressed:()=>toggleFavorite(x),icon:Icon(isFav?Icons.favorite:Icons.favorite_border,color:isFav?Colors.red:Colors.black87,size:20)))),
                                  if(discount||rise) Positioned(left:6,bottom:6,child:Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:4),decoration:BoxDecoration(color:discount?const Color(0xFF16863B):Colors.red.shade700,borderRadius:BorderRadius.circular(5)),child:Text('${((now-old).abs()*100/old).round()}% ${discount?'İNDİRİM':'ARTIŞ'}',style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.bold)))),
                                ])),
                                Padding(padding:const EdgeInsets.fromLTRB(8,6,5,4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                  Text(x.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:13,height:1.15,fontWeight:FontWeight.w600)),
                                  if(discount||rise) Text(marketTl(old),style:TextStyle(fontSize:11,color:Colors.grey.shade700,decoration:discount?TextDecoration.lineThrough:null)),
                                  Row(children:[Expanded(child:Text(catalogOnly?'İncele':!marketPriceReady(x)?'Fiyat belirlenecek':'${marketTl(now)}${marketUnitSuffix(x)}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:14,fontWeight:FontWeight.bold,color:discount?const Color(0xFF16863B):Theme.of(context).colorScheme.primary))),IconButton(visualDensity:VisualDensity.compact,tooltip:catalogOnly?'İncele':'Sepete ekle',onPressed:()=>catalogOnly||!marketPriceReady(x)?_openItem(x):_addItem(x),icon:Icon(catalogOnly||!marketPriceReady(x)?Icons.chevron_right:Icons.add_shopping_cart,size:21))]),
                                ])),
                              ]),
                            ));
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
            });
            });
            });
          },
        );
      },
    );
  }
}