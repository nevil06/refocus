import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/refocus_components.dart';
import '../../onboarding/providers/onboarding_provider.dart';
import '../../onboarding/widgets.dart';
import '../../stats/stats.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(userNameProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? '';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Text('Settings', style: context.text.headlineLarge),
          const SectionTitle('Daily goal'),
          ChoiceBar<int>(
            options: const {30: '30m', 60: '1h', 120: '2h', 180: '3h', 240: '4h', 360: '6h'},
            selected: ref.watch(dailyGoalProvider),
            onSelected: ref.read(dailyGoalProvider.notifier).set,
          ),
          const SectionTitle('Sessions'),
          RowGroup(children: [
            RefocusRow(title: 'Blocked apps', onTap: () => context.push('/apps')),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              title: Text('Mute blocked apps', style: context.text.titleMedium),
              subtitle: Text('Hides their notifications during a session. Needs notification access.',
                  style: context.text.bodySmall),
              value: ref.watch(notificationBlockingEnabledProvider),
              onChanged: ref.read(notificationBlockingEnabledProvider.notifier).toggle,
            ),
          ]),
          const SectionTitle('Permissions'),
          const PermissionList(),
          const SectionTitle('Payment apps'),
          Text(
            'Payment, banking, phone, message and clock apps are never blocked or muted.\n\n'
            'If Google Pay stopped working with an older version of Refocus, restart your phone once after updating. '
            'If the warning stays, turn off "Display over other apps" for Refocus and check whether another app has Accessibility access.',
            style: context.text.bodyMedium,
          ),
          const SectionTitle('Appearance'),
          ChoiceBar<String>(
            options: const {'system': 'Same as phone', 'light': 'Light', 'dark': 'Dark'},
            selected: ref.watch(themeModeProvider),
            onSelected: ref.read(themeModeProvider.notifier).set,
          ),
          const SectionTitle('About you'),
          RowGroup(children: [
            RefocusRow(
              title: 'Your name',
              subtitle: name.isEmpty ? 'Not set' : name,
              onTap: () => showDialog<void>(context: context, builder: (_) => _NameDialog(name: name)),
            ),
            RefocusRow(
              title: 'Delete session history',
              subtitle: 'Clears your stats and streak from this phone.',
              onTap: () => _confirmDelete(context, ref),
            ),
          ]),
          const SectionTitle('About Refocus'),
          RowGroup(children: [
            RefocusRow(
              title: 'Terms and privacy policy',
              onTap: () => ref.read(nativeBridgeProvider).openUrl(AppConstants.privacyUrl),
            ),
            RefocusRow(
              title: 'Open source licences',
              onTap: () => showLicensePage(context: context, applicationName: 'Refocus', applicationVersion: version),
            ),
          ]),
          const SizedBox(height: 16),
          Text('Version $version', style: context.text.bodySmall),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete session history?'),
        content: const Text("Your past sessions, stats and streak will be gone. This can't be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.colors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete history'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(databaseProvider).clearHistory();
    ref.invalidate(statsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Session history deleted')));
    }
  }
}

class _NameDialog extends ConsumerStatefulWidget {
  final String name;
  const _NameDialog({required this.name});

  @override
  ConsumerState<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends ConsumerState<_NameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ref.read(userNameProvider.notifier).setUserName(_controller.text);
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      );
}
