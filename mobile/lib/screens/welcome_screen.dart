import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_store.dart';
import '../widgets/common.dart';
import '../widgets/graphics.dart';
import 'login_screen.dart';

/// The landing page. Shown when the app is first opened, and from the menu.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onContinue});

  /// Called with this page's own context when the person moves on.
  final void Function(BuildContext) onContinue;

  @override
  Widget build(BuildContext context) {
    final signedIn = StoreScope.of(context).account != null;
    final width = MediaQuery.sizeOf(context).width;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: sky,
        body: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/logo.png',
                                  width: 64,
                                  height: 64,
                                  excludeFromSemantics: true,
                                ),
                                const Text(
                                  'AgooWatch',
                                  style: TextStyle(
                                    color: navy,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 30),
                            const Text(
                              'Check the water before you take the road',
                              style: TextStyle(
                                color: navy,
                                fontSize: 36,
                                height: 1.12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Water levels, flood alerts and checked detours for Agoo, La Union.',
                              style: TextStyle(
                                color: Color(0xFF1E3A4C),
                                fontSize: 17,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: (width * 300 / 640).clamp(0.0, 340.0),
                      child: const Scene('normal'),
                    ),
                    // Continues the water at the bottom of the scene.
                    Container(
                      color: const Color(0xFF007C8C),
                      child: SafeArea(
                        top: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                18,
                                24,
                                16,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FilledButton(
                                    style: bigButton.copyWith(
                                      backgroundColor:
                                          const WidgetStatePropertyAll(navy),
                                    ),
                                    onPressed: () => onContinue(context),
                                    child: const Text('Check conditions'),
                                  ),
                                  if (!signedIn) ...[
                                    const SizedBox(height: 6),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(48, 48),
                                        textStyle: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      onPressed: () async {
                                        if (await openLogin(context) &&
                                            context.mounted) {
                                          onContinue(context);
                                        }
                                      },
                                      child: const Text('Staff sign in'),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Always follow official warnings and local authorities.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
