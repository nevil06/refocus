import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../core/models/focus_session.dart';
import '../../core/models/study_video.dart';
import '../../core/providers/core_providers.dart';
import '../../core/widgets/refocus_components.dart';
import '../focus/providers/focus_session_provider.dart';
import 'videos.dart';

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  final _controller = TextEditingController();
  bool _isAdding = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_isAdding || _controller.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isAdding = true;
      _error = null;
    });
    try {
      final video = await ref.read(videosProvider.notifier).add(_controller.text);
      _controller.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved "${video.title}"')));
      }
    } on VideoException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  void _takeShared() {
    final shared = ref.read(sharedLinkProvider);
    if (shared == null) return;
    ref.read(sharedLinkProvider.notifier).state = null;
    _controller.text = shared;
    _add();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    // In a strict session the list is fixed, so it can't turn into a way around the block.
    final isListFixed = session.isSessionActive && session.activeSession!.strictModeType != StrictModeType.off;
    if (ref.watch(sharedLinkProvider) != null && !isListFixed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _takeShared();
      });
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Text('Study videos', style: context.text.headlineLarge),
          const SizedBox(height: 8),
          Text(
            'Save lectures here before you start. They play without the YouTube feed or the Shorts tab, even while YouTube is blocked.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 20),
          if (isListFixed)
            Text(
              'You can add and remove videos again when this session ends.',
              style: context.text.bodyLarge,
            )
          else ...[
            TextField(
              controller: _controller,
              enabled: !_isAdding,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              onSubmitted: (_) => _add(),
              decoration: InputDecoration(
                hintText: 'Paste a YouTube link',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 10),
            RefocusButton(text: _isAdding ? 'Looking it up' : 'Save video', onPressed: _isAdding ? null : _add),
            const SizedBox(height: 8),
            Text('In YouTube you can also tap Share and pick Refocus.', style: context.text.bodySmall),
          ],
          const SizedBox(height: 24),
          ...ref.watch(videosProvider).when(
                loading: () => [const Center(child: CircularProgressIndicator())],
                error: (_, _) => [
                  const EmptyMessage(title: "Your videos didn't load", message: 'Close Refocus and open it again.'),
                ],
                data: (videos) => [
                  if (videos.isEmpty)
                    const EmptyMessage(
                      title: 'Nothing saved yet',
                      message: 'Paste a lecture or a course playlist to start your list.',
                    )
                  else
                    RowGroup(
                      children: [for (final v in videos) _VideoRow(video: v, canRemove: !isListFixed)],
                    ),
                ],
              ),
          const SectionTitle('Shorts outside sessions'),
          Text(
            'YouTube has its own switch for this. Setting the Shorts feed limit to zero turns the feed off all day.',
            style: context.text.bodyMedium,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
              onPressed: () => _showShortsSteps(context, ref),
              child: const Text('Show me how'),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text("Videos play in YouTube's own player.", style: context.text.bodySmall),
              TextButton(
                onPressed: () => ref.read(nativeBridgeProvider).openUrl('https://www.youtube.com/t/terms'),
                child: const Text('YouTube terms'),
              ),
              TextButton(
                onPressed: () => ref.read(nativeBridgeProvider).openUrl('https://policies.google.com/privacy'),
                child: const Text('Google privacy policy'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showShortsSteps(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Turn off the Shorts feed', style: context.text.headlineMedium),
              const SizedBox(height: 16),
              for (final (i, step) in const [
                'Open YouTube and tap You',
                'Tap Settings, then Time management',
                'Tap Shorts feed limit',
                'Choose zero minutes',
              ].indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('${i + 1}. $step', style: context.text.bodyLarge),
                ),
              Text('YouTube still lets you dismiss this limit when it appears.', style: context.text.bodySmall),
              const SizedBox(height: 20),
              RefocusButton(
                text: 'Open YouTube',
                onPressed: () {
                  Navigator.pop(context);
                  ref.read(nativeBridgeProvider).openUrl('https://www.youtube.com');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoRow extends ConsumerWidget {
  final StudyVideo video;
  final bool canRemove;
  const _VideoRow({required this.video, required this.canRemove});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return RefocusRow(
      title: video.title,
      subtitle: [if (video.isPlaylist) 'Playlist', if (video.author.isNotEmpty) video.author].join(', '),
      leading: Icon(
        video.isPlaylist ? Icons.playlist_play_rounded : Icons.play_circle_outline_rounded,
        color: c.action,
        size: 28,
      ),
      trailing: canRemove
          ? IconButton(
              tooltip: 'Remove ${video.title}',
              icon: Icon(Icons.close_rounded, color: c.muted),
              onPressed: () {
                final notifier = ref.read(videosProvider.notifier);
                notifier.remove(video);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Video removed'),
                  persist: false,
                  action: SnackBarAction(label: 'Undo', onPressed: () => notifier.restore(video)),
                ));
              },
            )
          : const SizedBox.shrink(),
      onTap: () => ref
          .read(nativeBridgeProvider)
          .playVideo(id: video.id, isPlaylist: video.isPlaylist, title: video.title),
    );
  }
}
