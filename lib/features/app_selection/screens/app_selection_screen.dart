import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme.dart';
import '../../../core/models/installed_app.dart';
import '../../../core/widgets/refocus_components.dart';
import '../providers/app_selection_provider.dart';

class AppSelectionScreen extends ConsumerStatefulWidget {
  const AppSelectionScreen({super.key});

  @override
  ConsumerState<AppSelectionScreen> createState() => _AppSelectionScreenState();
}

class _AppSelectionScreenState extends ConsumerState<AppSelectionScreen> {
  late final _search = TextEditingController(text: ref.read(appSelectionProvider).searchQuery);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appSelectionProvider);
    final notifier = ref.read(appSelectionProvider.notifier);
    final apps = state.filteredApps;

    return Scaffold(
      appBar: AppBar(
        title: Text(state.selectedCount == 0 ? 'Choose apps' : '${state.selectedCount} apps to block'),
        actions: [
          if (state.selectedCount > 0)
            TextButton(onPressed: () => notifier.setSelected((_) => true, false), child: const Text('Clear')),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextField(
                controller: _search,
                onChanged: notifier.search,
                decoration: InputDecoration(
                  hintText: 'Search apps',
                  prefixIcon: Icon(Icons.search_rounded, color: context.colors.muted),
                ),
              ),
            ),
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: apps.isEmpty ? 1 : apps.length + 1,
                      itemBuilder: (context, i) {
                        if (apps.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: state.allApps.isEmpty
                                ? const EmptyMessage(
                                    title: "Your apps didn't load",
                                    message: 'Close Refocus and open it again.',
                                  )
                                : const EmptyMessage(
                                    title: 'No match',
                                    message: "Payment, banking, phone and message apps aren't listed because Refocus never blocks them.",
                                  ),
                          );
                        }
                        if (i == apps.length) {
                          return Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Payment, banking, phone and message apps are left out because Refocus never blocks them. '
                              'Websites open in a browser, so block your browser too if you need to.',
                              style: context.text.bodySmall,
                            ),
                          );
                        }
                        final app = apps[i];
                        return CheckboxListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                          secondary: _AppIcon(app),
                          title: Text(app.appName, style: context.text.titleMedium),
                          value: app.isSelected,
                          onChanged: (_) => notifier.toggleSelection(app.packageName),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  final InstalledApp app;
  const _AppIcon(this.app);

  @override
  Widget build(BuildContext context) {
    final bytes = app.iconBytes;
    final fallback = Icon(Icons.android_rounded, size: 36, color: context.colors.muted);
    return SizedBox.square(
      dimension: 40,
      child: bytes == null || bytes.isEmpty
          ? fallback
          : Image.memory(bytes, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback),
    );
  }
}
