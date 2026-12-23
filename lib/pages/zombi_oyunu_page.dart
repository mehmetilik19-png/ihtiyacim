import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class ZombiOyunuPage extends StatefulWidget {
  const ZombiOyunuPage({super.key});

  @override
  State<ZombiOyunuPage> createState() => _ZombiOyunuPageState();
}

class _ZombiOyunuPageState extends State<ZombiOyunuPage>
    with WidgetsBindingObserver {
  static const String _asset = 'assets/games/zombi/index.html';
  WebViewController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_openGame());
  }

  Future<void> _openGame() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setBackgroundColor(const Color(0xFF111B19));
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _loading = false;
              _error = 'Oyun açılırken hata oluştu: ${error.description}';
            });
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null &&
                (uri.scheme == 'file' ||
                    uri.scheme == 'about' ||
                    uri.scheme == 'data')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );
      if (!mounted) return;
      setState(() => _controller = controller);
      await controller.loadFlutterAsset(_asset);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Oyun başlatılamadı: $error';
      });
    }
  }

  Future<void> _pauseGame() async {
    try {
      await _controller?.runJavaScript(
        "if (typeof pause === 'function') { pause(); }",
      );
    } catch (_) {
      // The native WebView may already have been disposed.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_pauseGame());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: const Color(0xFF111B19),
      appBar: AppBar(
        title: const Text('Zombi Oyunu'),
        backgroundColor: const Color(0xFF17251F),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (controller != null)
              WebViewWidget(controller: controller),
            if (_loading)
              const ColoredBox(
                color: Color(0xFF111B19),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFFCFE88F)),
                ),
              ),
            if (_error != null)
              ColoredBox(
                color: const Color(0xFF111B19),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _openGame,
                          child: const Text('Tekrar dene'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}