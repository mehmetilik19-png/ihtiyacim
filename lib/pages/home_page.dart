import 'dart:convert';
import 'dart:typed_data';

import 'dilek_kutusu_page.dart';
import 'general_search_v8.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ihtiyacim/pages/notification_page.dart';
import 'package:ihtiyacim/features/admin/admin_menu_page.dart';
import '../models/ilan_model.dart';
import 'esya_ilan_detay_page.dart';
import 'can_dostum_detay_page.dart';

import 'esya_paylas_page.dart';
import 'market_page.dart';
import 'market_detay_page.dart';
import 'can_dostum_page.dart';
import 'nobetci_eczane_page.dart';
import 'gecerken_beni_de_al_page.dart';
import 'engelsiz_is_page.dart';
import 'ustam_page.dart';
import 'oyun_secim_page.dart';
import 'daily_wheel_page.dart';

import 'package:ihtiyacim/models/market_listing_model.dart';
import 'package:ihtiyacim/pages/profile_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  static const Color bgTop = Color(0xFFE5F3F1);
  static const Color bgMid = Color(0xFFF0F8F6);
  static const Color bgBottom = Color(0xFFE3F1EF);
  static const Color text = Color(0xFF0C1533);
  static const Color muted = Color(0xFF536569);
  static const Color accent = Color(0xFF007A80);
  static const Color accentDark = Color(0xFF005A65);
  static const Color card = Color(0xFFF7FCFB);
  static const Color cardInner = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const String _adminEmail = 'mehmetilik19@gmail.com';

  final TextEditingController _searchController = TextEditingController();

  int _selectedIndex = 0;
  bool _searching = false;
  bool _popupChecked = false;
  bool _hasNotification = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showAdminPopupIfNeeded();
    });
  }

  Future<void> _showAdminPopupIfNeeded() async {
    if (_popupChecked) return;
    _popupChecked = true;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('admin_ads')
          .where('active', isEqualTo: true)
          .where('display', isEqualTo: 'popup')
          .get();

      if (!mounted) return;
      if (snap.docs.isEmpty) return;

      final docs = snap.docs.toList();

      docs.sort((a, b) {
        final am = a.data();
        final bm = b.data();

        final ap = am['priority'] is int ? am['priority'] as int : 1;
        final bp = bm['priority'] is int ? bm['priority'] as int : 1;
        if (bp != ap) return bp.compareTo(ap);

        final ac = am['createdAt'] is int ? am['createdAt'] as int : 0;
        final bc = bm['createdAt'] is int ? bm['createdAt'] as int : 0;
        return bc.compareTo(ac);
      });

      for (final doc in docs) {
        final data = doc.data();
        final frequency = (data['frequency'] ?? 'once').toString();

        final canShow = await _canShowPopup(doc.id, frequency);
        if (!canShow) continue;

        if (!mounted) return;

        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => _AdminPopupAd(
            id: doc.id,
            data: data,
            onClose: () async {
              await _markPopupShown(doc.id, frequency);
              if (context.mounted) Navigator.pop(context);
            },
            onAction: () async {
              await _markPopupShown(doc.id, frequency);
              if (context.mounted) Navigator.pop(context);
              await _handleAdAction(data);
            },
          ),
        );

        break;
      }
    } catch (_) {}
  }

  Future<bool> _canShowPopup(String id, String frequency) async {
    if (frequency == 'always') return true;

    final prefs = await SharedPreferences.getInstance();

    if (frequency == 'once') {
      final closed = prefs.getBool('admin_popup_closed_$id') ?? false;
      return !closed;
    }

    final lastShown = prefs.getInt('admin_popup_last_$id') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;

    int waitMs = 0;

    if (frequency == '3h') {
      waitMs = 3 * 60 * 60 * 1000;
    } else if (frequency == '6h') {
      waitMs = 6 * 60 * 60 * 1000;
    } else if (frequency == '12h') {
      waitMs = 12 * 60 * 60 * 1000;
    } else if (frequency == 'daily') {
      waitMs = 24 * 60 * 60 * 1000;
    }

    return now - lastShown >= waitMs;
  }

  Future<void> _markPopupShown(String id, String frequency) async {
    if (frequency == 'always') return;

    final prefs = await SharedPreferences.getInstance();

    if (frequency == 'once') {
      await prefs.setBool('admin_popup_closed_$id', true);
    } else {
      await prefs.setInt(
        'admin_popup_last_$id',
        DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  Future<void> _handleAdAction(Map<String, dynamic> data) async {
    final actionType = (data['actionType'] ?? 'none').toString();
    final pageTarget = (data['pageTarget'] ?? '').toString();
    final targetValue = (data['targetValue'] ?? '').toString().trim();

    if (actionType == 'none') return;

    if (actionType == 'page') {
      if (!mounted) return;

      if (pageTarget == 'market') {
        _go(context, const MarketPage());
      } else if (pageTarget == 'free') {
        _go(context, EsyaPaylasPage());
      } else if (pageTarget == 'canDostum') {
        _go(context, CanDostumPage());
      } else if (pageTarget == 'eczane') {
        _go(context, const NobetciEczanePage());
      } else if (pageTarget == 'ustam') {
        _go(context, UstamPage());
      } else if (pageTarget == 'tarzim') {
        _go(context, const DilekKutusuPage());
      }

      return;
    }

    if (targetValue.isEmpty) return;

    Uri? uri;

    if (actionType == 'whatsapp') {
      final phone = targetValue.replaceAll(RegExp(r'[^0-9]'), '');
      if (phone.isEmpty) return;
      uri = Uri.parse('https://wa.me/$phone');
    } else if (actionType == 'web') {
      final link =
      targetValue.startsWith('http') ? targetValue : 'https://$targetValue';
      uri = Uri.parse(link);
    } else if (actionType == 'phone') {
      final phone = targetValue.replaceAll(RegExp(r'[^0-9+]'), '');
      if (phone.isEmpty) return;
      uri = Uri.parse('tel:$phone');
    }

    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _go(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _track(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(key) ?? 0;
    await prefs.setInt(key, current + 1);
  }

  bool _isAdmin() {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return email.toLowerCase() == _adminEmail.toLowerCase();
  }

  String _s(dynamic v) => (v ?? '').toString().trim();

  Future<void> _searchByCode() async {
    if (_searching) return;

    final rawCode = _searchController.text.trim();
    final code = rawCode.toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen ilan kodu girin')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _searching = true);

    try {
      if (code.startsWith('CD-')) {
        final id = rawCode.substring(3);

        if (id.isEmpty ||
            RegExp(r'[.#$\[\]/\x00-\x1F\x7F]').hasMatch(id)) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Geçersiz ilan kodu'),
            ),
          );
          return;
        }

        final canSnap = await FirebaseDatabase.instance
            .ref('can_dostum/items/$id')
            .get();

        if (!mounted) return;

        if (canSnap.exists && canSnap.value is Map) {
          final ilan = IlanModel.fromMap(
            id,
            Map<dynamic, dynamic>.from(
              canSnap.value as Map,
            ),
          );

          if (ilan.status == 'active') {
            _searchController.clear();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CanDostumDetayPage(
                  ilan: ilan,
                ),
              ),
            );
            return;
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aktif Can Dostum ilanı bulunamadı'),
          ),
        );
        return;
      }
      if (code.startsWith('UAV-')) {
        final id = rawCode.substring(4);

        if (id.isEmpty ||
            RegExp(r'[.#$\[\]/\x00-\x1F\x7F]').hasMatch(id)) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Geçersiz ilan kodu'),
            ),
          );
          return;
        }

        final esyaSnap = await FirebaseDatabase.instance
            .ref('esya_paylas/items/$id')
            .get();

        if (!mounted) return;

        if (esyaSnap.exists && esyaSnap.value is Map) {
          final ilan = IlanModel.fromMap(
            id,
            Map<dynamic, dynamic>.from(
              esyaSnap.value as Map,
            ),
          );

          if (ilan.status == 'active') {
            _searchController.clear();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EsyaIlanDetayPage(
                  ilan: ilan,
                ),
              ),
            );
            return;
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aktif eşya ilanı bulunamadı'),
          ),
        );
        return;
      }
      if (!code.startsWith('MKT-') || code.startsWith('MKT-V4-') || code.startsWith('MKT-CAT-')) {
        if (!mounted) return;
        Navigator.push(context,MaterialPageRoute(builder:(_)=>GeneralSearchV8(query:rawCode)));
        return;
      }
      final ref = FirebaseDatabase.instance.ref('market_listings');
      final snap = await ref.get();

      if (!snap.exists || snap.value is! Map) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Henüz market ilanı bulunamadı')),
        );
        return;
      }

      final raw = Map<dynamic, dynamic>.from(snap.value as Map);
      MarketListingModel? found;

      raw.forEach((key, value) {
        if (found != null) return;

        if (value is Map) {
          final map = Map<dynamic, dynamic>.from(value);
          final attrsRaw = map['attrs'];
          final attrs =
          attrsRaw is Map ? Map<dynamic, dynamic>.from(attrsRaw) : {};

          final ilanCode = _s(
            map['ilanCode'] ??
                attrs['ilanCode'] ??
                map['listingCode'] ??
                attrs['listingCode'] ??
                map['code'] ??
                attrs['code'],
          ).toUpperCase();

          final model = MarketListingModel.fromMap(key.toString(), map);
          final fallbackCode = model.ilanCode.toUpperCase();

          if (ilanCode == code || fallbackCode == code) {
            found = model;
          }
        }
      });

      if (!mounted) return;

      if (found == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$code kodlu ilan bulunamadı')),
        );
        return;
      }

      _searchController.clear();

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MarketDetayPage(item: found!),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Arama hatası: $e')),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  String _userName() {
    final user = FirebaseAuth.instance.currentUser;
    final display = user?.displayName?.trim() ?? '';

    if (display.isNotEmpty) {
      return display.split(' ').first;
    }

    final email = user?.email ?? '';
    if (email.contains('@')) {
      return email.split('@').first;
    }

    return 'Dostum';
  }

  @override
  Widget build(BuildContext context) {
    final items = <_HomeItem>[
      _HomeItem(
        title: 'Bir Hayalim',
        artwork: 'gift',
        icon: Icons.card_giftcard_rounded,
        onTap: () => _go(context, const DilekKutusuPage()),
      ),
      _HomeItem(
        title: 'Can\nDostum',
        artwork: 'paw',
        icon: Icons.pets_rounded,
        onTap: () async {
          await _track('can_dostum');
          if (!context.mounted) return;
          _go(context, CanDostumPage());
        },
      ),
      _HomeItem(
        title: 'Nöbetçi\nEczane',
        artwork: 'pharmacy',
        icon: Icons.local_pharmacy_rounded,
        onTap: () => _go(context, const NobetciEczanePage()),
      ),
      _HomeItem(
        title: 'Dilediğin\nDilediğinde',
        artwork: 'basket',
        icon: Icons.shopping_basket_rounded,
        onTap: () async {
          await _track('market');
          if (!context.mounted) return;
          _go(context, const MarketPage());
        },
      ),
      _HomeItem(
        title: 'Ustam',
        artwork: 'tools',
        icon: Icons.construction_rounded,
        onTap: () => _go(context, UstamPage()),
      ),
      _HomeItem(
        title: 'Yol\nArkadaşım',
        artwork: 'car',
        icon: Icons.directions_car_filled_rounded,
        onTap: () => _go(context, GecerkenBeniDeAlPage()),
      ),
      _HomeItem(
        title: 'Engelsiz İş',
        artwork: 'access',
        icon: Icons.accessible_forward_rounded,
        onTap: () => _go(context, const EngelsizIsPage()),
      ),
      _HomeItem(
        title: 'Eğlence',
        artwork: 'games',
        icon: Icons.sports_esports_rounded,
        onTap: () => _go(context, const OyunSecimPage()),
      ),
    ];

    return Scaffold(
      backgroundColor: HomePage.bgBottom,
      bottomNavigationBar: _BottomNav(
        selectedIndex: _selectedIndex,
        hasNotification: _hasNotification,
        onTap: (index) async {
          if (index == 0) {
            setState(() => _selectedIndex = 0);
            return;
          }
          setState(() {
            _selectedIndex = index;
            if (index == 3) _hasNotification = false;
          });

          final Widget page;
          if (index == 1) {
            page = const KesfetPage();
          } else if (index == 2) {
            // Mevcut + butonunun oyun seçimi işlevi korunur.
            page = const OyunSecimPage();
          } else if (index == 3) {
            page = const NotificationPage();
          } else {
            page = ProfilePage();
          }
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => page),
          );
          if (mounted) setState(() => _selectedIndex = 0);
        },
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [HomePage.bgTop, HomePage.bgMid, HomePage.bgBottom],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  _Header(
                    isAdmin: _isAdmin(),
                    userName: _userName(),
                    photoUrl: FirebaseAuth.instance.currentUser?.photoURL,
                    onAdminTap: () => _go(context, const AdminMenuPage()),
                    onProfileTap: () => _go(context, ProfilePage()),
                    onNotificationTap: () {
                      setState(() => _hasNotification = false);
                      _go(context, const NotificationPage());
                    },
                    onTodayTap: () => _go(
                      context,
                      const IhtiyacimdaBugunPage(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SearchBox(
                    controller: _searchController,
                    onSearch: _searchByCode,
                    searching: _searching,
                  ),
                  const SizedBox(height: 18),
                  _SurplusBanner(
                    onTap: () async {
                      await _track('esya');
                      if (!context.mounted) return;
                      _go(context, EsyaPaylasPage());
                    },
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tileWidth = constraints.maxWidth / 3;
                      return Wrap(
                        alignment: WrapAlignment.center,
                        runSpacing: 8,
                        children: [
                          for (final item in items)
                            SizedBox(
                              width: tileWidth,
                              child: _GridCard(item: item),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _AdminPopupAd extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;
  final VoidCallback onClose;
  final VoidCallback onAction;

  const _AdminPopupAd({
    required this.id,
    required this.data,
    required this.onClose,
    required this.onAction,
  });

  Color _color(String type) {
    switch (type) {
      case 'indirim':
        return const Color(0xFF14C76F);
      case 'yardim':
        return const Color(0xFFFF9800);
      case 'reklam':
        return const Color(0xFF7A4DFF);
      case 'acil':
        return const Color(0xFFD32F2F);
      default:
        return HomePage.accent;
    }
  }

  IconData _popupIcon(String style) {
    switch (style) {
      case 'heart':
        return Icons.favorite_rounded;
      case 'discount':
        return Icons.percent_rounded;
      case 'store':
        return Icons.storefront_rounded;
      case 'help':
        return Icons.volunteer_activism_rounded;
      case 'medicine':
        return Icons.local_pharmacy_rounded;
      default:
        return Icons.card_giftcard_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = (data['type'] ?? 'duyuru').toString();
    final effect = (data['effect'] ?? 'konfeti').toString();
    final popupStyle =
    (data['popupStyle'] ?? data['imageType'] ?? 'gift').toString();

    final title = (data['title'] ?? '').toString();
    final desc = (data['desc'] ?? '').toString();
    final buttonText = (data['buttonText'] ?? '').toString();

    final actionType = (data['actionType'] ?? 'none').toString();
    final hasAction = actionType != 'none';

    final color = _color(type);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              blurRadius: 30,
              offset: const Offset(0, 18),
              color: Colors.black.withOpacity(0.18),
            ),
          ],
        ),
        child: Stack(
          children: [
            if (effect == 'parlama')
              Positioned(
                right: -28,
                top: -28,
                child: Icon(
                  Icons.blur_on,
                  size: 110,
                  color: color.withOpacity(0.16),
                ),
              ),
            if (effect == 'neon')
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: color.withOpacity(0.45),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onClose,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.close_rounded,
                        color: Color(0xFF66708D),
                        size: 28,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 138,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 178,
                        height: 118,
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                      if (effect == 'konfeti') ...const [
                        Positioned(
                          top: 10,
                          left: 54,
                          child: _ConfettiDot(color: Color(0xFFFFB300)),
                        ),
                        Positioned(
                          top: 18,
                          right: 48,
                          child: _ConfettiDot(color: Color(0xFFFF5B91)),
                        ),
                        Positioned(
                          bottom: 25,
                          left: 42,
                          child: _ConfettiDot(color: Color(0xFF18C7E8)),
                        ),
                        Positioned(
                          bottom: 18,
                          right: 58,
                          child: _ConfettiDot(color: Color(0xFF14C76F)),
                        ),
                      ],
                      Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                              color: color.withOpacity(0.22),
                            ),
                          ],
                        ),
                        child: Icon(
                          _popupIcon(popupStyle),
                          color: color,
                          size: 54,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title.isEmpty ? 'Duyuru' : title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  desc,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HomePage.text,
                    fontSize: 14.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 1,
                        color: Colors.black.withOpacity(0.08),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(
                        Icons.favorite,
                        color: color,
                        size: 18,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 1,
                        color: Colors.black.withOpacity(0.08),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (hasAction) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: onAction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        elevation: 10,
                        shadowColor: color.withOpacity(0.35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            buttonText.isEmpty ? 'Devam Et' : buttonText,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextButton(
                  onPressed: onClose,
                  child: const Text(
                    'Kapat',
                    style: TextStyle(
                      color: HomePage.muted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfettiDot extends StatelessWidget {
  final Color color;

  const _ConfettiDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.7,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final bool isAdmin;
  final String userName;
  final String? photoUrl;
  final VoidCallback onAdminTap;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationTap;
  final VoidCallback onTodayTap;

  const _Header({
    required this.isAdmin,
    required this.userName,
    required this.photoUrl,
    required this.onAdminTap,
    required this.onProfileTap,
    required this.onNotificationTap,
    required this.onTodayTap,
  });

  void _menuAction(BuildContext context, String value) {
    switch (value) {
      case 'feedback':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OneriPage()),
        );
        break;
      case 'wheel':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DailyWheelPage()),
        );
        break;
      case 'today':
        onTodayTap();
        break;
      case 'admin':
        onAdminTap();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl?.trim() ?? '';
    return Column(
      children: [
        Row(
          children: [
            PopupMenuButton<String>(
              tooltip: 'Diğer seçenekler',
              icon: const Icon(Icons.more_horiz_rounded, color: HomePage.text),
              onSelected: (value) => _menuAction(context, value),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'feedback',
                  child: Text('Öneri ve geri bildirim'),
                ),
                const PopupMenuItem(
                  value: 'wheel',
                  child: Text('Günlük çark'),
                ),
                const PopupMenuItem(
                  value: 'today',
                  child: Text('Günün ilanları'),
                ),
                if (isAdmin)
                  const PopupMenuItem(
                    value: 'admin',
                    child: Text('Yönetici paneli'),
                  ),
              ],
            ),
            Expanded(
              child: Center(
                child: Semantics(
                  label: 'Dilediğin',
                  image: true,
                  child: const SizedBox(
                    width: 178,
                    height: 44,
                    child: _HomeArtwork(name: 'logo'),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Bildirimler',
              onPressed: onNotificationTap,
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: HomePage.text,
                size: 27,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            GestureDetector(
              onTap: onProfileTap,
              child: Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: Color(0xFFD2E9E6),
                  shape: BoxShape.circle,
                ),
                clipBehavior: Clip.antiAlias,
                child: photo.isEmpty
                    ? const Icon(Icons.person_rounded, color: HomePage.accent, size: 29)
                    : Image.network(
                        photo,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.person_rounded,
                          color: HomePage.accent,
                          size: 29,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Merhaba $userName',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: HomePage.text,
                  fontSize: 21,
                  height: 1.17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 4),
            // Önceki çark sayacı ve bağlantısı korunur.
            DailyWheelMiniButton(
              onTap: () => _menuAction(context, 'wheel'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSearch;
  final bool searching;

  const _SearchBox({
    required this.controller,
    required this.onSearch,
    required this.searching,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) {
        if (!searching) onSearch();
      },
      style: const TextStyle(color: HomePage.text, fontSize: 15),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFE8ECEE),
        hintText: 'İlan kodu veya ihtiyaç ara',
        hintStyle: const TextStyle(color: Color(0xFF515866), fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, color: HomePage.text),
        suffixIcon: searching
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : IconButton(
                tooltip: 'Ara',
                icon: const Icon(Icons.arrow_forward_rounded, color: HomePage.accent),
                onPressed: onSearch,
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: Color(0xFFCCD5D9)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: Color(0xFFCCD5D9)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: HomePage.accent, width: 1.5),
        ),
      ),
    );
  }
}

class _SurplusBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _SurplusBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'İhtiyaç Fazlası Eşya, hemen keşfet',
      child: Material(
        color: const Color(0xFFFFDFC0),
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 132),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFFFE9D4), Color(0xFFFFD6AA)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      width: constraints.maxWidth * .53,
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          colors: [Colors.transparent, Colors.white, Colors.white],
                          stops: [0, .13, 1],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: const _HomeArtwork(name: 'banner', fit: BoxFit.cover),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 15, 0, 15),
                      child: SizedBox(
                        width: constraints.maxWidth * .50,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'İhtiyaç\nFazlası Eşya',
                              style: TextStyle(
                                color: HomePage.text,
                                fontSize: 22,
                                height: 1.10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: HomePage.accent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Hemen Keşfet',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    SizedBox(width: 2),
                                    Icon(Icons.chevron_right_rounded,
                                        size: 18, color: Colors.white),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _GridCard extends StatelessWidget {
  final _HomeItem item;
  const _GridCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.title.replaceAll('\n', ' '),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 92,
                  height: 69,
                  child: _HomeArtwork(name: item.artwork, fallback: item.icon),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 42,
                  child: Center(
                    child: Text(
                      item.title,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: HomePage.text,
                        fontSize: 14,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final int selectedIndex;
  final bool hasNotification;
  final ValueChanged<int> onTap;

  const _BottomNav({
    required this.selectedIndex,
    required this.hasNotification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF8FCFB),
      child: SafeArea(
        top: false,
        child: Container(
          // Alt menü ekranı kaplamasın: içerik yüksekliği sabit tutulur.
          height: 76,
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFDCE9E7))),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: _BottomNavItem(
                  icon: Icons.home_rounded,
                  label: 'Ana Sayfa',
                  active: selectedIndex == 0,
                  onTap: () => onTap(0),
                ),
              ),
              Expanded(
                child: _BottomNavItem(
                  icon: Icons.search_rounded,
                  label: 'Keşfet',
                  active: selectedIndex == 1,
                  onTap: () => onTap(1),
                ),
              ),
              Expanded(
                child: Center(
                  heightFactor: 1,
                  child: Material(
                    color: HomePage.accent,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Oyun seçimi',
                      onPressed: () => onTap(2),
                      iconSize: 33,
                      padding: const EdgeInsets.all(9),
                      color: Colors.white,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _BottomNavItem(
                  icon: Icons.notifications_none_rounded,
                  label: 'Bildirimler',
                  active: selectedIndex == 3,
                  badge: hasNotification,
                  onTap: () => onTap(3),
                ),
              ),
              Expanded(
                child: _BottomNavItem(
                  icon: Icons.person_outline_rounded,
                  label: 'Profil',
                  active: selectedIndex == 4,
                  onTap: () => onTap(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool badge;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? HomePage.accent : HomePage.text;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: color, size: 26),
                if (badge)
                  Positioned(
                    right: -2,
                    top: -1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 30,
              height: 2,
              decoration: BoxDecoration(
                color: active ? HomePage.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class KesfetPage extends StatefulWidget {
  const KesfetPage({super.key});

  @override
  State<KesfetPage> createState() => _KesfetPageState();
}

class _KesfetPageState extends State<KesfetPage> {
  Map<String, int> data = {};

  final Map<String, _DiscoverItem> discoverItems = {
    'esya': _DiscoverItem(
      title: 'İhtiyaç Fazlası Eşya',
      subtitle:
      'En çok ilgilendiğin alanlardan biri. İhtiyaç fazlası eşyaları keşfet.',
      icon: Icons.inventory_2_outlined,
      color: const Color(0xFFFF5A00),
      page: EsyaPaylasPage(),
    ),
    'market': const _DiscoverItem(
      title: 'Dilediğin Dilediğinde',
      subtitle: 'Uygun ürünleri ve ihtiyaçlarını buradan keşfet.',
      icon: Icons.storefront_outlined,
      color: Color(0xFF14C76F),
      page: MarketPage(),
    ),
    'can_dostum': _DiscoverItem(
      title: 'Can Dostum',
      subtitle: 'Can dostlarımız için destek ve ilanları gör.',
      icon: Icons.pets_outlined,
      color: const Color(0xFFFF2E7A),
      page: CanDostumPage(),
    ),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    final map = <String, int>{
      'esya': prefs.getInt('esya') ?? 0,
      'market': prefs.getInt('market') ?? 0,
      'can_dostum': prefs.getInt('can_dostum') ?? 0,
    };

    if (mounted) setState(() => data = map);
  }

  @override
  Widget build(BuildContext context) {
    final sorted = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final hasData = sorted.any((e) => e.value > 0);

    final list = hasData
        ? sorted.where((e) => e.value > 0).toList()
        : [
      const MapEntry('esya', 0),
      const MapEntry('market', 0),
      const MapEntry('can_dostum', 0),
    ];

    return Scaffold(
      backgroundColor: HomePage.bgBottom,
      appBar: AppBar(
        title: const Text('Keşfet'),
        backgroundColor: HomePage.accent,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: HomePage.card,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              hasData
                  ? 'İlgi alanlarına göre sana uygun bölümleri öne çıkardık.'
                  : 'Sen kullandıkça Keşfet sana özel hale gelecek.',
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w800,
                color: HomePage.text,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...list.map((entry) {
            final item = discoverItems[entry.key]!;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: HomePage.card,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => item.page),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.black.withOpacity(0.06)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: item.color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            item.icon,
                            color: item.color,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  color: HomePage.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.subtitle,
                                style: const TextStyle(
                                  color: HomePage.muted,
                                  fontSize: 12.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (entry.value > 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '${entry.value} kez ziyaret ettin',
                                  style: TextStyle(
                                    color: item.color,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _DiscoverItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget page;

  const _DiscoverItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.page,
  });
}

class OneriPage extends StatefulWidget {
  const OneriPage({super.key});

  @override
  State<OneriPage> createState() => _OneriPageState();
}

class _OneriPageState extends State<OneriPage> {
  final TextEditingController _messageC = TextEditingController();
  final TextEditingController _contactC = TextEditingController();
  String _type = 'Öneri';

  @override
  void dispose() {
    _messageC.dispose();
    _contactC.dispose();
    super.dispose();
  }

  Future<void> _sendMail() async {
    final message = _messageC.text.trim();
    final contact = _contactC.text.trim();

    if (message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen öneri veya şikayetinizi yazın')),
      );
      return;
    }

    final fullBody = '''
Konu türü: $_type

Mesaj:
$message

İletişim:
${contact.isEmpty ? 'Belirtilmedi' : contact}
''';

    final uri = Uri(
      scheme: 'mailto',
      path: 'ihtiyacim2026@gmail.com',
      queryParameters: {
        'subject': 'Dilediğin - $_type',
        'body': fullBody,
      },
    );

    final ok = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mail uygulaması açılamadı')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomePage.bgBottom,
      appBar: AppBar(
        title: const Text('Öneri ve Şikayet'),
        backgroundColor: HomePage.accent,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF246BFF),
                  Color(0xFF7A4DFF),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                  color: HomePage.accent.withOpacity(0.22),
                ),
              ],
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.feedback_rounded,
                  color: Colors.white,
                  size: 42,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Fikrini bize gönder. Uygulamayı birlikte daha iyi hale getirelim.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: HomePage.card,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TypeButton(
                    text: 'Öneri',
                    active: _type == 'Öneri',
                    icon: Icons.lightbulb_outline_rounded,
                    onTap: () => setState(() => _type = 'Öneri'),
                  ),
                ),
                Expanded(
                  child: _TypeButton(
                    text: 'Şikayet',
                    active: _type == 'Şikayet',
                    icon: Icons.report_problem_outlined,
                    onTap: () => setState(() => _type = 'Şikayet'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _messageC,
            maxLines: 7,
            decoration: InputDecoration(
              hintText: 'Mesajınızı yazın...',
              filled: true,
              fillColor: HomePage.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contactC,
            decoration: InputDecoration(
              hintText: 'İletişim bilginiz (isteğe bağlı)',
              prefixIcon: const Icon(Icons.person_outline_rounded),
              filled: true,
              fillColor: HomePage.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: HomePage.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _sendMail,
              icon: const Icon(Icons.mail_outline_rounded),
              label: const Text(
                'Mail Olarak Gönder',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  final String text;
  final bool active;
  final IconData icon;
  final VoidCallback onTap;

  const _TypeButton({
    required this.text,
    required this.active,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 46,
        decoration: BoxDecoration(
          color: active ? HomePage.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: active ? Colors.white : HomePage.muted,
              size: 20,
            ),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(
                color: active ? Colors.white : HomePage.muted,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeItem {
  final String title;
  final String artwork;
  final IconData icon;
  final VoidCallback onTap;

  const _HomeItem({
    required this.title,
    required this.artwork,
    required this.icon,
    required this.onTap,
  });
}

// Tasarımda kullanılan özgün 3D görseller tek dosyada saklanır.
// Ek asset klasörü ve pubspec.yaml değişikliği gerekmez.
class _HomeArtwork extends StatelessWidget {
  final String name;
  final BoxFit fit;
  final IconData? fallback;
  const _HomeArtwork({
    required this.name,
    this.fit = BoxFit.contain,
    this.fallback,
  });

  static final Map<String, Uint8List> _decoded = {};

  @override
  Widget build(BuildContext context) {
    final bytes = _decoded.putIfAbsent(name, () => base64Decode(_homeArtworkData[name]!));
    return Image.memory(
      bytes,
      fit: fit,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) {
        if (name == 'logo') {
          return const Center(
            child: Text(
              'DİLEDİĞİN',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: HomePage.accent),
            ),
          );
        }
        return Icon(fallback ?? Icons.inventory_2_outlined, color: HomePage.accent, size: 42);
      },
    );
  }
}


class IhtiyacimdaBugunPage extends StatelessWidget {
  const IhtiyacimdaBugunPage({super.key});
  Widget _dailyListingCard({
    required String path,
    required String title,
    required IconData icon,
  }) {
    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref(path).onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _TodayCard(
            icon: icon,
            title: title,
            text: 'Veriler alınamadı.',
          );
        }

        if (!snapshot.hasData) {
          return _TodayCard(
            icon: icon,
            title: title,
            text: 'Yükleniyor...',
          );
        }

        final now = DateTime.now().toUtc().add(
          const Duration(hours: 3),
        );

        final today = DateTime.utc(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(hours: 3));

        final start = today.millisecondsSinceEpoch;
        final end = today.add(
          const Duration(days: 1),
        ).millisecondsSinceEpoch;

        final items = <IlanModel>[];

        for (final child in snapshot.data!.snapshot.children) {
          final value = child.value;

          if (value is Map) {
            final ilan = IlanModel.fromMap(
              child.key ?? '',
              Map<dynamic, dynamic>.from(value),
            );

            if (ilan.createdAt >= start &&
                ilan.createdAt < end &&
                ilan.status == 'active') {
              items.add(ilan);
            }
          }
        }

        items.sort(
              (a, b) => b.createdAt.compareTo(a.createdAt),
        );

        final titles = items
            .take(3)
            .map((item) => '• ${item.title}')
            .join('\n');

        return _TodayCard(
          icon: icon,
          title: title,
          text: items.isEmpty
              ? 'Bugün henüz yeni ilan verilmedi.'
              : 'Bugün ${items.length} yeni ilan yayınlandı.\n$titles',
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomePage.bgBottom,
      appBar: AppBar(
        title: const Text('Dilediğin’de Bugün'),
        backgroundColor: HomePage.accent,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children:  [
          _TodayCard(
            icon: Icons.campaign_outlined,
            title: 'Günün Duyurusu',
            text:
            'Dilediğin’de güncel duyurular ve yenilikler burada gösterilir.',
          ),
          _dailyListingCard(
            path: 'esya_paylas/items',
            title: 'Bugün Verilen Eşya İlanları',
            icon: Icons.inventory_2_outlined,
          ),
          _dailyListingCard(
            path: 'market_listings',
            title: 'Bugünkü Market İlanları',
            icon: Icons.shopping_cart_outlined,
          ),
          _dailyListingCard(
            path: 'engelsiz_is/items',
            title: 'Engelsiz İş',
            icon: Icons.accessible_forward_outlined,
          ),
          _dailyListingCard(
            path: 'can_dostum/items',
            title: 'Can Dostum',
            icon: Icons.pets_outlined,
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _TodayCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: HomePage.accent),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(text),
      ),
    );
  }
}

// Gömülü WebP görseller (logo, sekiz kısayol ve eşya banner görseli).
const Map<String, String> _homeArtworkData = {
  'gift':
      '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',
  'paw':
      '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'
      'YMXsAHb4HhUAU5/oAAA=',
  'pharmacy':
      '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',
  'basket':
      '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'
      '49VXXorXPKpelwScAbM+EWj3hBt/A4AAAAAA',
  'tools':
      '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',
  'car':
      'UklGRrQZAABXRUJQVlA4WAoAAAAQAAAAzAAAiwAAQUxQSB0BAAABDzD/ERECcm1bkZWHv7GXECoUQqNCMCRCIQRmvrVk8exeB6VO'
      'I/o/AfDXRIpmg8iMiE429D2a1B+IokFjkgEyZNC5oBvcSUcz3E60TxH/aLcTgeCkKg5NEFUoSA75EJpDEWyq+mugwxBkFUmDYhed'
      'FEUUFdWhiTYFipKii/I0Q0QKstsVYZKiOInqNLei5vCuiJJCdlWzzdHmSUtkSdeQYCf1iWu6W67rIkd2xWBjqgMaJKY7DIPMkN2+'
      'RFmiHkw7CloJDyMcUpsMjiU7pJ/QIjrcrtSWqBann4oDjKnCEsB2gxuHk8Mtgw5tqhNTDYBFXXKIXNcBj6roEARNcQvSIrsFOUoy'
      'KHfJSQNDAJb47W0zAehEr8GowhP8AwEAVlA4IHAYAADwXACdASrNAIwAPikSh0KhoQnccuIMAUJQQ5WMxSAX7p2lXJey/MB8p9d/'
      'sf9k/Sn5P9BpTPlU8yf678wf658Af9d7Cfy7/sfcA/T7/Zf3j1gP2A93/7Veor+nf23/v/4D3i/8n6l/2A9gD+qf3XrCv269gf+d'
      'f5n0xv2g+FD9sf259nT/x5y5/EPwi9v3if+M/G/zl/HPn/8L+V/ruZP+wP+39E/5n+EP2X92/cz2U/43iz8Vf8X1Avxz+cf5/8x/'
      'yq+pOJfpn6EHuL9X/1H+B/dP/BfFZ9T50/Y3/ce4F+rP/G8rjwkvMPYE/pf9t/8/+M9g//i/1f5pe7z6a/7f+d+A3+V/1f/ff3z9'
      '7e9L+6/so/s20f520b5fBgePWmFuj+hKERGHWXOK1cVw9odFvGHpJOa3CaCdJsbhdnJ7TvJH53zVkSOEssw3OwS0gj7HY48Jrnb/'
      'yGxIn1xGDVzBGF/xwV4Kj2Cp47RuwvUHGxN/7pWMGfD5a77EIAZGVnjvOgvU43eHN1ricD5m32klEM4hrI9gmRHcTLtp6a6hVzfV'
      'HSAszPez8oBnNGv0kEQl9W/ITpvFvQDnLA8FANELDnncR0Kb8Y3q1u2M1H577692l7wtU4CsfKfK8hrziXw0c3CnQkYFO35fbVvv'
      'yurNbszlJh8AL+C4r4tM2C8J1U7AnaLMxukmJ6upenWtGwMnCtZ5gtqhTpJ2D9d6uwiqyF++WvvPcri1R3L50CKHkd/kqiSBEtOq'
      'rOeE6rVSnw0pHHozE/hXICJaHomhGle8//vdRHqwFp971uaLiJJ/TTlj56+G7IJ5RYxNwZytyVX+V/Ns9BwZ/zkbWdmesBcJgJnw'
      'pO8Mpd4QUk+P2CilxZ4LNdt3BekCOXRuwupGA0Sm8apQbWybDRwtEpJtTUjE7oaN2IXoEv0txxBBiNrq19ZzgH8YQOSKKWnLP3BW'
      'Or6nfOQY682ULP/Re7KHYIH1IfoPvH7ewI5jAMUia2tMAAD++L3ApMfj3Mv/H6f9ri26lXHa2bR9PZOKeHjIKJHhJsVsBKDS4p66'
      'I2LUDb3UOwlX3BuoapkUc99w+VGloV7y5M5/4vbJW9N0mKnBwQgmKG7joyOjK3f80O4BKEkz+MKgaudZYhaAJiIVp3ga0M3zgatt'
      'l0nALn8QQ+9nPGBh/68vxdUNfwZ5gCb2al5FfT8rq0b7b7gkO2H/JaJK3NO7B0o+VNuT8lHLCkpEfSr+Hv0htivUqMezuOGrnh9C'
      '3CRK+Eu1BB6Q1MEnEc6237KoTC5hzRXmafZTHGQ2bfsrAH7rBerA74u+J2QJgObziq6tRsbcQAIfVPnVd/nnUJ8qfFBCmm5fyr7z'
      'BPhXuWOpVrBroYsmVS3XT29501b7V+dFwqGD84BMRxhBtdKnsr4rj3YBUR3AEWWf9W8TQB5oWkUEw+Ufw7sayKpsuDgl9S+2NUoj'
      'mVhF1WlmiP8747abvmf7wRPHZtbzvpYjK27AHNaJOjeakWvbXb6cp2PPslbRnh3xkGft3bfmbjlfEKl96ZiHhw5WaPAhAoGuNwBe'
      '3+6KKQIQeR4+tTV9p3ZiyMVyz8LtzOoJ2Cfh3aYug89fcCYAvLW1krNg/W84YYQHUM5q3CCgqamcvPqpBq4oxEC3G/uBvyn/gSfP'
      'M8ERQs+25pqPCd7J2FHzFtuNBx3StrFXHHKcETGWkvVzzDSr2jOTaDnizaQ+gPOhfIhNFKQnITZpwiS9/uQUhy/2UDsqVnGHHzae'
      '+V+CvmuuSczvGX+4ns9EKHxmwLqTvI4xbr06ujUY10Q0DE93F5CybjhpQXfpw95ykqvdZ1dA6m/VpyXK6T9cCC8+bYU/Fs1wpVyF'
      'EE4Zqtfcp7vI+XIm8LiehVxS2BTW+ZX9wvKrXudHK/kZB9qB2itqaQls01GsFuEOGxz+IA7b0AHGwFW1vVndmIG5ogtcTapGqzka'
      'YffLS04vtJyDTz8pfwsayhOIjZIONTi+Sw2iVbEO7+G5sNAl+Yla3p4EiP6IirfnLcwABOumKHcoUA1edYllqExuMw4+0tF0Lrwr'
      '8MsMTOzKlKovPj1kRJaert+1OslnQ5XHeetI6a+Mr143580drBqWcnbChM8blLrtwKxgYI4cj3aNNe/dYuUKXONB/yprSw9zQBSj'
      '4/IqTPP105NKxWgRQGpr5390J0JGR+fkllKXnhrxShQfKSF8R6hec0f9nfuGAlxPQt2OytJRfVoHlaMi3mvge9nQeiyZXaeRtQvC'
      'AY+HkuSmncsAb4SQWYv8WLnjZnCdWJj7lGcnzQuurpcRsHOdFVZMgiB/1nx3mMpOkpCB/0eOmX8xpqhos2liGz5tcrxI0ooFAE+v'
      'G0N3pk1w5D9Oe3oeUmIpD7ezBFTfxHAzbYebkp1QhIlgTAtN5e9CDXZdfzvV+2q+uKPK5GCsRBS6fzqrniKpQvukfqKC713khpqB'
      'N3Lrw2fC379bfO7mHXYMkv3qiV0/EtluaJwN3e8rfCtp0Ox8p0tojIh2ozSwKGxlppG59iG/izfmLldreKA+FHH0VHnh+5JmBPC9'
      'hOVg4dAqyIXrFy4a/WgE0XsKlbdJCBy/aaOF5bfcrwF/H4dhMTOU3ozUzXaeerI886yhq2P/9bQmKZQlZC+4j2pd8B6tMZLciCec'
      'R2A4aLw38K9BI2mYRwjlUuSw2VLgrdmYWFpt5Yn9oRLoy+O5XFEp3JlHtVH8S2Kp5ffSMuJzYMM4/SLMU/uw2Ce2kWvQBMZJxyRK'
      'F7tN/TFsNH6AaT2Kzt69H1SRX8UDW9PIMWLZnh+S7tb/sP8W9B791+mAGM72cCTkLMSEAxAu8Epeesj44aDGgIrFa0saKSqibf0E'
      'wfNhZeeBNsnVWDTKBLuRk2D87oCU6SH1pEGqUscVr9Unx0uII/Dnk00PjpJzRRNaRcAlCgvEEWFf29i74yXh/bOl9hdVoQvTWev7'
      '5XcNG1Y3gUahjjs9195vs5RYJrmrdfm16/LOHMksrbCCxnBcXVXc8SZaLWfFdbCcY24/NDxFDEjGGsNt4cVUO4wtbBG5pDRFaktC'
      'H94UUBx1hlTPrn7zlH2X2A/WWC/waKd8Ds4XaS/1tyoOATQXPG4GAouzVEETjbdzmdSioh6T7VMaOVerBuRw1fa3Qx5a6T1+fC/S'
      '0VhmE3xHZT38aC8e4DrZyPVJKz3J18f6tNHOYEUsTLlmeQ/uz2qkR6euPMieIbzv/E1gxPTQXk2JLjnBP/Gd9tuICp1MBQar1/SY'
      'ApxOYzDu23aJt+k6gg6+gilyAEOyVk0Q0BZvpkVcOCpZd9jZYdYsvNs180pDHNwKGAGytg1v9xoBFTHQvNUHkV0h2v/lH7lCOfTC'
      'utsmtl3fCpZZrrhtoRi5NTmBdDI/bZ5XJ6hv5qaedG5Wh+Ftpivzj5NPObga5ymPP8SsAN5/RFeNSUWTf0+AXR+l5I9XICZrORZy'
      'cMs/vqq+GqCv4FyO3k/80XVJMuGRJD/y5hTR+U/wcXonQZk4IG3G4VoTqAU6bQ1OwTbhgRKFWu6uT253ZfE4bedVd49EI/5ElybS'
      'zPoqv3pph2Nu2zekSVheHkzV6w1xvw9lIQOmWcQdu6BpcRlMhZrG5RxFyN6yMBdzdcFo5wR4AXu1zpOuzb4wnRfsbpknqHoKSa8S'
      'CHZezl21+X4lNe2pAGtUrHTkM9S5TaON2IX8Lfqow+hFwGRkOsvc3cq3/xxzdNS9B6smvdiBBduz1FedWlqZhBKp7ng0wMX69r12'
      'MAnAVEXpl+f+Kj3kDxEwc4sASxtteWtUBqP1D4+8NmPhRWUZfmdMt4/LcXKwa8jEdqLOH4CEBofhha27c18MHEb/tRqDcJiE4lCX'
      '9Pk9V6/maEnfl4v77h0J/jCRKQIEQoEH4cACfNYFINGdeF0LEgTpSog45/t9TVXNJrZ4ghNTB42YosTcxNIXXOXBcHU0LLr7s9GP'
      'gNU1HWFugp2dYA8vGg2b6AfDlSY5NWGIDOt5QH8Xbz+5oIKPWACpNXb4gqFFPfGl3gJjFReo6h6Vikfr784rPD9ctNuMS3QJ+eBS'
      'dFtyjwCRQYLVh/tSlpUZRZbxNO4U6qr/ndhxEMq8DvIUZhrwnP9XhVLpfqTSsIncnGHWXLbZz1BRbWo7RM5tECHhjHL4PWRQqguQ'
      '0/B1cmptIzK/9DpmRmS7n2d09hJrehXY1pyLYiWsDCd5BMbFm3AymYKChkM5UmGuyNhMsBx81oEgnCkOtAZizbB0ST5CJ8bZctai'
      'TsN7meAZ9s6dB6mnyhenx4Vcf0y6knpAFjo26XYokIkhfH94yQRTJX2UbnvKNn6cOKg1Ri0gQeahMgCS5P7ec9ppvgaX+CpN/2dR'
      'mNUnmdJ95GKDrd5Zpwx6YDWFR/Uxjf7qqCuLxbPw5x8dLsKJp9mVoJ7BooD04OmFvEZDxJFNGYxatlIAvozDS5p0WeUe6u3wKxc7'
      'GKF2QUuAftXy0/2AyTbuaIhANAvpZDbtx2x3R1+ZjOSLfGdDaRVaR6unnu7mktZ3IEEvMP+RSsJeObwp6M5Fh3QFEuBFbbgT17Kw'
      '06fai1UOq9HvjAlDIpnNyJKt03hIXG8COU6wXrbeJ7N+S+0xvHZez45Fz7XMbZ6iWEHPwOT2SH7X/CESSJEcVq7l9YOQEvXzC7kv'
      'eKwdH5Y2iiXfxKUFP2kP2YlilKJjt5q23e6EX/JKUFToj2R5pZaoXVr99hy9vDZmpmWEc/FToTyMy9wldkrtHWUQ4EInfrtjWAL1'
      'A9G2vLWr6hYYOr0XGKdTEBxJ8qbndzIsslh5U8SVM1rUOZ8wrLsqwzkcJpDFZuBzoB2qQw9WwCJdgpPELQN1gsk8FObDL0Yc8Rea'
      '5/wTyc7g1M9ujDAM8QodLfpLtg0dtqV2exhnX5y56rgDgvK8Rxnzc1w6rA1asGyBaEYUtDJP/HN4x5lbdm/3wcVpi4PqIyBWe06J'
      'PMhUUQyFZLZOygXWWUOfkvuVg4JuQllitOhNMEb2F0vbH5AN43m1vR7eynicuDc/Eq6ANffE2on/jGddAos3TxBH1LPS+x69htwe'
      'vWT+SDhHomKPvcBWhoVS7RI05BoL8Evr82C44Tq2YWS5TL8nIJInUu2+KftX712gFwuU3YxviJjG5vzEqvhZ8NkXJiWBNfR9Bbge'
      'P6ecUckbJKYAbVmR+hhenY/kCBafwiai1FNN6rFA6HvO0pGSxmnrmZcQHhVivG2QCyVV6F0Z1X7iYo/y1716WE6ve/l9bgwLz41p'
      'ZDDP/mch0+EKQV/0wojjaIrPo16n3pMGEivdqpuys0GXNocMulhabSreNgmnB7+wGnKdGI6x1n/BiD87X17wlIbb6SrCfG4n9KHe'
      'OlUVcvpv+5SHlTww9lUJc1qEWPGy6ysvvuSo7HvTfhQ/m0G3fq2XlODV8BwyhCiTkxuGvLFej46jYN5+2ZTS3duo/5aSdq2zD7g7'
      'BlvaECts8lBL/WkJn6+8CVpT4RIfR5ASceu6uyrGhOQ3NN7pofdEY/bGqCMoKFVToTErA/kxhTZ1FMD84PqgYnCgHymfXITcTbPw'
      '9sLJ95s+2cyjaCgBo+577PPqfBHFzqQQbKZbtDar5b1bQ5/I5ejeZgrtfBncyTqwDayanSmQAjoCuC6Pd1/0VGcTduDysb3oiqvI'
      'n6hc9nPPEs5DaHKNR6tyD/zMuquafT0+ehp8PCGQLTKUiboX1JvyIUsc28WKABv3MOUMPAas6ndAIZ9FJaNwtLkQvi5lx8LrQmSO'
      '+Yf2aVDFM3rMgPh7XNNyjBu9WmbOrDAY32Xco3iQQPb8eNgAHv/hGCUcDtIhBFOCKH3E/B3i6z3cNIIaxJgZRUarH8DvLZMhXP+1'
      'VQ1/Hb1pbshU3ctdVb1oBT8PD7nSH0PrZtQzan/Ts+jJG+RaciWA5l44LqfW2Wybl4GxlR47MY+EJMHDPgYB+MXt3wJFfi7gh13F'
      'jHa1/7/3tocTOScMpZ9YgGml+7a7rl0EvH7eSOQUGjvtAbnFXDKKAybzafZQ3VzklvqX/s8RsdzULjQl5ag8bl0rXN/MehhLVCKA'
      '4V0nDY8K+5MDND4abDEarpKHGWqZrNRRhs1joIY4KPw1ys650prPx+OsXDzHMqwThKKQoeE7b9Lxzvjmbdf+Laap+HCMhdf+6OAy'
      '/idUa2yvmfLRPQ+9y18a2+tm+WXawP/PBpX5xOdGDiOpHkBmrFdj7J2f32Da2bPvEfBOaF01TwPIBCzN5Wpd5cm17TvYONvN4fJ/'
      'dv2y8mBTn/B6rfjtYWXYtyj0DH/9pAiu5mxyZ+x3P+8WpZcVeQmwVoiq3Ks+m1MN6ZOQ6i6xeKky7QEUMU0uOpNmgGpyRUY1Uf9D'
      'Fuj/QcjMZILRCVEHkPTWyq/rHarlzGN6xwz0F2yGfAS91U1Iw9evbfVYswxsVbmX1rm+EbdfSCds4czHSHMJWl90tJnjZGcwjXBb'
      'ih1FRPUOn2ZVzdoD782P7O4876bxaalrJazoqPVVW2bpjQ3bGZ9ZOwdBQG/Gq0zTnbw92pq8xyUgDaDIpeTJ/fBRD0v1Xyl7/hCO'
      'LqnHvg9kvNwspn582jS/ua2guknJKCns1AOxTCDC8Gk/wZ8JIPPOYczDjCCbUG+Us3YoL9b4ydAyVJntWM73GtjoWs9F0Ev4l+A0'
      '6XQIg7Ok3pRHANbdDNHjkpkf56xGjWU1FXz++2+dG1mdQbLut1MfaHhc7t82nCOnBFdNJC9mcfB55FVJik+7mmKAR8Gn+ylasLCX'
      'BlLujMJEhVfeYOsmayfPr3FyC5uBLiUi6Xeq8XjvMnbMHzYwj8jPfcwld9DCKqTL3a0OdyKZKHXeIAekerIICm+QZzaAufWxSi0s'
      '6am15UQNVi3FH6yTVu7jK5IzwC+lQ4uH1dQLP0/U6VXJd3BXfEz5CyV3zlXP/hDov/0g5cthRyBou/SJLo4ypDwWO6X42wkjJcGi'
      'D+JM7wfw175jrb4XbgoKpyulgwv9qLuFfbp5NUwtLs63NTqn1ol/XFI7gRuc7B8z29Aat0mu9Nx8iDfjQ5wLagzuQl9bVLauR+gv'
      'Blmt2VcuJPz//16HfiyWAJhGBrpuc6BJgMd+AfAD5/Ij6YwvY92G+X5g/fUWh02iE22vwIB3Pi9oteiqAdiV9P/7K/R1+sN+DZp1'
      'M7wPV1QP0ajsfRPELRNsKrTRbsk2gjvEK0JPVvkVS/Nbnqj275ioX28cDfnuMuWfLgbhUEoBIkFJzQJyaZqXr/YR+AfBmZ4+dhrO'
      'sTdtg07pVeKDC9SFVMFV1tWvyFgxu1apzvvqB/Uhu7yCswKHez90SyN+A9YGpeQROOaUhrA+ltD2CeqEE+QAEMIDvd6f05/nuFX7'
      'sqLrYg0GXIvVfdDCHPKf2lR2JKpcEpUpLfAllxcG35BUlkc+y+VCThWiwwIGn05/MhaQByUlITU/gRsaA19DzKrSAatnwtd9uIV2'
      'OIhcF2sp4SpegFOpYzKbQh1ZFYZvobEPUiK/XhgRQEKnPX/vydWwbeFUXbAybmhOrfJXaQJxYUKwdj6X2LbPLk/hgzjcOf/9lKP6'
      'UJF4fVQGbJ095abUEXCw/MG3ju0b3EAyKyM33eRfWdBXbIXby1pwKEtjofTLSke745DcwpoHvNttdy+tgjB1T+ZgVLEtwBP9svUc'
      'TZ+FBr/MiMr4PWn03t8yBHb/TmU8Dd4RdWQx0QoWRP+grPxl9irXIX0oFVMqRfz45urbEMgEK+KPwksRuK9aIcasdHXj2nFJQZ4R'
      'p+S1uEn3yB63m04QdTDno3H0UE7tHmnDuSPY2fwV58NggCBNJ426VExKvNl5tGyjDJJLauu3YuYkHeQPXUd2Sj721meahChhtCg4'
      '23sA5DxHnTafK6brHL56x60zxDv40ibBDNpnfhsLiOzQX9E/UHkrCcXaXdHfuBZCstw5EZ2VTwEatR2pkOM39oQHebFV4pchQIYt'
      'gMTyaM+Z9h8fvXtKTxtyCX35nx8qtan7UHsh6oRZ7f7jVwzZZV2ESU+xCEwLbsOAg/+/yu5ckKN/GJXXcAhgAUBhPiZpjq8Z4+sP'
      'hdCHKdRIN3i1gi4Db20rTfGdHjAtip/Y339LA8OyaVSsL2T5CeljF7wBaqQYQgRPQk8BV6eT/+tPT3//V8aTXAvWpAAE/SAJhkZ7'
      'lXgtXw13oAapbZ8DHsBLPGiBYQkX73M9ayHwMrNGCNobWpi7dqisTAYp0twE+WWDg0RoWTsII1vOJLNSgw5tpZ98zUslRB3Epbk1'
      'nyb4IZhuXuFi4dJTNv9cVGQyr34V/DjdmWwTE/UtvxQ3PfyfRntBJX3lQP5fXZXNxJ0IBV9pKgGOMFGKngAA',
  'access':
      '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'
      'MkZ9feoA37ENz7s4WAASPw4//n5lavAApjgAAA==',
  'games':
      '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'
      'AvlV5SCd0r1cDTFXZqhY3qh0zSxRM3i6UZdydTJbPI7VC8p32t8w3bcog07I/NFtyTGiv74U/ilMuTFnlId/LSt+tKMJOexmW+ke'
      'JuQtQlkMf/9qKseU/tGJGWJZ84C9SXK2DA/GA+U8Qmo/X64my/vWEfTJ4Ds7bWnJLoF4+Q4DP5e6ozt1LFN0x7oREDt+FXg5PY7R'
      'lY4btnYIDr7w7qHXfini4zSmWp102BNBZU9z8ZatgjJlFYmXy+ot+XwcKG9lATS77DDIY+F2c4Slxr2riC58KDisFZvJrooJQbMi'
      '7PPJDF72+XVLb4418LIegeAlaczikNtxrVWlc1KszrMbnNYHPl2iOsn85s9ENdHkIVNwBqdGwb2dbDNv/qBRqCYjMFCzmo836vW/'
      'B/WUd0RyDvSiHedPQJfuR3SNrafr1AtMp9YGoJP5rGclndYYqXHuYYrqHBqLVzmcQoLAkCGr41Tw6uoiXXxkXzmlRBCrpHLuPLii'
      'PPqQiOsPoBm4ynxeqnUBA8J6MYDDRm8PDtgU+/osJEpEpFsjeVeEs19CHtjlUJURU+ZHy2GIrpaAMeY7doEXsTDUAAAA',
  'logo':
      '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',
  'banner':
      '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'
      'pDV+aOwv38gA8BJtMAA=',
};
