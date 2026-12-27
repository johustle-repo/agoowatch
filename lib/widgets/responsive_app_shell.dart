import 'package:flutter/material.dart';

import 'drawer-side.dart';

class ResponsiveAppShell extends StatelessWidget {
  const ResponsiveAppShell({
    super.key,
    required this.title,
    required this.currentRoute,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.maxContentWidth,
    this.contentPadding,
    this.fullBleed = false,
  });

  final String title;
  final String? subtitle;
  final String currentRoute;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final double? maxContentWidth;
  final EdgeInsetsGeometry? contentPadding;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1100;
        final content = _content(desktop);

        if (!desktop) {
          return Scaffold(
            appBar: AppBar(title: Text(title), actions: actions),
            drawer: FloodNavDrawer(currentRoute: currentRoute),
            body: content,
            floatingActionButton: floatingActionButton,
          );
        }

        return Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 272,
                child: FloodNavDrawer(currentRoute: currentRoute),
              ),
              Expanded(
                child: Column(
                  children: [
                    _DesktopHeader(
                      title: title,
                      subtitle: subtitle,
                      actions: actions,
                    ),
                    Expanded(child: content),
                  ],
                ),
              ),
            ],
          ),
          floatingActionButton: floatingActionButton,
        );
      },
    );
  }

  Widget _content(bool desktop) {
    if (fullBleed) return body;

    return SingleChildScrollView(
      padding: contentPadding ?? EdgeInsets.all(desktop ? 28 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidth ?? 1200),
          child: body,
        ),
      ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({
    required this.title,
    required this.actions,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 78,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE1E7EF))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: Color(0xFF697386),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ...actions.map(
            (action) => IconTheme(
              data: const IconThemeData(color: Color(0xFF334155)),
              child: action,
            ),
          ),
        ],
      ),
    );
  }
}
