import 'dart:async';
import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/models/focus_session.dart';
import '../../../core/widgets/refocus_components.dart';

/// Asks for confirmation before a session ends early. Stricter modes make it take longer, but every
/// mode has a way out.
class StrictModeStopDialog extends StatefulWidget {
  final StrictModeType strictModeType;
  final VoidCallback onConfirmStop;

  const StrictModeStopDialog({super.key, required this.strictModeType, required this.onConfirmStop});

  static Future<void> show(
    BuildContext context, {
    required StrictModeType strictModeType,
    required VoidCallback onConfirmStop,
  }) =>
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => StrictModeStopDialog(strictModeType: strictModeType, onConfirmStop: onConfirmStop),
      );

  static int waitSecondsFor(StrictModeType mode) => switch (mode) {
        StrictModeType.off => 0,
        StrictModeType.friction => 5,
        StrictModeType.locked => 60,
      };

  @override
  State<StrictModeStopDialog> createState() => _StrictModeStopDialogState();
}

class _StrictModeStopDialogState extends State<StrictModeStopDialog> {
  late int _countdown = StrictModeStopDialog.waitSecondsFor(widget.strictModeType);
  Timer? _timer;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (_countdown > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _countdown--);
        if (_countdown <= 0) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.strictModeType;
    final isLocked = mode == StrictModeType.locked;
    final needsWord = mode != StrictModeType.off;
    final canStop = _countdown <= 0 && (!needsWord || _controller.text.trim().toUpperCase() == 'STOP');

    return AlertDialog(
      title: Text(isLocked ? 'Emergency exit' : 'End this session?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isLocked
                  ? 'Calls, messages and payments already work without ending the session. If you still need out, wait a minute and type STOP.'
                  : 'Your apps unlock and the session is saved as ended early.',
            ),
            if (needsWord) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Type STOP'),
              ),
            ],
            if (_countdown > 0) ...[
              const SizedBox(height: 12),
              Text('You can end it in $_countdown seconds', style: context.text.bodyMedium),
            ],
          ],
        ),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        RefocusButton(
          text: 'Keep focusing',
          isFullWidth: false,
          onPressed: () => Navigator.pop(context),
        ),
        RefocusButton(
          text: 'End session',
          variant: RefocusButtonVariant.danger,
          isFullWidth: false,
          onPressed: canStop
              ? () {
                  Navigator.pop(context);
                  widget.onConfirmStop();
                }
              : null,
        ),
      ],
    );
  }
}
