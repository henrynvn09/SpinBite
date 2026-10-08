import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/config/feature_flags.dart';
import 'package:app/theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: SpinBiteApp()));
}

class SpinBiteApp extends StatelessWidget {
  const SpinBiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpinBite',
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🎡 ', style: TextStyle(fontSize: 24)),
            Text('SpinBite'),
          ],
        ),
        actions: [
          if (FeatureFlags.enableLocalHistory)
            IconButton(
              icon: const Icon(Icons.history, color: AppTheme.textPrimary),
              onPressed: () {},
            ),
          if (FeatureFlags.enableDietarySettings)
            IconButton(
              icon: const Icon(Icons.settings, color: AppTheme.textPrimary),
              onPressed: () {},
            ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withAlpha(50),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.restaurant,
                size: 72,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'What are we eating today?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Spin the wheel to decide your next meal.',
              style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
