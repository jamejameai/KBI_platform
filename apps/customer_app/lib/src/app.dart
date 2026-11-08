import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/angkor_theme.dart';
import 'features/home/presentation/home_screen.dart';

class CustomerApp extends ConsumerWidget {
  const CustomerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ANGKOR',
      debugShowCheckedModeBanner: false,
      theme: AngkorTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
