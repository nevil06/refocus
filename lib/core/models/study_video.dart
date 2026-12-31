/// A YouTube video or playlist saved to watch inside Refocus.
class StudyVideo {
  final String id;
  final bool isPlaylist;
  final String title;
  final String author;
  final DateTime addedAt;

  const StudyVideo({
    required this.id,
    required this.isPlaylist,
    required this.title,
    this.author = '',
    required this.addedAt,
  });

  String get url =>
      isPlaylist ? 'https://www.youtube.com/playlist?list=$id' : 'https://www.youtube.com/watch?v=$id';

  factory StudyVideo.fromMap(Map<String, dynamic> map) => StudyVideo(
        id: map['id'] as String,
        isPlaylist: map['is_playlist'] == 1,
        title: map['title'] as String,
        author: map['author'] as String? ?? '',
        addedAt: DateTime.fromMillisecondsSinceEpoch(map['added_at'] as int),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'is_playlist': isPlaylist ? 1 : 0,
        'title': title,
        'author': author,
        'added_at': addedAt.millisecondsSinceEpoch,
      };
}

enum VideoLinkProblem { notYouTube, isShort }

typedef VideoLink = ({String id, bool isPlaylist});

/// Finds a YouTube video or playlist in pasted or shared text.
({VideoLink? link, VideoLinkProblem? problem}) parseVideoLink(String text) {
  const notYouTube = (link: null, problem: VideoLinkProblem.notYouTube);
  final match = RegExp(r'(?<![\w.-])(?:https?://)?(?:[\w-]+\.)*(?:youtube\.com|youtu\.be)/\S+', caseSensitive: false)
      .firstMatch(text);
  if (match == null) return notYouTube;
  final raw = match.group(0)!;
  final uri = Uri.tryParse(raw.startsWith('http') ? raw : 'https://$raw');
  if (uri == null) return notYouTube;
  final host = uri.host.toLowerCase();
  if (host != 'youtu.be' && host != 'youtube.com' && !host.endsWith('.youtube.com')) return notYouTube;

  final path = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (path.isNotEmpty && path.first == 'shorts') return (link: null, problem: VideoLinkProblem.isShort);

  String? videoId;
  if (host == 'youtu.be') {
    videoId = path.firstOrNull;
  } else if (path.firstOrNull == 'watch') {
    videoId = uri.queryParameters['v'];
  } else if (path.length > 1 && (path.first == 'live' || path.first == 'embed')) {
    videoId = path[1];
  }
  if (videoId != null && RegExp(r'^[\w-]{11}$').hasMatch(videoId)) {
    return (link: (id: videoId, isPlaylist: false), problem: null);
  }
  final list = uri.queryParameters['list'];
  if (list != null && RegExp(r'^[\w-]{12,64}$').hasMatch(list)) {
    return (link: (id: list, isPlaylist: true), problem: null);
  }
  return notYouTube;
}
