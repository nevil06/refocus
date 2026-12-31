import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/refocus_components.dart';
import '../providers/onboarding_provider.dart';
import '../widgets.dart';

class PermissionSetupScreen extends ConsumerWidget {
  const PermissionSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final granted = ref.watch(permissionStatusProvider).valueOrNull?.isCorePermissionGranted ?? false;
    final wasOnboarded = ref.watch(onboardingCompletedProvider);

    Future<void> finish() async {
      if (wasOnboarded && context.canPop()) {
        context.pop();
        return;
      }
      await ref.read(onboardingCompletedProvider.notifier).completeOnboarding();
      ref.read(analyticsServiceProvider).logOnboardingCompleted(userName: ref.read(userNameProvider));
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  Text('Permissions', style: context.text.headlineLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Blocking needs the first one. The others make it work better, and you can change them later.',
                    style: context.text.bodyLarge,
                  ),
                  const SizedBox(height: 20),
                  const PermissionList(),
                  const SizedBox(height: 16),
                  Text(
                    'Refocus does not use Accessibility access, because payment apps refuse to work while such apps are on.',
                    style: context.text.bodyMedium,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: RefocusButton(
                text: granted ? 'Continue' : 'Set up later',
                variant: granted ? RefocusButtonVariant.primary : RefocusButtonVariant.quiet,
                onPressed: finish,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
