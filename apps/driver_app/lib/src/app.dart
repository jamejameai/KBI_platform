import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/angkor_theme.dart';
import 'features/jobs/presentation/jobs_screen.dart';

class DriverApp extends ConsumerWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ANGKOR Driver',
      debugShowCheckedModeBanner: false,
      theme: AngkorTheme.lightTheme,
      home: const JobsScreen(),
    );
  }
}
