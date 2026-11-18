import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'core/i18n/strings.dart';
import 'core/theme/angkor_theme.dart';
import 'data/store.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/shell.dart';
import 'features/splash/splash_screen.dart';

class AngkorBusinessApp extends StatefulWidget {
  const AngkorBusinessApp({super.key, required this.store, this.showSplash = true});

  final BusinessStore store;
  final bool showSplash;

  @override
  State<AngkorBusinessApp> createState() => _AngkorBusinessAppState();
}

class _AngkorBusinessAppState extends State<AngkorBusinessApp> {
  late bool _splash = widget.showSplash;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: widget.store,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final settings = widget.store.settings;
          return MaterialApp(
            title: S.appName,
            debugShowCheckedModeBanner: false,
            theme: AngkorTheme.themeFor(isKm: settings.isKhmer),
            home: _splash
                ? SplashScreen(
                    onComplete: () {
                      if (mounted) setState(() => _splash = false);
                    },
                  )
                : settings.onboarded
                    ? const Shell()
                    : const OnboardingScreen(),
          );
        },
      ),
    );
  }
}
