class ListenerProfile {
  const ListenerProfile({
    required this.id,
    required this.name,
    this.photoUrl,
    this.moods = const [],
    this.notifications = false,
    this.darkMode = false,
  });
  final String id, name;
  final String? photoUrl;
  final List<String> moods;
  final bool notifications, darkMode;
  ListenerProfile copyWith({
    String? name,
    String? photoUrl,
    List<String>? moods,
    bool? notifications,
    bool? darkMode,
  }) => ListenerProfile(
    id: id,
    name: name ?? this.name,
    photoUrl: photoUrl ?? this.photoUrl,
    moods: moods ?? this.moods,
    notifications: notifications ?? this.notifications,
    darkMode: darkMode ?? this.darkMode,
  );
}

class MusicRoom {
  const MusicRoom({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    this.trackCount = 0,
    this.tags = const [],
  });
  final String id, name, ownerId;
  final List<String> memberIds, tags;
  final int trackCount;
  bool isOwner(String uid) => ownerId == uid;
  bool contains(String uid) => memberIds.contains(uid);
}

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.addedAt,
    this.artworkUrl,
    this.spotifyUrl,
    this.previewUrl,
    this.votes = 0,
    this.voterIds = const [],
    this.tags = const [],
    this.listens = 0,
    this.cachePermitted = false,
  });
  final String id, title, artist;
  final DateTime addedAt;
  final String? artworkUrl, spotifyUrl, previewUrl;
  final int votes, listens;
  final List<String> voterIds, tags;
  final bool cachePermitted;
  MusicTrack withVotes(List<String> voters) => MusicTrack(
    id: id,
    title: title,
    artist: artist,
    addedAt: addedAt,
    artworkUrl: artworkUrl,
    spotifyUrl: spotifyUrl,
    previewUrl: previewUrl,
    votes: voters.length,
    voterIds: voters,
    tags: tags,
    listens: listens,
    cachePermitted: cachePermitted,
  );
}

class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.text,
    required this.createdAt,
    this.pending = false,
  });
  final String id, authorId, authorName, text;
  final DateTime createdAt;
  final bool pending;
}

class ServiceFailure implements Exception {
  const ServiceFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

String? validateEmail(String value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())
    ? null
    : 'Enter a valid email address.';
String? validateName(String value) => value.trim().isEmpty
    ? 'Enter a name.'
    : value.trim().length > 60
    ? 'Use 60 characters or fewer.'
    : null;
String? validateMessage(String value) => value.trim().isEmpty
    ? 'Write a message first.'
    : value.trim().length > 500
    ? 'Use 500 characters or fewer.'
    : null;

List<MusicTrack> orderedQueue(Iterable<MusicTrack> values) {
  final tracks = values.toList();
  tracks.sort((a, b) {
    final votes = b.votes.compareTo(a.votes);
    if (votes != 0) return votes;
    final time = a.addedAt.compareTo(b.addedAt);
    return time != 0 ? time : a.id.compareTo(b.id);
  });
  return tracks;
}
