// lib/splashscreen.dart — branded splash using the FloodNav logo (transparent PNG)
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final Widget next; // e.g., AuthGate()
  final Duration delay;
  const SplashScreen({super.key, required this.next, this.delay = const Duration(milliseconds: 1200)});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
  late final Animation<double> _scale = CurvedAnimation(parent: _ctl, curve: Curves.easeOutBack);
  late final Animation<double> _fade = CurvedAnimation(parent: _ctl, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => widget.next));
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0D1D50);
    return Scaffold(
      backgroundColor: navy,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // subtle gradient
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFAFAFA), Color(0xffa0b8ff)],
              ),
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // === LOGO ===
                    // Place your PNG at: assets/branding/floodnav_logo.png
                    // (pubspec.yaml → flutter: assets: - assets/branding/floodnav_logo.png)
                    SizedBox(
                      width: 200,
                      height: 200,
                      child: Image.asset(
                        'images/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(Icons.location_on, size: 110, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 26, width: 26, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Center(
              child: Text('Weather • Flood Monitoring • Safe Routing',
                  style: TextStyle(color: Colors.blue.shade900, fontSize: 12)),
            ),
          )
        ],
      ),
    );
  }
}
