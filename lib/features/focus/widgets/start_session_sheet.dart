import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/models/focus_session.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/refocus_components.dart';

/// Spells out what the session will do before it starts. Returns true when the user agrees.
class StartSessionSheet extends StatefulWidget {
  final int minutes;
  final int appCount;
  final StrictModeType mode;
  final bool pinScreen;
  final PermissionStatusState permissions;

  const StartSessionSheet({
    super.key,
    required this.minutes,
    required this.appCount,
    required this.mode,
    required this.pinScreen,
    required this.permissions,
  });

  @override
  State<StartSessionSheet> createState() => _StartSessionSheetState();
}

class _StartSessionSheetState extends State<StartSessionSheet> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final end = DateTime.now().add(Duration(minutes: w.minutes));
    final needsConsent = w.mode == StrictModeType.locked;
    final points = [
      '${w.appCount} ${w.appCount == 1 ? 'app is' : 'apps are'} blocked. '
          'Calls, messages, payments and banking are never blocked${w.pinScreen ? ', but you need to unpin the screen to open them' : ''}.',
      w.mode.exitRule,
      'If Usage Access is turned off, the timer keeps running and Refocus asks you to turn it back on. That time does not count as focus.',
      w.pinScreen
          ? 'Your screen is pinned to Refocus, so Settings and uninstalling are out of reach. To unpin, swipe up and hold, or hold Back and Recents. The session keeps running.'
          : 'If you start to uninstall an app, Refocus reminds you how much time is left. Android always lets you remove it.',
      if (!w.permissions.canShowBlockScreen)
        'The block screen is not allowed yet, so blocked apps only trigger a notification. You can allow it in Settings.',
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Focus until ${TimeUtils.formatTime(end)}', style: context.text.headlineMedium),
            const SizedBox(height: 16),
            for (final point in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 12),
                      child: Icon(Icons.check_rounded, size: 20, color: context.colors.action),
                    ),
                    Expanded(child: Text(point, style: context.text.bodyLarge)),
                  ],
                ),
              ),
            if (needsConsent)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                title: Text('I want this session locked', style: context.text.titleMedium),
              ),
            const SizedBox(height: 12),
            RefocusButton(
              text: 'Start ${TimeUtils.formatDurationMinutes(w.minutes)} session',
              onPressed: needsConsent && !_agreed ? null : () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
            RefocusButton(
              text: 'Go back',
              variant: RefocusButtonVariant.quiet,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
  }
}
