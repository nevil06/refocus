import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../core/providers/core_providers.dart';
import '../../core/services/permission_service.dart';
import '../../core/widgets/refocus_components.dart';

/// Explains Usage Access and asks for agreement before the system page opens, as Google Play requires.
Future<void> askForUsageAccess(BuildContext context, PermissionService service) async {
  final agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Allow Usage Access?'),
      content: const SingleChildScrollView(
        child: Text(
          'During a session, Refocus checks which app is open so it can cover the ones you blocked.\n\n'
          'It sees app names only, never your screen, typing or messages. The check happens on this phone and nothing is stored or sent.\n\n'
          'You can turn it off in Android settings at any time.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Agree and open settings')),
      ],
    ),
  );
  if (agreed == true) await service.requestUsageAccess();
}

class PermissionList extends ConsumerWidget {
  const PermissionList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(permissionStatusProvider).valueOrNull;
    final service = ref.watch(permissionServiceProvider);
    if (p == null) return const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()));

    Widget row(String title, String why, bool granted, VoidCallback ask) => RefocusRow(
          title: title,
          subtitle: why,
          trailing: granted
              ? Icon(Icons.check_circle_rounded, color: context.colors.action, semanticLabel: 'Allowed')
              : TextButton(onPressed: ask, child: const Text('Allow')),
          onTap: granted ? null : ask,
        );

    return RowGroup(children: [
      row('Usage Access (required)', 'Tells Refocus which app is open during a session.', p.isUsageAccessGranted,
          () => askForUsageAccess(context, service)),
      row('Display over other apps', 'Shows the block screen. Without it you only get a notification.',
          p.canShowBlockScreen, service.requestBlockScreen),
      row('Notifications', 'Shows time left, and warns you if blocking stops.', p.isNotificationGranted,
          service.requestNotificationPermission),
      row('Notification access', 'Mutes notifications from blocked apps during a session. Their content is never read.',
          p.isNotificationListenerGranted, service.requestNotificationAccess),
      row('Run without battery limits', 'Stops Android from ending long sessions.', p.isBatteryOptimizationIgnored,
          service.requestBatteryOptimization),
    ]);
  }
}
