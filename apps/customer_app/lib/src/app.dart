import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/angkor_theme.dart';
import 'features/home/presentation/main_shell_screen.dart';
import 'features/splash/presentation/splash_screen.dart';

class CustomerApp extends ConsumerStatefulWidget {
  const CustomerApp({super.key});

  @override
  ConsumerState<CustomerApp> createState() => _CustomerAppState();
}

class _CustomerAppState extends ConsumerState<CustomerApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ANGKOR',
      debugShowCheckedModeBanner: false,
      theme: AngkorTheme.lightTheme,
      home: _showSplash
          ? SplashScreen(
              onComplete: () {
                if (mounted) {
                  setState(() => _showSplash = false);
                }
              },
            )
          : const MainShellScreen(),
    );
  }
}
