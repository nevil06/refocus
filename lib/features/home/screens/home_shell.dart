import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../settings/screens/settings_screen.dart';
import '../../stats/stats_screen.dart';
import '../../videos/videos_screen.dart';
import 'home_screen.dart';

enum HomeTab { focus, videos, stats, settings }

final homeTabProvider = StateProvider<HomeTab>((ref) => HomeTab.focus);

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(homeTabProvider);
    return PopScope(
      canPop: tab == HomeTab.focus,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(homeTabProvider.notifier).state = HomeTab.focus;
      },
      child: Scaffold(
        body: IndexedStack(
          index: tab.index,
          children: const [HomeScreen(), VideosScreen(), StatsScreen(), SettingsScreen()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab.index,
          onDestinationSelected: (i) {
            FocusScope.of(context).unfocus();
            ScaffoldMessenger.of(context).clearSnackBars();
            ref.read(homeTabProvider.notifier).state = HomeTab.values[i];
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.hourglass_empty_rounded), label: 'Focus'),
            NavigationDestination(icon: Icon(Icons.play_circle_outline_rounded), label: 'Videos'),
            NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Stats'),
            NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
          ],
        ),
      ),
    );
  }
}
