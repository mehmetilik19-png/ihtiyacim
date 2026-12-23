import 'package:share_plus/share_plus.dart' show Share;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// DILEK_SOCIAL_V3. Existing Firebase app/auth; no old collections are erased.
typedef Data = Map<String, dynamic>;
typedef Doc = QueryDocumentSnapshot<Data>;
const plum = Color(0xff55264f);
const ink = Color(0xff251f25);
const paper = Color(0xfffaf8f5);
const line = Color(0xffe8e1e5);
const gold = Color(0xffb78640);
final _db = FirebaseFirestore.instance;
CollectionReference<Data> col(String name) =>
    _db.collection('diledigin_v3_$name');
User? get me => FirebaseAuth.instance.currentUser;
bool get member => me != null && !me!.isAnonymous;
String val(Data d, String k) => (d[k] ?? '').toString();
String get uid => me?.uid ?? '';
FieldValue get now => FieldValue.serverTimestamp();
DateTime stamp(Data d) => (d['createdAt'] is Timestamp)
    ? (d['createdAt'] as Timestamp).toDate()
    : DateTime.fromMillisecondsSinceEpoch(0);
List<Doc> sorted(List<Doc> docs) =>
    docs.toList()..sort((a, b) => stamp(b.data()).compareTo(stamp(a.data())));
String date(Data d) {
  final t = stamp(d);
  return t.year < 2000 ? '' : '${t.day}.${t.month}.${t.year}';
}

void toast(BuildContext c, String s) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s)));
Future<void> action(BuildContext c, Future<void> Function() f,
    [String? done]) async {
  try {
    await f();
    if (c.mounted && done != null) toast(c, done);
  } catch (_) {
    if (c.mounted)
      toast(c, 'İşlem tamamlanamadı. Bağlantını ve erişim iznini kontrol et.');
  }
}

Future<void> go(BuildContext c, Widget w) async {
  await Navigator.of(c).push<void>(MaterialPageRoute(builder: (_) => w));
}

bool requireLogin(BuildContext c) {
  if (member) return true;
  toast(c, 'Bu işlem için uygulamaya giriş yapmalısın.');
  return false;
}

Future<bool> admin() async =>
    member && (await me!.getIdTokenResult()).claims?['marketAdmin'] == true;
Future<String?> ask(BuildContext c, String title, String hint) async {
  final ctrl = TextEditingController();
  try {
    return await showDialog<String>(
        context: c,
        builder: (d) => AlertDialog(
                title: Text(title),
                content: TextField(
                    controller: ctrl,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: InputDecoration(hintText: hint)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(d),
                      child: const Text('Vazgeç')),
                  FilledButton(
                      onPressed: () {
                        if (ctrl.text.trim().isNotEmpty)
                          Navigator.pop(d, ctrl.text.trim());
                      },
                      child: const Text('Gönder'))
                ]));
  } finally {
    ctrl.dispose();
  }
}

Future<void> report(BuildContext c, String kind, String id) async {
  if (!requireLogin(c)) return;
  final reason = await ask(c, 'Şikâyet bildir', 'Neden bildiriyorsun?');
  if (reason == null || !c.mounted) return;
  await action(c, () async {
    await col('reports').add({
      'uid': uid,
      'kind': kind,
      'targetId': id,
      'reason': reason,
      'createdAt': now
    });
  }, 'Bildirimin alındı.');
}

Widget errorBox() => const Padding(
    padding: EdgeInsets.all(20),
    child: Text('Bağlantı veya erişim sorunu. Tekrar dene.',
        textAlign: TextAlign.center));
Widget emptyBox(String t) => Padding(
    padding: const EdgeInsets.all(28),
    child: Center(
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54))));
Widget field(TextEditingController c, String label,
        {int lines = 1, int max = 80}) =>
    TextField(
        controller: c,
        maxLines: lines,
        maxLength: max,
        decoration: InputDecoration(
            labelText: label,
            alignLabelWithHint: lines > 1,
            border: const OutlineInputBorder()));
Widget heading(String t) => Text(t,
    style: const TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        color: plum,
        letterSpacing: -.65));
Widget avatar(String name, {double radius = 20}) => CircleAvatar(
    radius: radius,
    backgroundColor: const Color(0xffeee4ed),
    child: Text(
        name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase(),
        style: const TextStyle(color: plum, fontWeight: FontWeight.bold)));
Widget button(String t, VoidCallback? cb,
        {IconData icon = Icons.arrow_forward}) =>
    FilledButton.icon(
        style: FilledButton.styleFrom(
            backgroundColor: plum,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16)),
        onPressed: cb,
        icon: Icon(icon, size: 19),
        label: Text(t));
Widget section(String title, Widget child) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [heading(title), const SizedBox(height: 12), child]));
Widget page(String title, Widget body, {List<Widget>? actions}) => Scaffold(
    backgroundColor: paper,
    appBar: AppBar(
        backgroundColor: paper,
        foregroundColor: plum,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: actions),
    body: body);
Widget photo(String path, {bool asset = false}) => AspectRatio(
    aspectRatio: asset ? 1.1 : 1.5,
    child: asset
        ? Image.asset(path,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const Center(child: Icon(Icons.image_not_supported_outlined)))
        : Image.network(path,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const Center(child: Icon(Icons.image_not_supported_outlined))));
Future<void> play(BuildContext c, String url) async {
  await action(c, () async {
    final u = Uri.parse(url);
    if (u.scheme != 'https' ||
        !await launchUrl(u, mode: LaunchMode.externalApplication))
      throw Exception();
  });
}

const demos = [
  (
    'Dilediğin Ekibi',
    'Ankara',
    'Bir bisiklet, büyük bir mutluluk',
    'Bir bisiklet armağan etmek, bir hayale ortak olmak.',
    true
  ),
  (
    'Nihat',
    'İstanbul',
    'Tribünde ilk maç heyecanı',
    'Bir maç biletini paylaşmak unutulmaz bir gün yaşatabilir.',
    false
  ),
  (
    'Zehra',
    'Bursa',
    'Kitaplarla gelen mutluluk',
    'Okumayı seven birine kitap hediye etmek.',
    false
  ),
  (
    'Dilediğin Ekibi',
    'İzmir',
    'Birlikte sinemaya',
    'Bir film ve güzel bir anı paylaşmak.',
    true
  ),
  (
    'Deniz',
    'Eskişehir',
    'Hayalimdeki gitar',
    'Müziğe gönül veren birine ilk gitarını armağan etmek.',
    false
  ),
  (
    'Dilediğin Ekibi',
    'Antalya',
    'Ailemle güzel bir tatil',
    'Bir aileye kısa bir tatil deneyimi armağan etmek.',
    true
  ),
  (
    'Derya',
    'Ankara',
    'Geleceğe bir destek',
    'Bir öğrencinin eğitimine bilgisayarla destek olmak.',
    false
  ),
  (
    'Deniz Balık Evi',
    'İstanbul',
    'Bir sofrayı paylaşmak',
    'Bir lokantacı, balık yemek isteyen bir misafire güzel bir sofra hazırlayabilir.',
    false
  ),
  (
    'Dilediğin Ekibi',
    'İstanbul',
    'Birlikte denize doğru',
    'Hareket etmekte zorlanan birine erişilebilir bir gezintide eşlik etmek.',
    true
  ),
  (
    'Ozan',
    'Konya',
    'Bir çay, iki dost',
    'Yalnız bir büyüğümüzle zaman geçirmek.',
    false
  ),
  (
    'İyilik gönüllüsü',
    'Bursa',
    'Bir barışma, yeni bir başlangıç',
    'İki taraf da isterse aile bağlarını yeniden kurmaya destek olmak.',
    false
  ),
  (
    'Dilediğin Ekibi',
    'Ankara',
    'Komşunun alışverişi',
    'Dışarı çıkmakta zorlanan bir komşuya yardımcı olmak.',
    true
  ),
  (
    'Elif',
    'Samsun',
    'Torunlara bir telefon',
    'Bir büyüğümüze görüntülü görüşmeyi öğretmek.',
    false
  ),
  (
    'Mahalle Berberi',
    'İzmir',
    'Bir tıraş, bir gülümseme',
    'Bir berber, imkânı kısıtlı bir komşusuna ücretsiz tıraş hediye edebilir.',
    false
  ),
  (
    'Dilediğin Ekibi',
    'Eskişehir',
    'Bir ev, yeni renkler',
    'Bir komşunun evini güzelleştirmeye yardımcı olmak.',
    true
  ),
];

class DilekKutusuPage extends StatelessWidget {
  const DilekKutusuPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (c, s) => _SocialHome(key: ValueKey(s.data?.uid)));
}

class _SocialHome extends StatefulWidget {
  const _SocialHome({super.key});
  @override
  State<_SocialHome> createState() => _SocialHomeState();
}

class _SocialHomeState extends State<_SocialHome> {
  late final Future<bool> _admin = admin();
  late final _posts = col('posts')
      .where('status', isEqualTo: 'published')
      .limit(200)
      .snapshots();
  late final _wishes = col('wishes')
      .where('status', isEqualTo: 'published')
      .limit(200)
      .snapshots();
  late final _blocks =
      member ? col('blocks').doc(uid).collection('items').snapshots() : null;

  void _open(Widget screen) {
    Navigator.of(context).pop();
    if (requireLogin(context)) go(context, screen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        backgroundColor: paper,
        foregroundColor: plum,
        leading: Builder(
            builder: (c) => IconButton(
                  tooltip: 'Menü',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(c).openDrawer(),
                )),
        title: const Text('Dilek Kutusu',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
              tooltip: 'Profilim',
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () {
                if (requireLogin(context)) go(context, _Profile(uid));
              }),
          FutureBuilder<bool>(
              future: _admin,
              builder: (c, s) => s.data == true
                  ? IconButton(
                      tooltip: 'Yönetim',
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      onPressed: () => go(c, const DilekYonetimPage()))
                  : const SizedBox.shrink()),
        ],
      ),
      drawer: Drawer(
        backgroundColor: paper,
        child: SafeArea(
            child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
              const ListTile(
                  leading: Icon(Icons.favorite_border, color: plum, size: 31),
                  title: Text('Dilediğin',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 27,
                          color: plum))),
              const Divider(color: line),
              ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Profilim'),
                  onTap: () => _open(_Profile(uid))),
              ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: const Text('Takipçilerim'),
                  onTap: () => _open(_SocialPeople(uid, followers: true))),
              ListTile(
                  leading: const Icon(Icons.person_add_alt_1),
                  title: const Text('Takip ettiklerim'),
                  onTap: () => _open(_SocialPeople(uid, followers: false))),
              ListTile(
                  leading: const Icon(Icons.add_photo_alternate_outlined),
                  title: const Text('İyiliğimi paylaş'),
                  onTap: () => _open(const _Compose(wish: false))),
              ListTile(
                  leading: const Icon(Icons.favorite_outline),
                  title: const Text('Dileklerim ve paylaşımlarım'),
                  onTap: () => _open(const _MyItems())),
              const Divider(color: line),
              ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: const Text('Ana sayfaya dön'),
                  onTap: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).maybePop();
                  }),
            ])),
      ),
      body: _blocks == null
          ? _feed(<String>{})
          : StreamBuilder<QuerySnapshot<Data>>(
              stream: _blocks,
              builder: (c, s) =>
                  _feed(s.data?.docs.map((d) => d.id).toSet() ?? <String>{}),
            ),
    );
  }

  Widget _feed(Set<String> blocked) {
    return StreamBuilder<QuerySnapshot<Data>>(
      stream: _posts,
      builder: (c, posts) => StreamBuilder<QuerySnapshot<Data>>(
        stream: _wishes,
        builder: (c, wishes) {
          final entries = <(Doc, bool)>[
            for (final d in posts.data?.docs ?? <Doc>[])
              if (!blocked.contains(val(d.data(), 'uid'))) (d, false),
            for (final d in wishes.data?.docs ?? <Doc>[])
              if (!blocked.contains(val(d.data(), 'uid'))) (d, true),
          ]..sort((a, b) => stamp(b.$1.data()).compareTo(stamp(a.$1.data())));
          return LayoutBuilder(builder: (c, size) {
            final count = size.maxWidth >= 650 ? 3 : 2;
            final extent = size.maxWidth >= 650 ? 270.0 : 224.0;
            final grid = SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: extent,
            );
            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                  child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: plum,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      onPressed: () {
                        if (requireLogin(context))
                          go(context, const _Compose(wish: true));
                      },
                      child: const Text('Bir hayalin var mı? Bizimle paylaş.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    )),
              )),
              if (posts.hasError || wishes.hasError)
                SliverToBoxAdapter(child: errorBox()),
              if (posts.connectionState == ConnectionState.waiting ||
                  wishes.connectionState == ConnectionState.waiting)
                const SliverToBoxAdapter(child: LinearProgressIndicator()),
              if (entries.isEmpty)
                const SliverToBoxAdapter(
                    child: Padding(
                  padding: EdgeInsets.fromLTRB(12, 2, 12, 8),
                  child: Text('İlham veren hikâyeler · Temsili içerikler',
                      style: TextStyle(fontSize: 11, color: Colors.black54)),
                )),
              SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  sliver: SliverGrid(
                    gridDelegate: grid,
                    delegate: SliverChildBuilderDelegate((c, i) {
                      if (i >= entries.length)
                        return _CompactDemo(i - entries.length);
                      final e = entries[i];
                      return _CompactStory(
                          key: ValueKey('${e.$2}-${e.$1.id}'),
                          id: e.$1.id,
                          data: e.$1.data(),
                          wish: e.$2,
                          adminFuture: _admin);
                    },
                        childCount: entries.length +
                            (entries.length < 15 ? demos.length : 0)),
                  )),
            ]);
          });
        },
      ),
    );
  }
}

Widget _compactFrame({required Widget child}) => Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: line)),
      child: child,
    );

String _demoAsset(int i) =>
    'assets/diledigin_v3/story_${(i + 1).toString().padLeft(2, '0')}.jpg';

String _demoId(int i) => 'demo_${(i + 1).toString().padLeft(2, '0')}';

class _ReactionBar extends StatelessWidget {
  const _ReactionBar({required this.kind, required this.id, this.extra});
  final String kind, id;
  final Widget? extra;
  @override
  Widget build(BuildContext c) {
    final ref = col(kind).doc(id);
    return SizedBox(
        height: 38,
        child: Row(children: [
          Expanded(
              child: StreamBuilder<QuerySnapshot<Data>>(
                  stream: ref.collection('likes').limit(1000).snapshots(),
                  builder: (c, s) {
                    final docs = s.data?.docs ?? <Doc>[];
                    final liked = member && docs.any((d) => d.id == uid);
                    return InkWell(
                        onTap: () async {
                          if (!requireLogin(c)) return;
                          await action(c, () async {
                            final r = ref.collection('likes').doc(uid);
                            if ((await r.get()).exists) {
                              await r.delete();
                            } else {
                              await r.set({'createdAt': now});
                            }
                          });
                        },
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                  liked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: liked ? Colors.pink : plum,
                                  size: 21),
                              const SizedBox(width: 3),
                              Text(
                                  s.hasError
                                      ? '–'
                                      : '${docs.length}${docs.length == 1000 ? '+' : ''}',
                                  style:
                                      const TextStyle(fontSize: 11, color: ink))
                            ]));
                  })),
          Expanded(
              child: StreamBuilder<QuerySnapshot<Data>>(
                  stream: ref.collection('comments').limit(200).snapshots(),
                  builder: (c, s) {
                    return InkWell(
                        onTap: () => go(c, _Comments(id, kind: kind)),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.chat_bubble_outline,
                                  size: 20, color: plum),
                              const SizedBox(width: 3),
                              Text(s.hasError ? '–' : '${s.data?.size ?? 0}',
                                  style:
                                      const TextStyle(fontSize: 11, color: ink))
                            ]));
                  })),
          if (extra != null) SizedBox(width: 36, child: extra!),
        ]));
  }
}

class _CompactDemo extends StatelessWidget {
  const _CompactDemo(this.index);
  final int index;
  @override
  Widget build(BuildContext c) {
    final d = demos[index];
    final demoId = _demoId(index);
    Widget reactions() => _ReactionBar(
        kind: 'demo_reactions',
        id: demoId,
        extra: IconButton(
            tooltip: 'Temsili hikâyeyi paylaş',
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.share_outlined, color: plum, size: 20),
            onPressed: () => go(c, _ShareStory.demo(index))));
    void detail() {
      go(c, page('Hikâye', ListView(children: [_Demo(index), reactions()])));
    }

    return _compactFrame(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
          child: InkWell(
              onTap: detail,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(_demoAsset(index),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.image_not_supported_outlined))),
                Positioned(top: 6, left: 6, child: _storyLabel('Temsili')),
              ]))),
      reactions(),
      InkWell(
          onTap: detail,
          child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.$3,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: ink,
                            height: 1.2)),
                    const SizedBox(height: 4),
                    Text(d.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: plum)),
                  ]))),
    ]));
  }
}

Widget _storyLabel(String label) => DecoratedBox(
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 10, color: plum))),
    );

Future<void> _removeStory(
    BuildContext c, String kind, String id, Data data) async {
  if (!requireLogin(c)) return;
  final owner = val(data, 'uid') == uid;
  final confirmed = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
            title:
                Text(owner ? 'Paylaşımı sil?' : 'Paylaşımı yayından kaldır?'),
            content: const Text('Bu içerik ana akıştan kaldırılacak.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('Vazgeç')),
              FilledButton(
                  onPressed: () => Navigator.pop(d, true),
                  child: const Text('Kaldır'))
            ],
          ));
  if (confirmed != true || !c.mounted) return;
  await action(c, () async {
    await col(kind)
        .doc(id)
        .update({'status': owner ? 'withdrawn' : 'rejected'});
    if (owner) {
      for (final k in ['photo', 'video']) {
        final url = val(data, k);
        if (url.isNotEmpty) {
          try {
            await FirebaseStorage.instance.refFromURL(url).delete();
          } catch (_) {
            if (c.mounted)
              toast(c, 'Paylaşım kaldırıldı; medya temizliği tamamlanamadı.');
          }
        }
      }
    }
  }, 'Paylaşım yayından kaldırıldı.');
}

class _CompactStory extends StatelessWidget {
  const _CompactStory(
      {super.key,
      required this.id,
      required this.data,
      required this.wish,
      required this.adminFuture});
  final String id;
  final Data data;
  final bool wish;
  final Future<bool> adminFuture;
  @override
  Widget build(BuildContext c) {
    final kind = wish ? 'wishes' : 'posts';
    void detail() {
      go(c, _CompactDetail(id, wish));
    }

    return _compactFrame(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
          child: Stack(fit: StackFit.expand, children: [
        InkWell(
            onTap: detail,
            child: val(data, 'photo').isNotEmpty
                ? Image.network(val(data, 'photo'),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.image_not_supported_outlined)))
                : Container(
                    color: const Color(0xffeee4ed),
                    alignment: Alignment.center,
                    child: Icon(
                        val(data, 'video').isNotEmpty
                            ? Icons.play_circle_outline
                            : Icons.favorite_outline,
                        size: 34,
                        color: plum))),
        Positioned(
            top: 6,
            left: 6,
            child: _storyLabel(wish
                ? 'Bekleyen dilek'
                : data['verified'] == true
                    ? 'Doğrulandı'
                    : 'İyilik')),
        Positioned(
            top: 3,
            right: 3,
            child: FutureBuilder<bool>(
                future: adminFuture,
                builder: (c, s) {
                  if (!(member && (val(data, 'uid') == uid || s.data == true)))
                    return const SizedBox.shrink();
                  return Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: SizedBox(
                          width: 32,
                          height: 32,
                          child: IconButton(
                              tooltip: 'Sil / yayından kaldır',
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.delete_outline,
                                  size: 19, color: plum),
                              onPressed: () =>
                                  _removeStory(c, kind, id, data))));
                })),
      ])),
      _ReactionBar(
          kind: kind,
          id: id,
          extra: IconButton(
              tooltip: wish ? 'Destek ol' : 'Paylaş',
              padding: EdgeInsets.zero,
              icon: Icon(
                  wish
                      ? Icons.volunteer_activism_outlined
                      : Icons.share_outlined,
                  size: 20,
                  color: plum),
              onPressed:
                  wish ? detail : () => go(c, _ShareStory.post(id, data)))),
      InkWell(
          onTap: () => go(c, _Profile(val(data, 'uid'))),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 2, 9, 4),
              child: Text(val(data, 'name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      color: plum,
                      fontWeight: FontWeight.w700)))),
      InkWell(
          onTap: detail,
          child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 8),
              child: Text(val(data, 'text'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.2)))),
    ]));
  }
}

class _CompactDetail extends StatelessWidget {
  const _CompactDetail(this.id, this.wish);
  final String id;
  final bool wish;
  @override
  Widget build(BuildContext c) => page(
      'Paylaşım',
      StreamBuilder<DocumentSnapshot<Data>>(
          stream: col(wish ? 'wishes' : 'posts').doc(id).snapshots(),
          builder: (c, s) {
            if (s.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            final d = s.data?.data();
            if (s.hasError || d == null || val(d, 'status') != 'published')
              return emptyBox('Bu paylaşım artık görünmüyor.');
            return ListView(children: [
              _Story(id: id, data: d, wish: wish),
              if (wish) _ReactionBar(kind: 'wishes', id: id),
              if (!wish)
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: button(
                        'Paylaş', () => go(c, _ShareStory.post(id, d)),
                        icon: Icons.share_outlined)),
              FutureBuilder<bool>(
                  future: admin(),
                  builder: (c, s) => member &&
                          (val(d, 'uid') == uid || s.data == true)
                      ? TextButton.icon(
                          onPressed: () =>
                              _removeStory(c, wish ? 'wishes' : 'posts', id, d),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Paylaşımı kaldır'))
                      : const SizedBox.shrink()),
            ]);
          }));
}

class _SocialPeople extends StatelessWidget {
  const _SocialPeople(this.id, {required this.followers});
  final String id;
  final bool followers;
  @override
  Widget build(BuildContext c) => page(
        followers ? 'Takipçilerim' : 'Takip ettiklerim',
        StreamBuilder<QuerySnapshot<Data>>(
          stream: col(followers ? 'followers' : 'following')
              .doc(id)
              .collection('items')
              .limit(500)
              .snapshots(),
          builder: (c, s) {
            if (s.hasError) return errorBox();
            if (s.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            final docs = s.data?.docs ?? <Doc>[];
            if (docs.isEmpty)
              return emptyBox(followers
                  ? 'Henüz takipçin yok.'
                  : 'Henüz kimseyi takip etmiyorsun.');
            return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (c, i) => FutureBuilder<DocumentSnapshot<Data>>(
                      future: col('profiles').doc(docs[i].id).get(),
                      builder: (c, p) {
                        final d = p.data?.data();
                        if (d == null) return const SizedBox.shrink();
                        return ListTile(
                            leading: avatar(val(d, 'name')),
                            title: Text(val(d, 'name')),
                            subtitle: Text(val(d, 'city')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => go(c, _Profile(docs[i].id)));
                      },
                    ));
          },
        ),
      );
}

class _ShareStory extends StatefulWidget {
  const _ShareStory.demo(this.demoIndex)
      : postId = '',
        data = const {};
  const _ShareStory.post(this.postId, this.data) : demoIndex = null;
  final int? demoIndex;
  final String postId;
  final Data data;
  @override
  State<_ShareStory> createState() => _ShareStoryState();
}

class _ShareStoryState extends State<_ShareStory> {
  final _capture = GlobalKey();
  final _shareButton = GlobalKey();
  bool _ready = false;
  bool _busy = false;
  bool _failed = false;
  bool _prepared = false;
  bool _allowed = false;
  bool get _demo => widget.demoIndex != null;
  String get _image =>
      _demo ? _demoAsset(widget.demoIndex!) : val(widget.data, 'photo');
  String get _title =>
      _demo ? demos[widget.demoIndex!].$3 : 'Bir iyiliğe ortak ol';
  String get _text =>
      _demo ? demos[widget.demoIndex!].$4 : val(widget.data, 'text');
  String get _author => _demo ? '' : val(widget.data, 'name');
  ImageProvider<Object> get _provider {
    if (_demo) {
      return AssetImage(_image);
    }
    return NetworkImage(_image);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) return;
    _prepared = true;
    _load();
  }

  Future<void> _load() async {
    bool fail = false;
    if (_image.isNotEmpty) {
      try {
        await precacheImage(_provider, context, onError: (_, __) {
          fail = true;
        });
      } catch (_) {
        fail = true;
      }
    }
    if (mounted)
      setState(() {
        _ready = true;
        _failed = fail;
      });
  }

  Future<void> _send() async {
    if (_busy || !_ready || !_allowed) return;
    setState(() => _busy = true);
    try {
      if (!_demo) {
        final latest = await col('posts')
            .doc(widget.postId)
            .get(const GetOptions(source: Source.server));
        final d = latest.data();
        if (d == null ||
            val(d, 'status') != 'published' ||
            d['consent'] != true ||
            val(d, 'photo') != val(widget.data, 'photo') ||
            val(d, 'text') != val(widget.data, 'text')) {
          if (mounted)
            toast(context,
                'Bu paylaşım değişmiş veya yayından kaldırılmış. Akışı yenile.');
          return;
        }
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _capture.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      if (boundary == null || box == null || !box.hasSize)
        throw StateError('Paylaşım görseli hazır değil');
      final shot = await boundary.toImage(pixelRatio: 3);
      final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
      shot.dispose();
      if (bytes == null) throw StateError('Görsel oluşturulamadı');
      if (!mounted) return;
      final origin = box.localToGlobal(Offset.zero) & box.size;
      await Share.shareXFiles([
        XFile.fromData(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
            mimeType: 'image/png')
      ],
          fileNameOverrides: [
            'diledigin_iyilik.png'
          ],
          text: _demo
              ? 'Dilediğin · Temsili iyilik hikâyesi. İyilik birlikte güzel.'
              : 'Dilediğin — İyilik birlikte güzel.',
          sharePositionOrigin: origin);
    } catch (_) {
      if (mounted) toast(context, 'Paylaşım oluşturulamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => page(
      'Paylaşım',
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Paylaşım ön izlemesi',
            textAlign: TextAlign.center,
            style:
                TextStyle(fontWeight: FontWeight.w600, color: Colors.black54)),
        const SizedBox(height: 12),
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: RepaintBoundary(
                    key: _capture,
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: ColoredBox(
                            color: Colors.white,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_image.isNotEmpty && !_failed)
                                    AspectRatio(
                                        aspectRatio: 1.25,
                                        child: Image(
                                            image: _provider,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Center(
                                                    child: Icon(Icons
                                                        .image_not_supported_outlined))))
                                  else
                                    Container(
                                        height: 130,
                                        color: const Color(0xffeee4ed),
                                        alignment: Alignment.center,
                                        child: const Icon(
                                            Icons.favorite_outline,
                                            size: 64,
                                            color: plum)),
                                  Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (_demo)
                                              const Padding(
                                                  padding: EdgeInsets.only(
                                                      bottom: 6),
                                                  child: Text('TEMSİLİ HİKÂYE',
                                                      style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color:
                                                              Colors.black54))),
                                            Text(_title,
                                                style: const TextStyle(
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w800,
                                                    color: plum)),
                                            if (_author.isNotEmpty)
                                              Text(_author,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      color: Colors.black54,
                                                      fontSize: 13)),
                                            const SizedBox(height: 8),
                                            Text(_text,
                                                maxLines: 5,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 15,
                                                    height: 1.35,
                                                    color: ink)),
                                          ])),
                                  Container(
                                      color: plum,
                                      padding: const EdgeInsets.all(16),
                                      child: const Column(children: [
                                        Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.favorite_border,
                                                  color: Colors.white,
                                                  size: 28),
                                              SizedBox(width: 6),
                                              Text('Dilediğin',
                                                  style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 27,
                                                      fontWeight:
                                                          FontWeight.w800))
                                            ]),
                                        SizedBox(height: 3),
                                        Text('İyilik birlikte güzel.',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 14)),
                                      ])),
                                ])))))),
        const SizedBox(height: 14),
        const Text(
            'WhatsApp, Instagram, TikTok, Facebook veya cihazındaki diğer uygulamalar.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54)),
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _allowed,
            onChanged:
                _busy ? null : (v) => setState(() => _allowed = v ?? false),
            title: Text(
                _demo
                    ? 'Bu hikâyenin temsili olduğunu biliyorum.'
                    : 'Dış paylaşım için fotoğraftaki kişilerin izni var.',
                style: const TextStyle(fontSize: 13))),
        KeyedSubtree(
            key: _shareButton,
            child: button(_busy ? 'Hazırlanıyor…' : 'Paylaş',
                _ready && !_busy && _allowed ? _send : null,
                icon: Icons.share_outlined)),
      ]));
}

class _Demo extends StatelessWidget {
  const _Demo(this.i);
  final int i;
  @override
  Widget build(BuildContext context) {
    final d = demos[i];
    return Container(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 10),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
              leading: avatar(d.$1),
              title: Text(d.$1,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${d.$2} · Temsili'),
              trailing: d.$5 ? const Icon(Icons.favorite, color: plum) : null),
          photo(
              'assets/diledigin_v3/story_${(i + 1).toString().padLeft(2, '0')}.jpg',
              asset: true),
          Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.$3,
                        style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: ink)),
                    const SizedBox(height: 6),
                    Text(d.$4, style: const TextStyle(height: 1.4))
                  ]))
        ]));
  }
}

class _Story extends StatelessWidget {
  const _Story({required this.id, required this.data, required this.wish});
  final String id;
  final Data data;
  final bool wish;
  @override
  Widget build(BuildContext c) {
    final owner = val(data, 'uid');
    final name = val(data, 'name');
    final ref = col(wish ? 'wishes' : 'posts').doc(id);
    return Container(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 10),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
              leading: InkWell(
                  onTap: () => go(c, _Profile(owner)), child: avatar(name)),
              title: InkWell(
                  onTap: () => go(c, _Profile(owner)),
                  child: Text(name,
                      style: const TextStyle(fontWeight: FontWeight.bold))),
              subtitle: Text('${val(data, 'city')} · ${date(data)}'),
              trailing: PopupMenuButton<String>(
                  onSelected: (s) async {
                    if (s == 'report')
                      await report(c, wish ? 'wishes' : 'posts', id);
                    if (s == 'block' && requireLogin(c))
                      await action(c, () async {
                        await col('blocks')
                            .doc(uid)
                            .collection('items')
                            .doc(owner)
                            .set({'createdAt': now});
                      }, 'Kullanıcı gizlendi.');
                  },
                  itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'report', child: Text('Bildir')),
                        if (owner != uid)
                          const PopupMenuItem(
                              value: 'block', child: Text('Kullanıcıyı gizle'))
                      ])),
          if (val(data, 'photo').isNotEmpty) photo(val(data, 'photo')),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (data['verified'] == true)
                      const Text('✓ Doğrulanmış iyilik',
                          style: TextStyle(
                              color: plum, fontWeight: FontWeight.w700)),
                    Text(val(data, 'text'),
                        style: const TextStyle(
                            fontSize: 16, height: 1.5, color: ink)),
                    if (val(data, 'chainFrom').isNotEmpty)
                      TextButton.icon(
                          onPressed: () =>
                              go(c, _Chain(val(data, 'chainFrom'))),
                          icon: const Icon(Icons.link),
                          label:
                              const Text('İyilik zincirinin önceki halkası')),
                    if (val(data, 'video').isNotEmpty)
                      TextButton.icon(
                          onPressed: () => play(c, val(data, 'video')),
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Videoyu izle')),
                  ])),
          if (wish)
            Padding(
                padding: const EdgeInsets.all(12),
                child: button(
                    'Bu hayale ortak ol',
                    owner == uid
                        ? null
                        : () async {
                            if (!requireLogin(c)) return;
                            final s = await ask(c, 'Nasıl destek olabilirsin?',
                                'Örneğin ulaşım, bilet veya zaman ayırma...');
                            if (s == null || !c.mounted) return;
                            await action(c, () async {
                              final p = await col('profiles').doc(uid).get();
                              if (!p.exists) {
                                if (c.mounted)
                                  toast(c, 'Önce profilini oluştur.');
                                return;
                              }
                              await ref.collection('offers').doc(uid).set({
                                'uid': uid,
                                'name': val(p.data()!, 'name'),
                                'text': s,
                                'status': 'pending',
                                'createdAt': now
                              });
                            }, 'Destek teklifin yönetim onayına gönderildi.');
                          },
                    icon: Icons.volunteer_activism_outlined))
          else
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  _Like(ref),
                  StreamBuilder<QuerySnapshot<Data>>(
                      stream: ref.collection('comments').limit(200).snapshots(),
                      builder: (c, s) => TextButton.icon(
                          onPressed: () => go(c, _Comments(id)),
                          icon: const Icon(Icons.chat_bubble_outline),
                          label: Text('${s.data?.size ?? 0}'))),
                  const Spacer(),
                  IconButton(
                      tooltip: 'İyilik zincirine katıl',
                      icon: const Icon(Icons.link),
                      onPressed: () {
                        if (requireLogin(c))
                          go(c, _Compose(wish: false, chainFrom: id));
                      }),
                ]))
        ]));
  }
}

class _Chain extends StatelessWidget {
  const _Chain(this.id);
  final String id;
  @override
  Widget build(BuildContext c) => page(
      'İyilik zinciri',
      StreamBuilder<DocumentSnapshot<Data>>(
          stream: col('posts').doc(id).snapshots(),
          builder: (c, s) {
            if (s.hasError || s.data?.data() == null)
              return emptyBox('Bu hikâye artık görünmüyor.');
            return ListView(
                children: [_Story(id: id, data: s.data!.data()!, wish: false)]);
          }));
}

class _Like extends StatelessWidget {
  const _Like(this.ref);
  final DocumentReference<Data> ref;
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot<Data>>(
      stream: ref.collection('likes').limit(1000).snapshots(),
      builder: (c, s) {
        final docs = s.data?.docs ?? [];
        final liked = docs.any((d) => d.id == uid);
        return TextButton.icon(
            icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                color: liked ? Colors.pink : plum),
            label: Text('${docs.length}${docs.length == 1000 ? '+' : ''}'),
            onPressed: () async {
              if (!requireLogin(c)) return;
              await action(c, () async {
                final r = ref.collection('likes').doc(uid);
                if ((await r.get()).exists) {
                  await r.delete();
                } else {
                  await r.set({'createdAt': now});
                }
              });
            });
      });
}

class _Comments extends StatefulWidget {
  const _Comments(this.id, {this.kind = 'posts'});
  final String id;
  final String kind;
  @override
  State<_Comments> createState() => _CommentsState();
}

class _CommentsState extends State<_Comments> {
  final ctrl = TextEditingController();
  bool busy = false;
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  CollectionReference<Data> get comments =>
      col(widget.kind).doc(widget.id).collection('comments');
  @override
  Widget build(BuildContext c) => page(
      'Yorumlar',
      Column(children: [
        Expanded(
            child: StreamBuilder<QuerySnapshot<Data>>(
                stream: comments.limit(200).snapshots(),
                builder: (c, s) {
                  if (s.hasError) return errorBox();
                  return ListView(children: [
                    for (final d in sorted(s.data?.docs ?? []))
                      ListTile(
                          leading: avatar(val(d.data(), 'name')),
                          title: Text(val(d.data(), 'name')),
                          subtitle: Text(val(d.data(), 'text')),
                          trailing: IconButton(
                              icon: Icon(val(d.data(), 'uid') == uid
                                  ? Icons.delete_outline
                                  : Icons.flag_outlined),
                              onPressed: () => val(d.data(), 'uid') == uid
                                  ? action(c, () => d.reference.delete())
                                  : report(
                                      c,
                                      'comments',
                                      widget.kind +
                                          '/' +
                                          widget.id +
                                          '/' +
                                          d.id)))
                  ]);
                })),
        SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                      child: TextField(
                          controller: ctrl,
                          maxLength: 500,
                          decoration: const InputDecoration(
                              hintText: 'Bir yorum yaz…', counterText: ''))),
                  IconButton(
                      icon: const Icon(Icons.send),
                      onPressed: busy
                          ? null
                          : () async {
                              if (!requireLogin(c) || ctrl.text.trim().isEmpty)
                                return;
                              setState(() => busy = true);
                              await action(c, () async {
                                final p = await col('profiles').doc(uid).get();
                                if (!p.exists) {
                                  if (c.mounted)
                                    toast(c, 'Önce profilini oluştur.');
                                  return;
                                }
                                await comments.add({
                                  'uid': uid,
                                  'name': val(p.data()!, 'name'),
                                  'text': ctrl.text.trim(),
                                  'createdAt': now
                                });
                                ctrl.clear();
                              });
                              if (mounted) setState(() => busy = false);
                            })
                ])))
      ]));
}

class _Compose extends StatefulWidget {
  const _Compose({required this.wish, this.chainFrom = ''});
  final bool wish;
  final String chainFrom;
  @override
  State<_Compose> createState() => _ComposeState();
}

class _ComposeState extends State<_Compose> {
  final text = TextEditingController();
  final city = TextEditingController();
  XFile? pic, video;
  bool agree = false, busy = false;
  @override
  void dispose() {
    text.dispose();
    city.dispose();
    super.dispose();
  }

  Future<void> pick(bool v) async {
    await action(context, () async {
      final picker = ImagePicker();
      final x = v
          ? await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(seconds: 60))
          : await picker.pickImage(
              source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (mounted && x != null)
        setState(() {
          if (v) {
            video = x;
          } else {
            pic = x;
          }
        });
    });
  }

  Future<String> upload(XFile? x, String id, bool v) async {
    if (x == null) return '';
    final size = await x.length();
    if (size > (v ? 30 : 8) * 1024 * 1024) throw Exception('size');
    final ext = x.name.split('.').last.toLowerCase();
    final types = v
        ? {'mp4': 'video/mp4', 'mov': 'video/quicktime', 'm4v': 'video/mp4'}
        : {
            'jpg': 'image/jpeg',
            'jpeg': 'image/jpeg',
            'png': 'image/png',
            'webp': 'image/webp'
          };
    if (!types.containsKey(ext)) throw Exception('format');
    final r = FirebaseStorage.instance
        .ref('diledigin_v3_media/$uid/$id/${v ? 'video' : 'photo'}.$ext');
    await r.putData(
        await x.readAsBytes(), SettableMetadata(contentType: types[ext]));
    return r.getDownloadURL();
  }

  Future<void> submit() async {
    if (!requireLogin(context) || !agree || busy || text.text.trim().isEmpty)
      return;
    if (city.text.trim().isEmpty) {
      toast(context, 'Şehrini yaz.');
      return;
    }
    setState(() => busy = true);
    await action(context, () async {
      final p = await col('profiles').doc(uid).get();
      if (!p.exists) {
        if (mounted) {
          toast(context, 'Önce Dilek Kutusu profilini oluştur.');
          await go(context, _EditProfile());
        }
        return;
      }
      final ref = col(widget.wish ? 'wishes' : 'posts').doc();
      final a = await upload(pic, ref.id, false);
      final b = await upload(video, ref.id, true);
      await ref.set({
        'uid': uid,
        'name': val(p.data()!, 'name'),
        'city': city.text.trim(),
        'text': text.text.trim(),
        'photo': a,
        'video': b,
        'status': 'pending',
        'verified': false,
        'chainFrom': widget.chainFrom,
        'createdAt': now,
        'consent': true
      });
      if (mounted) {
        toast(context, 'Gönderildi. Yönetim onayından sonra yayımlanacak.');
        Navigator.pop(context);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) => page(
      widget.wish ? 'Bir dileğim var' : 'İyiliğini paylaş',
      ListView(padding: const EdgeInsets.all(20), children: [
        heading(widget.wish
            ? 'Hayalini bizimle paylaş.'
            : 'Bir iyilik, başka bir iyiliğe ilham olsun.'),
        const SizedBox(height: 10),
        Text(
            widget.wish
                ? 'Belki biz, belki bir gönüllü, belki de hiç tanımadığın biri hayalini gerçekleştirmene yardımcı olabilir.'
                : 'Yaptığın iyiliği kendi sözlerinle anlat. Fotoğraftaki kişilerin paylaşım iznini al.',
            style: const TextStyle(fontSize: 16, height: 1.5)),
        const SizedBox(height: 24),
        field(text,
            widget.wish ? 'İçinden geldiği gibi yaz…' : 'İyiliğini anlat…',
            lines: 7, max: 4000),
        field(city, 'Şehir', max: 50),
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: busy ? null : () => pick(false),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(
                      pic == null ? 'Fotoğraf ekle' : 'Fotoğraf seçildi'))),
          const SizedBox(width: 8),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: busy ? null : () => pick(true),
                  icon: const Icon(Icons.videocam_outlined),
                  label: Text(video == null ? 'Video ekle' : 'Video seçildi')))
        ]),
        if (pic != null || video != null)
          TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                        pic = null;
                        video = null;
                      }),
              child: const Text('Ekleri kaldır')),
        const Text(
            'İsteğe bağlı. Fotoğraf en fazla 8 MB; video en fazla 30 MB. Kamuya açık paylaşımda adres, telefon veya hassas bilgi kullanma.',
            style: TextStyle(color: Colors.black54, fontSize: 12)),
        CheckboxListTile(
            value: agree,
            onChanged: busy ? null : (b) => setState(() => agree = b ?? false),
            title: const Text(
                'İçeriğin yayımlanmasını onaylıyorum ve görünen kişilerden izin aldım.'),
            controlAffinity: ListTileControlAffinity.leading),
        button(
            busy
                ? 'Gönderiliyor…'
                : widget.wish
                    ? 'Dileğimi gönder'
                    : 'İyiliğimi paylaş',
            busy || !agree ? null : submit,
            icon: Icons.send_outlined),
      ]));
}

class _EditProfile extends StatefulWidget {
  const _EditProfile({this.initial = const {}});
  final Data initial;
  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  late final name = TextEditingController(text: val(widget.initial, 'name'));
  late final city = TextEditingController(text: val(widget.initial, 'city'));
  late final bio = TextEditingController(text: val(widget.initial, 'bio'));
  late bool business = widget.initial['business'] == true;
  bool saving = false;
  @override
  void dispose() {
    name.dispose();
    city.dispose();
    bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => page(
      'Profilini düzenle',
      ListView(padding: const EdgeInsets.all(20), children: [
        heading('İyiliğe kendi adınla katıl.'),
        const SizedBox(height: 16),
        field(name, 'Görünen ad veya işletme adı'),
        field(city, 'Şehir', max: 50),
        field(bio, 'Kendini tanıt', max: 400, lines: 4),
        SwitchListTile(
            value: business,
            onChanged: (b) => setState(() => business = b),
            title: const Text('İşletme profili')),
        const Text(
            'Bu bilgiler diğer kullanıcılara görünür. Telefon ve açık adres paylaşma.'),
        const SizedBox(height: 16),
        button(
            'Kaydet',
            saving
                ? null
                : () async {
                    if (name.text.trim().isEmpty || city.text.trim().isEmpty)
                      return;
                    setState(() => saving = true);
                    await action(c, () async {
                      await col('profiles').doc(uid).set({
                        'name': name.text.trim(),
                        'city': city.text.trim(),
                        'bio': bio.text.trim(),
                        'business': business
                      });
                      if (c.mounted) Navigator.pop(c);
                    });
                    if (mounted) setState(() => saving = false);
                  },
            icon: Icons.check)
      ]));
}

class _Profile extends StatelessWidget {
  const _Profile(this.id);
  final String id;
  @override
  Widget build(BuildContext c) => page(
      'Profil',
      StreamBuilder<DocumentSnapshot<Data>>(
          stream: col('profiles').doc(id).snapshots(),
          builder: (c, s) {
            if (s.hasError) return errorBox();
            if (s.connectionState == ConnectionState.waiting)
              return const Center(child: CircularProgressIndicator());
            final p = s.data?.data();
            final own = id == uid;
            if (p == null)
              return Center(
                  child: own
                      ? button(
                          'Profil oluştur', () => go(c, const _EditProfile()),
                          icon: Icons.person_add)
                      : const Text('Profil bulunamadı.'));
            return ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                avatar(val(p, 'name'), radius: 39),
                const SizedBox(width: 15),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      heading(val(p, 'name')),
                      Text(val(p, 'city')),
                      if (p['business'] == true)
                        StreamBuilder<DocumentSnapshot<Data>>(
                            stream: col('partners').doc(id).snapshots(),
                            builder: (c, s) => Text(
                                s.data?.exists == true
                                    ? '✓ İyilik Ortağı'
                                    : 'İşletme profili',
                                style: const TextStyle(
                                    color: plum, fontWeight: FontWeight.w600)))
                    ]))
              ]),
              const SizedBox(height: 12),
              Text(val(p, 'bio')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: StreamBuilder<QuerySnapshot<Data>>(
                        stream: col('followers')
                            .doc(id)
                            .collection('items')
                            .limit(1000)
                            .snapshots(),
                        builder: (c, s) => Text('${s.data?.size ?? 0} takipçi',
                            textAlign: TextAlign.center,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)))),
                Expanded(
                    child: StreamBuilder<QuerySnapshot<Data>>(
                        stream: col('following')
                            .doc(id)
                            .collection('items')
                            .limit(1000)
                            .snapshots(),
                        builder: (c, s) => Text('${s.data?.size ?? 0} takip',
                            textAlign: TextAlign.center,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)))),
              ]),
              const SizedBox(height: 12),
              if (own) ...[
                button('Profili düzenle', () => go(c, _EditProfile(initial: p)),
                    icon: Icons.edit_outlined),
                TextButton(
                    onPressed: () => go(c, const _MyItems()),
                    child: const Text('Paylaşımlarım ve dileklerim')),
                TextButton(
                    onPressed: () => go(c, const _Blocked()),
                    child: const Text('Gizlenen kullanıcılar'))
              ] else
                StreamBuilder<DocumentSnapshot<Data>>(
                    stream: member
                        ? col('following')
                            .doc(uid)
                            .collection('items')
                            .doc(id)
                            .snapshots()
                        : null,
                    builder: (c, s) => button(
                            s.data?.exists == true
                                ? 'Takibi bırak'
                                : 'Takip et', () async {
                          if (!requireLogin(c)) return;
                          await action(c, () async {
                            final a = col('following')
                                .doc(uid)
                                .collection('items')
                                .doc(id);
                            final b = col('followers')
                                .doc(id)
                                .collection('items')
                                .doc(uid);
                            final batch = _db.batch();
                            if ((await a.get()).exists) {
                              batch.delete(a);
                              batch.delete(b);
                            } else {
                              batch.set(a, {'createdAt': now});
                              batch.set(b, {'createdAt': now});
                            }
                            await batch.commit();
                          });
                        }, icon: Icons.person_add_alt_1)),
              const Divider(),
              heading('Gerçekleştirdiği iyilikler'),
              StreamBuilder<QuerySnapshot<Data>>(
                  stream: col('posts')
                      .where('status', isEqualTo: 'published')
                      .limit(200)
                      .snapshots(),
                  builder: (c, s) {
                    if (s.hasError) return errorBox();
                    final list = sorted(s.data?.docs ?? [])
                        .where((d) => val(d.data(), 'uid') == id)
                        .toList();
                    return Column(children: [
                      if (list.isEmpty)
                        emptyBox('Henüz yayımlanmış iyilik yok.'),
                      for (final d in list)
                        _Story(id: d.id, data: d.data(), wish: false)
                    ]);
                  })
            ]);
          }));
}

class _Blocked extends StatelessWidget {
  const _Blocked();
  @override
  Widget build(BuildContext c) => page(
      'Gizlenen kullanıcılar',
      StreamBuilder<QuerySnapshot<Data>>(
          stream: col('blocks').doc(uid).collection('items').snapshots(),
          builder: (c, s) => ListView(children: [
                for (final d in s.data?.docs ?? [])
                  FutureBuilder<DocumentSnapshot<Data>>(
                      future: col('profiles').doc(d.id).get(),
                      builder: (c, p) => ListTile(
                          title: Text(val(p.data?.data() ?? {}, 'name')),
                          trailing: TextButton(
                              onPressed: () =>
                                  action(c, () => d.reference.delete()),
                              child: const Text('Gizlemeyi kaldır'))))
              ])));
}

class _MyItems extends StatelessWidget {
  const _MyItems();
  @override
  Widget build(BuildContext c) => page(
      'Paylaşımlarım ve dileklerim',
      ListView(children: [
        for (final k in ['posts', 'wishes'])
          section(
              k == 'posts' ? 'İyiliklerim' : 'Dileklerim',
              StreamBuilder<QuerySnapshot<Data>>(
                  stream: col(k).where('uid', isEqualTo: uid).snapshots(),
                  builder: (c, s) {
                    if (s.hasError) return errorBox();
                    return Column(children: [
                      for (final d in sorted(s.data?.docs ?? []))
                        ListTile(
                            title: Text(val(d.data(), 'text'),
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(const {
                                  'pending': 'İnceleniyor',
                                  'published': 'Yayında',
                                  'rejected': 'Yayımlanmadı',
                                  'withdrawn': 'Geri çekildi',
                                  'fulfilled': 'Gerçekleşti'
                                }[val(d.data(), 'status')] ??
                                ''),
                            trailing: val(d.data(), 'status') == 'withdrawn'
                                ? null
                                : IconButton(
                                    tooltip: 'Geri çek',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => action(c, () async {
                                          await d.reference
                                              .update({'status': 'withdrawn'});
                                          for (final k in ['photo', 'video']) {
                                            final url = val(d.data(), k);
                                            if (url.isNotEmpty)
                                              await FirebaseStorage.instance
                                                  .refFromURL(url)
                                                  .delete();
                                          }
                                        }, 'Geri çekildi.')),
                            onTap: k == 'wishes'
                                ? () => go(c, _Offers(d.id))
                                : null)
                    ]);
                  }))
      ]));
}

class _Offers extends StatelessWidget {
  const _Offers(this.id);
  final String id;
  @override
  Widget build(BuildContext c) => page(
      'Hayale ortak olanlar',
      StreamBuilder<QuerySnapshot<Data>>(
          stream: col('wishes').doc(id).collection('offers').snapshots(),
          builder: (c, s) {
            if (s.hasError) return errorBox();
            return ListView(children: [
              for (final d in s.data?.docs ?? [])
                ListTile(
                    title: Text(val(d.data(), 'name')),
                    subtitle: Text('${val(d.data(), 'text')}\n${const {
                          'pending': 'İnceleniyor',
                          'accepted': 'Onaylandı',
                          'declined': 'Uygun bulunmadı'
                        }[val(d.data(), 'status')] ?? ''}'))
            ]);
          }));
}

class _Community extends StatelessWidget {
  const _Community();
  @override
  Widget build(BuildContext c) => page(
      'İyilik topluluğu',
      ListView(padding: const EdgeInsets.all(16), children: [
        heading('Haftanın iyilik çağrısı'),
        StreamBuilder<DocumentSnapshot<Data>>(
            stream: col('community').doc('weekly').snapshots(),
            builder: (c, s) => Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(val(s.data?.data() ?? {}, 'text').isEmpty
                        ? 'Bir büyüğümüze zaman ayıralım.'
                        : val(s.data!.data()!, 'text'))))),
        button('Ben de iyilik yapmak istiyorum', () {
          if (requireLogin(c)) go(c, const _Compose(wish: false));
        }, icon: Icons.volunteer_activism),
        const SizedBox(height: 24),
        heading('Ayın iyilik kahramanları'),
        const Text('Yönetim tarafından doğrulanan ve duyurulan üç gönüllü.'),
        StreamBuilder<QuerySnapshot<Data>>(
            stream: col('posts')
                .where('status', isEqualTo: 'published')
                .limit(1000)
                .snapshots(),
            builder: (c, s) {
              final n = DateTime.now();
              final first = DateTime(n.year, n.month);
              final counts = <String, int>{};
              final names = <String, String>{};
              for (final d in s.data?.docs ?? []) {
                final p = d.data();
                if (p['verified'] == true && !stamp(p).isBefore(first)) {
                  final u = val(p, 'uid');
                  counts[u] = (counts[u] ?? 0) + 1;
                  names[u] = val(p, 'name');
                }
              }
              final ranking = counts.entries.toList()
                ..sort((a, b) {
                  final cmp = b.value.compareTo(a.value);
                  return cmp == 0 ? a.key.compareTo(b.key) : cmp;
                });
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    const Text('Bu ayın doğrulanmış iyilikleri',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    if (ranking.isEmpty)
                      const Text('Henüz doğrulanmış iyilik yok.'),
                    for (final e in ranking.take(3))
                      ListTile(
                          leading:
                              const Icon(Icons.favorite_outline, color: plum),
                          title: Text(names[e.key] ?? ''),
                          trailing: Text('${e.value} iyilik'),
                          onTap: () => go(c, _Profile(e.key))),
                    if ((s.data?.size ?? 0) >= 1000)
                      const Text('Geçici ön liste: ilk 1.000 kayıt.')
                  ]);
            }),
        const Divider(),
        StreamBuilder<DocumentSnapshot<Data>>(
            stream: col('community').doc('awards').snapshots(),
            builder: (c, s) {
              final d = s.data?.data() ?? {};
              return Column(children: [
                for (int i = 1; i <= 3; i++)
                  ListTile(
                      leading: Icon(Icons.emoji_events,
                          color: i == 1 ? gold : Colors.grey),
                      title: Text(val(d, 'winner$i').isEmpty
                          ? 'Henüz açıklanmadı'
                          : val(d, 'winner$i')),
                      subtitle: Text(val(d, 'gift$i'))),
                if (val(d, 'period').isNotEmpty) Text(val(d, 'period'))
              ]);
            })
      ]));
}

class DilekYonetimPage extends StatelessWidget {
  const DilekYonetimPage({super.key});
  @override
  Widget build(BuildContext c) => FutureBuilder<bool>(
      future: admin(),
      builder: (c, s) {
        if (s.connectionState == ConnectionState.waiting)
          return page(
              'Yönetim', const Center(child: CircularProgressIndicator()));
        if (s.data != true)
          return page(
              'Yönetim', emptyBox('Bu bölüm yönetici yetkisi gerektirir.'));
        return DefaultTabController(
            length: 4,
            child: Scaffold(
                appBar: AppBar(
                    title: const Text('Dilek yönetimi'),
                    bottom: const TabBar(isScrollable: true, tabs: [
                      Tab(text: 'İyilikler'),
                      Tab(text: 'Dilekler'),
                      Tab(text: 'Bildirimler'),
                      Tab(text: 'Topluluk')
                    ])),
                body: const TabBarView(children: [
                  _Moderate('posts'),
                  _Moderate('wishes'),
                  _Reports(),
                  _AdminCommunity()
                ])));
      });
}

class _Moderate extends StatelessWidget {
  const _Moderate(this.kind);
  final String kind;
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot<Data>>(
      stream: col(kind).limit(250).snapshots(),
      builder: (c, s) {
        if (s.hasError) return errorBox();
        return ListView(padding: const EdgeInsets.all(12), children: [
          for (final d in sorted(s.data?.docs ?? []))
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                              '${val(d.data(), 'name')} · ${val(d.data(), 'status')}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          Text(val(d.data(), 'text')),
                          if (val(d.data(), 'photo').isNotEmpty)
                            photo(val(d.data(), 'photo')),
                          if (val(d.data(), 'video').isNotEmpty)
                            TextButton(
                                onPressed: () =>
                                    play(c, val(d.data(), 'video')),
                                child: const Text('Video')),
                          Wrap(spacing: 6, children: [
                            TextButton(
                                onPressed: val(d.data(), 'status') ==
                                        'withdrawn'
                                    ? null
                                    : () => action(
                                        c,
                                        () => d.reference
                                            .update({'status': 'published'})),
                                child: const Text('Yayımla')),
                            TextButton(
                                onPressed: () => action(
                                    c,
                                    () => d.reference
                                        .update({'status': 'rejected'})),
                                child: const Text('Kaldır')),
                            if (kind == 'posts')
                              TextButton(
                                  onPressed: () => action(
                                      c,
                                      () => d.reference.update({
                                            'verified':
                                                d.data()['verified'] != true
                                          })),
                                  child: Text(d.data()['verified'] == true
                                      ? 'Doğrulamayı kaldır'
                                      : 'Doğrula')),
                            if (kind == 'posts')
                              FutureBuilder<DocumentSnapshot<Data>>(
                                  future: col('profiles')
                                      .doc(val(d.data(), 'uid'))
                                      .get(),
                                  builder: (c, p) => p.data
                                              ?.data()?['business'] ==
                                          true
                                      ? StreamBuilder<DocumentSnapshot<Data>>(
                                          stream: col('partners')
                                              .doc(val(d.data(), 'uid'))
                                              .snapshots(),
                                          builder: (c, s) => TextButton(
                                              onPressed: () =>
                                                  action(c, () async {
                                                    final ref = col('partners')
                                                        .doc(val(
                                                            d.data(), 'uid'));
                                                    if (s.data?.exists ==
                                                        true) {
                                                      await ref.delete();
                                                    } else {
                                                      await ref.set(
                                                          {'createdAt': now});
                                                    }
                                                  }),
                                              child: Text(s.data?.exists == true
                                                  ? 'Ortak rozetini kaldır'
                                                  : 'İyilik Ortağı yap')))
                                      : const SizedBox.shrink()),
                            if (kind == 'wishes') ...[
                              TextButton(
                                  onPressed: () => go(c, _ManageOffers(d.id)),
                                  child: const Text('Gönüllüler')),
                              TextButton(
                                  onPressed: () => action(
                                      c,
                                      () => d.reference
                                          .update({'status': 'fulfilled'})),
                                  child: const Text('Gerçekleşti'))
                            ]
                          ])
                        ])))
        ]);
      });
}

class _ManageOffers extends StatelessWidget {
  const _ManageOffers(this.id);
  final String id;
  @override
  Widget build(BuildContext c) => page(
      'Gönüllü destekleri',
      StreamBuilder<QuerySnapshot<Data>>(
          stream: col('wishes').doc(id).collection('offers').snapshots(),
          builder: (c, s) => ListView(children: [
                if (s.hasError) errorBox(),
                for (final d in s.data?.docs ?? [])
                  ListTile(
                      title: Text(val(d.data(), 'name')),
                      subtitle: Text(
                          '${val(d.data(), 'text')} · ${val(d.data(), 'status')}'),
                      trailing: Wrap(children: [
                        IconButton(
                            tooltip: 'Onayla',
                            icon: const Icon(Icons.check),
                            onPressed: () => action(
                                c,
                                () => d.reference
                                    .update({'status': 'accepted'}))),
                        IconButton(
                            tooltip: 'Reddet',
                            icon: const Icon(Icons.close),
                            onPressed: () => action(
                                c,
                                () =>
                                    d.reference.update({'status': 'declined'})))
                      ]))
              ])));
}

class _Reports extends StatelessWidget {
  const _Reports();
  @override
  Widget build(BuildContext c) => StreamBuilder<QuerySnapshot<Data>>(
      stream: col('reports').limit(200).snapshots(),
      builder: (c, s) => ListView(children: [
            if (s.hasError) errorBox(),
            for (final d in sorted(s.data?.docs ?? []))
              ListTile(
                  title: Text(val(d.data(), 'reason')),
                  subtitle: Text(
                      '${val(d.data(), 'kind')} · ${val(d.data(), 'targetId')}'),
                  trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        await action(c, () async {
                          if (v == 'remove') {
                            final k = val(d.data(), 'kind');
                            final id = val(d.data(), 'targetId');
                            if (k == 'comments') {
                              final parts = id.split('/');
                              if (parts.length == 2) {
                                await col('posts')
                                    .doc(parts[0])
                                    .collection('comments')
                                    .doc(parts[1])
                                    .delete();
                              } else if (parts.length == 3 &&
                                  const ['posts', 'wishes', 'demo_reactions']
                                      .contains(parts[0])) {
                                await col(parts[0])
                                    .doc(parts[1])
                                    .collection('comments')
                                    .doc(parts[2])
                                    .delete();
                              }
                            } else if (k == 'posts' || k == 'wishes') {
                              await col(k)
                                  .doc(id)
                                  .update({'status': 'rejected'});
                            }
                          }
                          await d.reference.delete();
                        });
                      },
                      itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'remove', child: Text('İçeriği kaldır')),
                            PopupMenuItem(
                                value: 'dismiss',
                                child: Text('Bildirimi kapat'))
                          ]))
          ]));
}

class _AdminCommunity extends StatefulWidget {
  const _AdminCommunity();
  @override
  State<_AdminCommunity> createState() => _AdminCommunityState();
}

class _AdminCommunityState extends State<_AdminCommunity> {
  final week = TextEditingController(), period = TextEditingController();
  final winners = List.generate(3, (_) => TextEditingController());
  final gifts = List.generate(3, (_) => TextEditingController());
  @override
  void dispose() {
    week.dispose();
    period.dispose();
    for (final c in [...winners, ...gifts]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        heading('Haftanın çağrısı'),
        field(week, 'Çağrı', lines: 3, max: 500),
        button(
            'Çağrıyı yayımla',
            () => action(
                c,
                () => col('community')
                    .doc('weekly')
                    .set({'text': week.text.trim()}),
                'Kaydedildi.')),
        const SizedBox(height: 20),
        heading('Ayın kahramanları'),
        field(period, 'Ay / yıl', max: 50),
        for (int i = 0; i < 3; i++) ...[
          field(winners[i], '${i + 1}. gönüllü'),
          field(gifts[i], '${i + 1}. ödül')
        ],
        button(
            'Sonuçları yayımla',
            () => action(
                c,
                () => col('community').doc('awards').set({
                      'period': period.text.trim(),
                      for (int i = 0; i < 3; i++)
                        'winner${i + 1}': winners[i].text.trim(),
                      for (int i = 0; i < 3; i++)
                        'gift${i + 1}': gifts[i].text.trim()
                    }),
                'Kaydedildi.'))
      ]);
}
