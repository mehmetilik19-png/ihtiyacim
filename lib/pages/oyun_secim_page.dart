import 'package:flutter/material.dart';

import 'oyun_menu_page.dart';
import 'zombi_oyunu_page.dart';

class OyunSecimPage extends StatelessWidget {
  const OyunSecimPage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F3FA),
      appBar: AppBar(
        title: const Text('Oyunlar'),
        backgroundColor: const Color(0xFFF5F3FA),
        foregroundColor: const Color(0xFF242235),
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          children: [
            _GameChoice(
              title: 'Zombi Oyunu',
              subtitle: 'Hayatta kal, üssünü inşa et ve bölgeleri keşfet.',
              icon: Icons.shield_outlined,
              colors: const [Color(0xFF1B342D), Color(0xFF355B40)],
              accent: const Color(0xFFCFE88F),
              onTap: () => _open(context, const ZombiOyunuPage()),
            ),
            const SizedBox(height: 18),
            _GameChoice(
              title: 'Bilgi Oyunu',
              subtitle: 'Bilgini sına, jokerlerini kullan ve rekorunu kır.',
              icon: Icons.psychology_outlined,
              colors: const [Color(0xFF353368), Color(0xFF6352A0)],
              accent: const Color(0xFFE2D4FF),
              onTap: () => _open(context, const OyunMenuPage()),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameChoice extends StatelessWidget {
  const _GameChoice({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: radius,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: accent, size: 44),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: accent,
                      size: 27,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 25,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: accent,
                    fontSize: 14,
                    height: 1.45,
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