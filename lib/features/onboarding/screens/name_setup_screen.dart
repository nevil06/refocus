import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/refocus_components.dart';
import '../providers/onboarding_provider.dart';

class NameSetupScreen extends ConsumerStatefulWidget {
  const NameSetupScreen({super.key});

  @override
  ConsumerState<NameSetupScreen> createState() => _NameSetupScreenState();
}

class _NameSetupScreenState extends ConsumerState<NameSetupScreen> {
  late final _controller = TextEditingController(text: ref.read(userNameProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    await ref.read(userNameProvider.notifier).setUserName(_controller.text);
    if (mounted) context.push('/onboarding/permissions');
  }

  @override
  Widget build(BuildContext context) {
    final hasName = _controller.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What should we call you?', style: context.text.headlineLarge),
              const SizedBox(height: 8),
              Text('Your name stays on this phone.', style: context.text.bodyLarge),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                maxLength: 30,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _continue(),
                decoration: const InputDecoration(hintText: 'Your name', counterText: ''),
              ),
              const Spacer(),
              RefocusButton(
                text: hasName ? 'Continue' : 'Skip',
                variant: hasName ? RefocusButtonVariant.primary : RefocusButtonVariant.quiet,
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
