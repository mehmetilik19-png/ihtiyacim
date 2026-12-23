import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// DILEK_KUTUSU_FULL_V1 - App uses the existing Firebase app and Auth session.
const _adminEmail = 'mehmetilik19@gmail.com';
const _purple = Color(0xFF6343AC);
FirebaseFirestore get _db => FirebaseFirestore.instance;
CollectionReference<Map<String, dynamic>> get _requests =>
    _db.collection('dilek_requests');
CollectionReference<Map<String, dynamic>> get _public =>
    _db.collection('dilek_public');
CollectionReference<Map<String, dynamic>> get _offers =>
    _db.collection('dilek_offers');
CollectionReference<Map<String, dynamic>> get _reports =>
    _db.collection('dilek_reports');

bool _admin(User? u) => u != null && u.emailVerified &&
    u.email?.toLowerCase() == _adminEmail;
String _str(Map<String, dynamic> d, String k) => (d[k] ?? '').toString();
String _status(String s) => const {
  'pending': 'İnceleniyor', 'published': 'Gönüllü bekliyor',
  'matched': 'Hazırlanıyor', 'delivered': 'Teslim onayı bekleniyor',
  'confirmed': 'Teslim onaylandı', 'fulfilled': 'Gerçekleşti',
  'rejected': 'Uygun bulunmadı', 'withdrawn': 'Geri çekildi',
  'accepted': 'Kabul edildi', 'declined': 'Kabul edilmedi',
}[s] ?? s;
int _time(Map<String, dynamic> d) {
  final t = d['createdAt'];
  return t is Timestamp ? t.millisecondsSinceEpoch : 0;
}
List<QueryDocumentSnapshot<Map<String, dynamic>>> _sorted(
    QuerySnapshot<Map<String, dynamic>> s) =>
    s.docs.toList()..sort((a,b) => _time(b.data()).compareTo(_time(a.data())));
void _notice(BuildContext c, String message) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(message)));
String _error(Object e) {
  if (e is FirebaseException && e.code == 'permission-denied') {
    return 'Erişim izni yok. Oturumunu ve Firebase kurallarını kontrol et.';
  }
  return 'İşlem tamamlanamadı. İnternet bağlantını kontrol edip yeniden dene.';
}

Future<String?> _ask(BuildContext context, String title, String hint,
    {String initial = '', String action = 'Onayla', int max = 1000}) async {
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Form(key: form, child: TextFormField(
          controller: controller, minLines: 3, maxLines: 7,
          maxLength: max, decoration: InputDecoration(hintText: hint),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Bir açıklama yaz.' : null,
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Vazgeç')),
          FilledButton(onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(dialog, controller.text.trim());
          }, child: Text(action)),
        ],
      ),
    );
  } finally { controller.dispose(); }
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(title), content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Onayla')),
      ],
    )) ?? false;

class DilekKutusuPage extends StatelessWidget {
  const DilekKutusuPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.userChanges(),
    builder: (context, snapshot) {
      final user = snapshot.data;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (user == null || user.isAnonymous) {
        return Scaffold(appBar: AppBar(title: const Text('Dilek Kutusu')),
          body: const Center(child: Padding(padding: EdgeInsets.all(24),
            child: Text('Dilek göndermek ve gönüllü olmak için hesabına giriş yap.', textAlign: TextAlign.center))));
      }
      return _WishHome(key: ValueKey(user.uid), user: user);
    },
  );
}

class _WishHome extends StatefulWidget {
  const _WishHome({super.key, required this.user});
  final User user;
  @override
  State<_WishHome> createState() => _WishHomeState();
}

class _WishHomeState extends State<_WishHome> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _publish = false;
  bool _busy = false;
  Set<String> _hidden = {};
  late final String _hideKey = 'dilek_hide_${widget.user.uid}';
  static const examples = [
    ('Bir bisikletim olsun', 'Arkadaşlarımla bisiklete binmek istiyorum.', Icons.pedal_bike_rounded),
    ('Anneme sürpriz yapmak', 'Ona güzel bir doğum günü yaşatmak istiyorum.', Icons.cake_outlined),
    ('Denizi ilk kez görmek', 'Hayatımda hiç deniz görmedim.', Icons.waves_rounded),
    ('Gitar öğrenmek', 'Sevdiğim şarkıları çalabilmek istiyorum.', Icons.music_note_rounded),
    ('Bir maç izlemek', 'Takımımı tribünden izlemek istiyorum.', Icons.sports_soccer_rounded),
    ('Çalışma masam olsun', 'Kendi küçük çalışma köşemi yapmak istiyorum.', Icons.desk_rounded),
  ];
  @override
  void initState() { super.initState(); _loadHidden(); }
  Future<void> _loadHidden() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) setState(() => _hidden = (p.getStringList(_hideKey) ?? []).toSet());
    } catch (_) { /* Local hiding remains available for this session. */ }
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _requests.add({
        'ownerUid': widget.user.uid,
        'text': _controller.text.trim(),
        'allowPublish': _publish,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      _controller.clear();
      setState(() => _publish = false);
      _notice(context, 'Dileğin incelemeye gönderildi.');
    } catch (e) {
      if (mounted) _notice(context, _error(e));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _volunteer(String id) async {
    if (_busy) return;
    final message = await _ask(context, 'Nasıl destek olabilirsin?',
      'Verebileceğin eşya, hizmet veya deneyimi yaz. Telefon ve adres paylaşma.',
      action: 'Başvur', max: 1000);
    if (message == null || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await _offers.doc('${id}_${widget.user.uid}').set({
        'wishId': id, 'volunteerUid': widget.user.uid, 'message': message,
        'status': 'pending', 'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _notice(context, 'Gönüllü başvurun yönetime iletildi.');
    } catch (e) {
      if (mounted) _notice(context, _error(e));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _report(String id) async {
    final reason = await _ask(context, 'Dileği bildir', 'Sorunu yaz. Kişisel bilgi ekleme.', action: 'Bildir', max: 500);
    if (reason == null || !mounted) return;
    try {
      await _reports.doc('${id}_${widget.user.uid}').set({
        'wishId': id, 'reporterUid': widget.user.uid, 'reason': reason,
        'status': 'pending', 'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) _notice(context, 'Bildirimin yönetim tarafından incelenecek.');
    } catch (e) { if (mounted) _notice(context, _error(e)); }
  }

  Future<void> _hide(String id, String author) async {
    setState(() => _hidden.add(author.isEmpty ? id : author));
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_hideKey, _hidden.toList());
    } catch (_) { /* Still hidden in current session. */ }
  }
  Future<void> _clearHidden() async {
    setState(() => _hidden.clear());
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_hideKey);
    } catch (_) {}
  }

  Future<void> _withdraw(String id) async {
    if (_busy) return;
    final yes = await _confirm(context, 'Dileği geri çek',
        'Dileğin ve varsa herkese açık paylaşımı kaldırılacak.');
    if (!yes || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final batch = _db.batch();
      batch.update(_requests.doc(id), {'status': 'withdrawn'});
      batch.delete(_public.doc(id));
      await batch.commit();
      if (mounted) _notice(context, 'Dileğin geri çekildi.');
    } catch (e) { if (mounted) _notice(context, _error(e)); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _received(String id) async {
    if (_busy) return;
    if (!await _confirm(context, 'Dileğin gerçekleşti mi?', 'Yalnızca gerçekten teslim aldıysan onayla.') || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await _requests.doc(id).update({'status': 'confirmed'});
      if (mounted) _notice(context, 'Teslim onayın yönetime ulaştı.');
    } catch (e) { if (mounted) _notice(context, _error(e)); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      backgroundColor: const Color(0xFFF8F6FC),
      appBar: AppBar(
        title: const Text('Dilek Kutusu'),
        actions: [
          IconButton(tooltip: 'Gizlenenleri geri göster', onPressed: _clearHidden, icon: const Icon(Icons.visibility_outlined)),
          if (widget.user.email?.toLowerCase() == _adminEmail)
            IconButton(tooltip: 'Dilek yönetimi', icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DilekYonetimPage()))),
        ],
        bottom: const TabBar(isScrollable: true, tabs: [
          Tab(text: 'Dileğim'), Tab(text: 'Gönüllü ol'),
          Tab(text: 'Dileklerim'), Tab(text: 'Gerçekleşen'),
        ]),
      ),
      body: TabBarView(children: [
        _compose(), _feed(false), _mine(), _feed(true),
      ]),
    ),
  );

  Widget _compose() => ListView(padding: const EdgeInsets.all(18), children: [
    Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF342263), Color(0xFF7950BC)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(26),
      ),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFD58A), size: 42),
        SizedBox(height: 16),
        Text('Senin dileğin ne?', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
        SizedBox(height: 10),
        Text('Belki Dilediğin ailesi olarak biz, belki de gönüllü bir iyiliksever senin hayalini gerçekleştirir.', style: TextStyle(color: Colors.white, fontSize: 16, height: 1.5)),
      ]),
    ),
    const SizedBox(height: 22),
    const Text('Dileğini özgürce yaz', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    const Text('Dileğinin makul ve gerçekleştirilebilir olmasına özen göstermeni rica ediyoruz. Adres, telefon, kimlik ve hassas bilgilerini yazma. Çocukların başvuruları velileri aracılığıyla yapılmalıdır.'),
    const SizedBox(height: 14),
    Form(key: _form, child: TextFormField(
      controller: _controller, minLines: 5, maxLines: 10, maxLength: 4000,
      decoration: InputDecoration(hintText: 'Benim dileğim...', filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)),
      validator: (v) => (v ?? '').trim().isEmpty ? 'Dileğini yaz.' : null,
    )),
    CheckboxListTile(
      contentPadding: EdgeInsets.zero, value: _publish,
      onChanged: _busy ? null : (v) => setState(() => _publish = v ?? false),
      title: const Text('Dileğim gönüllülere de gösterilebilir.'),
      subtitle: const Text('İsteğe bağlıdır. Seçmezsen sadece yönetim görür.'),
    ),
    FilledButton.icon(
      style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
      onPressed: _busy ? null : _send,
      icon: const Icon(Icons.send_rounded),
      label: Text(_busy ? 'Gönderiliyor...' : 'Dileğimi Gönder'),
    ),
    const SizedBox(height: 10),
    const Text('Dilek göndermek ücretsizdir. Dileğin gerçekleşmesi garanti edilmez.', textAlign: TextAlign.center),
  ]);

  Widget _feed(bool done) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    stream: _public.where('status', isEqualTo: done ? 'fulfilled' : 'published').limit(100).snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error(snapshot.error!), textAlign: TextAlign.center)));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final docs = _sorted(snapshot.data!).where((d) => !_hidden.contains(d.id) && !_hidden.contains(_str(d.data(),'authorKey'))).toList();
      if (docs.isEmpty) {
        if (done) return const Center(child: Text('Henüz paylaşılmış gerçekleşen dilek yok.'));
        return ListView(padding: const EdgeInsets.all(18), children: [
          const Text('Henüz gösterilecek dilek yok.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Aşağıdakiler yalnızca temsili örnekler; gerçek başvuru değildir.'),
          for (final e in examples) Card(child: ListTile(
            leading: CircleAvatar(child: Icon(e.$3)), title: Text(e.$1), subtitle: Text(e.$2),
          )),
        ]);
      }
      return ListView(padding: const EdgeInsets.all(14), children: [
        for (final d in docs) Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(done ? Icons.check_circle : Icons.auto_awesome, color: done ? Colors.green : _purple),
              const SizedBox(width: 8), Expanded(child: Text(done ? 'Gerçekleşti' : 'Gönüllü bekliyor', style: const TextStyle(fontWeight: FontWeight.bold))),
              PopupMenuButton<String>(
                onSelected: (v) { if (v == 'report') { _report(d.id); } else { _hide(d.id, _str(d.data(),'authorKey')); } },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'report', child: Text('Bildir')),
                  PopupMenuItem(value: 'hide', child: Text('Bu kullanıcının dileklerini gizle')),
                ],
              ),
            ]),
            const SizedBox(height: 10),
            Text(_str(d.data(),'text'), style: const TextStyle(fontSize: 17, height: 1.4)),
            if (done) ...[
              const SizedBox(height: 12), Text('Gerçekleştiren: ${_str(d.data(),'provider')}', style: const TextStyle(fontWeight: FontWeight.w600)),
            ] else ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(onPressed: _busy ? null : () => _volunteer(d.id),
                icon: const Icon(Icons.volunteer_activism), label: const Text('Bu dileği gerçekleştirmek istiyorum')),
            ],
          ])),
        ),
      ]);
    },
  );

  Widget _mine() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Dileklerim', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: _requests.where('ownerUid', isEqualTo: widget.user.uid).limit(100).snapshots(),
      builder: (context, s) {
        if (s.hasError) return Text(_error(s.error!));
        if (!s.hasData) return const LinearProgressIndicator();
        if (s.data!.docs.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('Henüz dilek göndermedin.'));
        return Column(children: [
          for (final d in _sorted(s.data!)) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_status(_str(d.data(),'status')), style: const TextStyle(fontWeight: FontWeight.bold, color: _purple)),
            const SizedBox(height: 6), Text(_str(d.data(),'text')),
            if (_str(d.data(),'status') == 'delivered')
              FilledButton(onPressed: _busy ? null : () => _received(d.id), child: const Text('Dileğim gerçekleşti')),
            if (!['withdrawn','rejected'].contains(_str(d.data(),'status')))
              TextButton(onPressed: _busy ? null : () => _withdraw(d.id), child: const Text('Dileği geri çek / paylaşımı kaldır')),
          ]))),
        ]);
      },
    ),
    const SizedBox(height: 24),
    const Text('Gönüllü başvurularım', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: _offers.where('volunteerUid', isEqualTo: widget.user.uid).limit(100).snapshots(),
      builder: (context, s) {
        if (s.hasError) return Text(_error(s.error!));
        if (!s.hasData) return const LinearProgressIndicator();
        if (s.data!.docs.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('Henüz gönüllü başvurun yok.'));
        return Column(children: [
          for (final d in _sorted(s.data!)) Card(child: ListTile(title: Text(_str(d.data(),'message')), subtitle: Text(_status(_str(d.data(),'status'))))),
        ]);
      },
    ),
  ]);
}

class DilekYonetimPage extends StatelessWidget {
  const DilekYonetimPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.userChanges(),
    builder: (context, snapshot) {
      final user = snapshot.data;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (!_admin(user)) {
        return Scaffold(appBar: AppBar(title: const Text('Dilek Yönetimi')),
          body: Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              const Text('Bu alan yalnızca doğrulanmış yönetici hesabına açıktır.', textAlign: TextAlign.center),
              if (user?.email?.toLowerCase() == _adminEmail) ...[
                TextButton(onPressed: () async {
                  try {
                    await user!.sendEmailVerification();
                    if (context.mounted) _notice(context, 'Doğrulama e-postası gönderildi.');
                  } catch (e) { if (context.mounted) _notice(context, _error(e)); }
                }, child: const Text('Doğrulama e-postası gönder')),
                TextButton(onPressed: () async {
                  try {
                    await user!.reload();
                    await FirebaseAuth.instance.currentUser?.getIdToken(true);
                  } catch (e) { if (context.mounted) _notice(context, _error(e)); }
                }, child: const Text('E-postamı doğruladım, yenile')),
              ],
            ],
          ))));
      }
      return const _AdminDashboard();
    },
  );
}

class _AdminDashboard extends StatefulWidget {
  const _AdminDashboard();
  @override
  State<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<_AdminDashboard> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(appBar: AppBar(title: const Text('Dilek Yönetimi'),
      bottom: const TabBar(tabs: [Tab(text: 'Dilekler'), Tab(text: 'Bildirimler')])),
      body: TabBarView(children: [
        Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: DropdownButtonFormField<String>(
            value: _filter,
            decoration: const InputDecoration(labelText: 'Durum', border: OutlineInputBorder()),
            items: ['all','pending','published','matched','delivered','confirmed','fulfilled','withdrawn','rejected']
                .map((s) => DropdownMenuItem(value: s, child: Text(s == 'all' ? 'Tümü' : _status(s)))).toList(),
            onChanged: (s) => setState(() => _filter = s ?? 'all'),
          )),
          Expanded(child: StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
            stream: (_filter == 'all' ? _requests : _requests.where('status', isEqualTo: _filter)).limit(200).snapshots(),
            builder: (context, s) {
              if (s.hasError) return Center(child: Text(_error(s.error!)));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              if (s.data!.docs.isEmpty) return const Center(child: Text('Bu durumda dilek yok.'));
              return ListView(padding: const EdgeInsets.all(12), children: [
                for (final d in _sorted(s.data!)) Card(child: ListTile(
                  title: Text(_str(d.data(),'text'), maxLines: 3, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${_status(_str(d.data(),'status'))} · ${d.data()['allowPublish'] == true ? 'Paylaşım izinli' : 'Özel'}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _AdminWish(id: d.id))),
                )),
              ]);
            },
          )),
        ]),
        StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
          stream: _reports.where('status', isEqualTo: 'pending').limit(100).snapshots(),
          builder: (context, s) {
            if (s.hasError) return Center(child: Text(_error(s.error!)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            if (s.data!.docs.isEmpty) return const Center(child: Text('Bekleyen bildirim yok.'));
            return ListView(padding: const EdgeInsets.all(12), children: [
              for (final d in _sorted(s.data!)) Card(child: ListTile(
                title: Text(_str(d.data(),'reason')), subtitle: Text('Dilek: ${_str(d.data(),'wishId')}'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _AdminWish(id: _str(d.data(),'wishId')))),
                trailing: IconButton(icon: const Icon(Icons.check), tooltip: 'İncelendi olarak kapat',
                  onPressed: () async {
                    if (!await _confirm(context,'Bildirimi kapat','İçeriği kontrol ettiysen kapat.')) return;
                    try { await d.reference.update({'status':'reviewed'}); }
                    catch (e) { if (context.mounted) _notice(context,_error(e)); }
                  }),
              )),
            ]);
          },
        ),
      ]),
    ),
  );
}

class _AdminWish extends StatefulWidget {
  const _AdminWish({required this.id});
  final String id;
  @override
  State<_AdminWish> createState() => _AdminWishState();
}
class _AdminWishState extends State<_AdminWish> {
  bool _busy = false;
  Future<void> _run(Future<void> Function() op) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await op();
      if (mounted) _notice(context, 'İşlem kaydedildi.');
    } catch (e) {
      if (mounted) _notice(context, e is StateError ? e.message.toString() : _error(e));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _publish(Map<String,dynamic> data) async {
    final safe = await _ask(context, 'Yayın metnini kontrol et', 'Kişisel ve hassas bilgileri kaldır.',
      initial: _str(data,'text'), action: 'Yayınla', max: 4000);
    if (safe == null || !mounted) return;
    if (!await _confirm(context, 'Yayın onayı', 'Bu metni üyeler görecek. Kişisel bilgi içermediğini kontrol ettin mi?') || !mounted) return;
    await _run(() => _db.runTransaction<void>((tx) async {
      final req = _requests.doc(widget.id);
      final r = (await tx.get(req)).data();
      if (r == null || r['status'] != 'pending' || r['allowPublish'] != true) {
        throw StateError('Dilek artık yayınlanamaz.');
      }
      final aliasRef = _db.collection('dilek_aliases').doc(_str(r,'ownerUid'));
      final alias = await tx.get(aliasRef);
      final key = _str(alias.data() ?? {}, 'key');
      final author = key.isEmpty ? _db.collection('dilek_aliases').doc().id : key;
      if (key.isEmpty) tx.set(aliasRef, {'key': author});
      tx.update(req, {'status':'published'});
      tx.set(_public.doc(widget.id), {
        'text': safe, 'authorKey': author, 'status':'published',
        'provider':'', 'createdAt':FieldValue.serverTimestamp(),
      });
    }));
  }

  Future<void> _match({String? offerId}) async {
    if (!await _confirm(context, 'Dileği üstlen', offerId == null
      ? 'Dilediğin ailesi tarafından gerçekleştirilecek.'
      : 'Bu gönüllü başvurusunu seçmek istiyor musun?') || !mounted) return;
    await _run(() => _db.runTransaction<void>((tx) async {
      final req = _requests.doc(widget.id);
      final pub = _public.doc(widget.id);
      final r = (await tx.get(req)).data();
      final p = await tx.get(pub);
      final offer = offerId == null ? null : _offers.doc(offerId);
      final o = offer == null ? null : (await tx.get(offer)).data();
      if (r == null || !['pending','published'].contains(r['status'])) throw StateError('Dilek artık üstlenilemez.');
      if (offer != null && (o == null || o['wishId'] != widget.id || o['status'] != 'pending' || r['status'] != 'published' || !p.exists)) {
        throw StateError('Başvuru artık seçilemez.');
      }
      final provider = offer == null ? 'Dilediğin' : 'Gönüllü';
      tx.update(req, {'status':'matched','provider':provider, if (offer != null) 'offerId':offer.id});
      if (p.exists) tx.update(pub, {'status':'matched','provider':provider});
      if (offer != null) tx.update(offer, {'status':'accepted'});
    }));
  }

  Future<void> _transition(String from, String to) async {
    if (!await _confirm(context, _status(to),
      to == 'delivered' ? 'Dilek gerçekten teslim edildiyse devam et. Dilek sahibinin onayı beklenecek.'
      : 'Dilek sahibinin teslim onayı alındı. Kaydı tamamla.') || !mounted) return;
    await _run(() => _db.runTransaction<void>((tx) async {
      final req = _requests.doc(widget.id);
      final pub = _public.doc(widget.id);
      final r = (await tx.get(req)).data();
      final p = await tx.get(pub);
      if (r == null || r['status'] != from) throw StateError('Dileğin durumu değişmiş.');
      tx.update(req, {'status':to});
      if (to == 'fulfilled' && p.exists) tx.update(pub, {'status':'fulfilled'});
    }));
  }

  Future<void> _remove(bool complete) async {
    if (!await _confirm(context, 'Yayından kaldır', 'Herkese açık metin kaldırılacak.') || !mounted) return;
    await _run(() => _db.runTransaction<void>((tx) async {
      final req = _requests.doc(widget.id);
      final r = (await tx.get(req)).data();
      if (r == null || r['status'] == 'withdrawn') throw StateError('Bu dilek artık işlem görmüyor.');
      if (!complete && ['pending','published'].contains(r['status'])) {
        tx.update(req, {'status':'rejected'});
      }
      tx.delete(_public.doc(widget.id));
    }));
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Dilek Detayı')),
    body: StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
      stream: _requests.doc(widget.id).snapshots(),
      builder: (context,s) {
        if (s.hasError) return Center(child: Text(_error(s.error!)));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final d = s.data!.data();
        if (d == null) return const Center(child: Text('Dilek bulunamadı.'));
        final status = _str(d,'status');
        return ListView(padding: const EdgeInsets.all(18), children: [
          Text(_status(status), style: const TextStyle(color:_purple,fontSize:20,fontWeight:FontWeight.bold)),
          const SizedBox(height:10),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Text(_str(d,'text'), style: const TextStyle(fontSize:17)))),
          const SizedBox(height:8),
          Text(d['allowPublish'] == true ? 'Gönüllülere paylaşım izni var.' : 'Özel dilek: yalnızca yönetim.'),
          SelectableText('Kullanıcı hesabı: ${_str(d,'ownerUid')}'),
          if (_str(d,'provider').isNotEmpty) Text('Gerçekleştiren: ${_str(d,'provider')}'),
          const SizedBox(height:13),
          if (status == 'pending' && d['allowPublish'] == true)
            FilledButton(onPressed: _busy ? null : () => _publish(d), child: const Text('İncele ve yayınla')),
          if (['pending','published'].contains(status))
            FilledButton.tonal(onPressed: _busy ? null : () => _match(), child: const Text('Dilediğin olarak gerçekleştir')),
          if (status == 'matched')
            FilledButton(onPressed: _busy ? null : () => _transition('matched','delivered'), child: const Text('Teslim edildi')),
          if (status == 'confirmed')
            FilledButton(onPressed: _busy ? null : () => _transition('confirmed','fulfilled'), child: const Text('Gerçekleşti olarak tamamla')),
          if (status == 'delivered') const Text('Dilek sahibinin teslim onayı bekleniyor.'),
          if (!['withdrawn','rejected'].contains(status))
            OutlinedButton(onPressed: _busy ? null : () => _remove(status == 'fulfilled'),
              child: Text(['pending','published'].contains(status) ? 'Uygun bulma / kaldır' : 'Herkese açık paylaşımı kaldır')),
          const SizedBox(height: 22),
          const Text('Gönüllü başvuruları', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
            stream: _offers.where('wishId',isEqualTo:widget.id).limit(100).snapshots(),
            builder: (context,s) {
              if (s.hasError) return Text(_error(s.error!));
              if (!s.hasData) return const LinearProgressIndicator();
              if (s.data!.docs.isEmpty) return const Text('Henüz başvuru yok.');
              return Column(children: [
                for (final o in _sorted(s.data!)) Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_str(o.data(),'message')), const SizedBox(height:6),
                  Text(_status(_str(o.data(),'status'))), SelectableText('Gönüllü hesabı: ${_str(o.data(),'volunteerUid')}'),
                  if (status == 'published' && _str(o.data(),'status') == 'pending')
                    FilledButton.tonal(onPressed: _busy ? null : () => _match(offerId:o.id),child:const Text('Bu gönüllüyü seç')),
                  if (_str(o.data(),'status') == 'pending')
                    TextButton(onPressed: _busy ? null : () => _run(() => o.reference.update({'status':'declined'})),
                      child:const Text('Başvuruyu reddet')),
                ]))),
              ]);
            },
          ),
        ]);
      },
    ),
  );
}