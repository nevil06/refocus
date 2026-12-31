import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/refocus_components.dart';
import '../../focus/widgets/sand_timer.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late bool _agreed = ref.read(sharedPreferencesProvider).getBool(AppConstants.keyHasAcceptedTerms) ?? false;

  Future<void> _start() async {
    await ref.read(sharedPreferencesProvider).setBool(AppConstants.keyHasAcceptedTerms, true);
    ref.read(analyticsServiceProvider).logTermsAccepted();
    if (mounted) context.push('/onboarding/name');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipPath(clipper: const SandClipper(0.55), child: ColoredBox(color: c.sand)),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Refocus', style: context.text.titleLarge),
                        const Spacer(),
                        Text(
                          'Put the feed away.\nGet your hours back.',
                          style: context.text.headlineLarge!.copyWith(color: c.onSand),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Block YouTube, reels and games while you study. Your lectures still play.',
                          style: context.text.bodyLarge!.copyWith(color: c.onSand),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No account and no ads. Your sessions, videos and blocked apps stay on this phone. '
                    'Refocus sends anonymous usage counts through Firebase Analytics.',
                    style: context.text.bodyMedium,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v ?? false),
                    title: Text('I agree to the terms and privacy policy', style: context.text.bodyLarge),
                  ),
                  TextButton(
                    onPressed: () => ref.read(nativeBridgeProvider).openUrl(AppConstants.privacyUrl),
                    child: const Text('Read the terms and privacy policy'),
                  ),
                  const SizedBox(height: 8),
                  RefocusButton(text: 'Get started', onPressed: _agreed ? _start : null),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
