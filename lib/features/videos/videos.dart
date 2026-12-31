import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/models/study_video.dart';
import '../../core/providers/core_providers.dart';

typedef VideoDetails = ({String title, String author, bool isPortrait});

/// Looks up a video's title through YouTube's public oEmbed address. Only the link is sent.
/// Asking for the /shorts/ form gives a portrait size for real Shorts only, however they were linked.
Future<VideoDetails> fetchVideoDetails(VideoLink link) async {
  final page = link.isPlaylist
      ? 'https://www.youtube.com/playlist?list=${link.id}'
      : 'https://www.youtube.com/shorts/${link.id}';
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(Uri.https('www.youtube.com', '/oembed', {'url': page, 'format': 'json'}));
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const VideoException("The owner doesn't allow this video to play in other apps.");
    }
    if (response.statusCode != 200) {
      throw const VideoException("YouTube couldn't find this video. It may be private or deleted.");
    }
    final json = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
    return (
      title: json['title'] as String? ?? 'YouTube video',
      author: json['author_name'] as String? ?? '',
      isPortrait: (json['height'] as num? ?? 0) > (json['width'] as num? ?? 0),
    );
  } on IOException {
    throw const VideoException('No connection to YouTube. Check your internet and try again.');
  } on TimeoutException {
    throw const VideoException('YouTube took too long to answer. Try again.');
  } on FormatException {
    throw const VideoException("YouTube's answer couldn't be read. Try again.");
  } finally {
    client.close(force: true);
  }
}

class VideoException implements Exception {
  final String message;
  const VideoException(this.message);
}

const _isShort = VideoException("That's a Short. Study videos only takes full videos and playlists.");

class VideosNotifier extends StateNotifier<AsyncValue<List<StudyVideo>>> {
  final AppDatabase _database;
  final Future<VideoDetails> Function(VideoLink) _lookup;

  VideosNotifier(this._database, this._lookup) : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    state = await AsyncValue.guard(_database.getStudyVideos);
  }

  /// Throws a [VideoException] with a message for the user.
  Future<StudyVideo> add(String text) async {
    final (:link, :problem) = parseVideoLink(text);
    if (problem == VideoLinkProblem.isShort) throw _isShort;
    if (link == null) throw const VideoException("That isn't a YouTube video or playlist link.");
    final details = await _lookup(link);
    if (details.isPortrait) throw _isShort;
    final video = StudyVideo(
      id: link.id,
      isPlaylist: link.isPlaylist,
      title: details.title,
      author: details.author,
      addedAt: DateTime.now(),
    );
    await _database.saveStudyVideo(video);
    await _load();
    return video;
  }

  Future<void> restore(StudyVideo video) async {
    await _database.saveStudyVideo(video);
    await _load();
  }

  Future<void> remove(StudyVideo video) async {
    await _database.deleteStudyVideo(video.id);
    await _load();
  }
}

final videosProvider = StateNotifierProvider<VideosNotifier, AsyncValue<List<StudyVideo>>>(
  (ref) => VideosNotifier(ref.watch(databaseProvider), fetchVideoDetails),
);

/// Text another app shared to Refocus, waiting to be added.
final sharedLinkProvider = StateProvider<String?>((ref) => null);
