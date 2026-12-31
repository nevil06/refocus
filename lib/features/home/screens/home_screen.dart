import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/models/focus_session.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/refocus_components.dart';
import '../../app_selection/providers/app_selection_provider.dart';
import '../../focus/providers/focus_session_provider.dart';
import '../../focus/providers/timer_provider.dart';
import '../../focus/widgets/start_session_sheet.dart';
import '../../onboarding/providers/onboarding_provider.dart';
import '../../stats/stats.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _label = TextEditingController();
  bool _isStarting = false;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _say(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  void _setMinutes(int minutes) =>
      ref.read(lastDurationProvider.notifier).set(minutes.clamp(5, AppConstants.maxSessionMinutes));

  Future<void> _start() async {
    if (_isStarting) return;
    FocusScope.of(context).unfocus();
    final apps = ref.read(appSelectionProvider);
    if (apps.selectedCount == 0) {
      _say('Choose at least one app to block first.');
      return;
    }
    final permissions = await ref.read(permissionServiceProvider).checkAllPermissions();
    if (!mounted) return;
    if (!permissions.isCorePermissionGranted) {
      await context.push('/permissions');
      ref.invalidate(permissionStatusProvider);
      return;
    }

    final minutes = ref.read(lastDurationProvider);
    final mode = StrictModeType.fromInt(ref.read(lastModeProvider));
    final pin = ref.read(pinScreenProvider);
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => StartSessionSheet(
        minutes: minutes,
        appCount: apps.selectedCount,
        mode: mode,
        pinScreen: pin,
        permissions: permissions,
      ),
    );
    if (agreed != true || !mounted) return;

    setState(() => _isStarting = true);
    final label = _label.text.trim();
    final started = await ref.read(focusSessionProvider.notifier).startFocusSession(
          durationMinutes: minutes,
          blockedPackages: apps.selectedPackageNames,
          strictModeType: mode,
          label: label.isEmpty ? null : label,
          isScreenPinning: pin,
        );
    if (!mounted) return;
    setState(() => _isStarting = false);
    if (started) {
      ref.read(analyticsServiceProvider).logSessionStarted(
            durationMinutes: minutes,
            strictMode: mode.name,
            isScreenPinned: pin,
            blockedAppsCount: apps.selectedCount,
          );
      context.go('/focus/active');
    } else {
      _say("The session didn't start. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    return SafeArea(
      bottom: false,
      child: session.isSessionActive ? _running(context, session.activeSession!) : _setup(context),
    );
  }

  Widget _today(BuildContext context) {
    final c = context.colors;
    final goal = ref.watch(dailyGoalProvider);
    final stats = ref.watch(statsProvider).valueOrNull;
    final name = ref.watch(userNameProvider);
    final today = stats?.todayMinutes ?? 0;
    final streak = stats?.streakDays ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            name.isEmpty ? 'Today' : 'Hi $name, today',
            '${TimeUtils.formatDurationMinutes(today)} of ${TimeUtils.formatDurationMinutes(goal)}',
          ].join(': '),
          style: context.text.titleMedium,
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: goal == 0 ? 0 : (today / goal).clamp(0.0, 1.0),
            minHeight: 8,
            color: c.sand,
            backgroundColor: c.surfaceStrong,
            semanticsLabel: 'Progress to daily goal',
          ),
        ),
        if (streak > 1) ...[
          const SizedBox(height: 8),
          Text('$streak days in a row', style: context.text.bodyMedium),
        ],
      ],
    );
  }

  Widget _running(BuildContext context, FocusSessionModel session) {
    final timer = ref.watch(timerProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        _today(context),
        const SizedBox(height: 48),
        Text(
          session.label?.isNotEmpty == true ? session.label! : 'Session running',
          style: context.text.titleLarge,
        ),
        Text(TimeUtils.formatRemainingSeconds(timer.remainingSeconds), style: context.text.displayLarge),
        const SizedBox(height: 8),
        Text('Ends at ${TimeUtils.formatTime(session.plannedEndTime)}', style: context.text.bodyLarge),
        const SizedBox(height: 24),
        RefocusButton(text: 'Open timer', onPressed: () => context.go('/focus/active')),
      ],
    );
  }

  Widget _setup(BuildContext context) {
    final minutes = ref.watch(lastDurationProvider);
    final mode = StrictModeType.fromInt(ref.watch(lastModeProvider));
    final apps = ref.watch(appSelectionProvider);
    final permissions = ref.watch(permissionStatusProvider).valueOrNull;
    final groups = appGroups.entries.where((g) => apps.inGroup(g.key).isNotEmpty);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            children: [
              _today(context),
              if (permissions != null && !permissions.isCorePermissionGranted) ...[
                const SizedBox(height: 20),
                Notice(
                  title: 'Blocking needs one permission',
                  message:
                      'Refocus uses Usage Access to see which app is open. It does not use Accessibility, so payment apps keep working.',
                  actionText: 'Set it up',
                  onAction: () async {
                    await context.push('/permissions');
                    ref.invalidate(permissionStatusProvider);
                  },
                ),
              ],
              const SizedBox(height: 28),
              _DurationPicker(minutes: minutes, onChanged: _setMinutes),
              const SizedBox(height: 20),
              TextField(
                controller: _label,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'What are you working on?', counterText: ''),
              ),
              const SectionTitle('Block'),
              if (apps.isLoading)
                const Center(child: CircularProgressIndicator())
              else
                RowGroup(children: [
                  for (final MapEntry(key: group, value: title) in groups)
                    _GroupSwitch(group: group, title: title),
                  RefocusRow(
                    title: 'Choose apps',
                    subtitle: apps.selectedCount == 0 ? 'None chosen' : '${apps.selectedCount} chosen in total',
                    onTap: () => context.push('/apps'),
                  ),
                ]),
              const SectionTitle('If you want to stop early'),
              ChoiceBar<StrictModeType>(
                options: {for (final m in StrictModeType.values) m: m.displayName},
                selected: mode,
                onSelected: (m) => ref.read(lastModeProvider.notifier).set(m.toInt()),
              ),
              const SizedBox(height: 10),
              Text(mode.exitRule, style: context.text.bodyMedium),
              const SizedBox(height: 16),
              RowGroup(children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  title: Text('Pin the screen', style: context.text.titleMedium),
                  subtitle: Text(
                    'Keeps you out of every other app, including Settings and uninstalling.',
                    style: context.text.bodySmall,
                  ),
                  value: ref.watch(pinScreenProvider),
                  onChanged: ref.read(pinScreenProvider.notifier).set,
                ),
              ]),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: RefocusButton(
            text: 'Start ${TimeUtils.formatDurationMinutes(minutes)}',
            onPressed: _isStarting || apps.isLoading ? null : _start,
          ),
        ),
      ],
    );
  }
}

class _GroupSwitch extends ConsumerWidget {
  final String group;
  final String title;
  const _GroupSwitch({required this.group, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps = ref.watch(appSelectionProvider).inGroup(group);
    final chosen = apps.where((a) => a.isSelected).length;
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(title, style: context.text.titleMedium),
      subtitle: Text(
        group == 'youtube'
            ? 'Saved lectures still play in Videos'
            : chosen > 0 && chosen < apps.length
                ? '$chosen of ${apps.length} chosen'
                : apps.map((a) => a.appName).join(', '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.bodySmall,
      ),
      value: chosen > 0,
      onChanged: (on) => ref.read(appSelectionProvider.notifier).setSelected((a) => a.group == group, on),
    );
  }
}

class _DurationPicker extends StatelessWidget {
  final int minutes;
  final ValueChanged<int> onChanged;
  const _DurationPicker({required this.minutes, required this.onChanged});

  int get _step => minutes >= 120 ? 30 : 5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget stepButton(IconData icon, String tooltip, int value) => IconButton.filled(
          tooltip: tooltip,
          style: IconButton.styleFrom(
            backgroundColor: c.surfaceStrong,
            foregroundColor: c.ink,
            minimumSize: const Size(52, 52),
          ),
          icon: Icon(icon),
          onPressed: () => onChanged(value),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Session length ${TimeUtils.formatDurationMinutes(minutes)}. Tap to type a length.',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: AppTheme.radius,
                  onTap: () => _typeLength(context),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(TimeUtils.formatDurationMinutes(minutes), style: context.text.displayLarge),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            stepButton(Icons.remove_rounded, 'Shorter', minutes - (minutes == 120 ? 5 : _step)),
            const SizedBox(width: 8),
            stepButton(Icons.add_rounded, 'Longer', minutes + _step),
          ],
        ),
        const SizedBox(height: 16),
        ChoiceBar<int>(
          options: const {25: '25m', 50: '50m', 90: '1h 30m', 180: '3h', 720: '12h'},
          selected: minutes,
          onSelected: onChanged,
        ),
      ],
    );
  }

  Future<void> _typeLength(BuildContext context) async {
    final result = await showDialog<int>(context: context, builder: (_) => _LengthDialog(minutes: minutes));
    if (result != null) onChanged(result);
  }
}

class _LengthDialog extends StatefulWidget {
  final int minutes;
  const _LengthDialog({required this.minutes});

  @override
  State<_LengthDialog> createState() => _LengthDialogState();
}

class _LengthDialogState extends State<_LengthDialog> {
  late final _controller = TextEditingController(text: '${widget.minutes}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(_controller.text);
    final isValid = value != null && value >= 5 && value <= AppConstants.maxSessionMinutes;
    void save() => isValid ? Navigator.pop(context, value) : null;
    return AlertDialog(
      title: const Text('Session length'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => save(),
        decoration: const InputDecoration(suffixText: 'minutes', helperText: 'From 5 to 720 minutes (12 hours)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: isValid ? save : null, child: const Text('Set')),
      ],
    );
  }
}
