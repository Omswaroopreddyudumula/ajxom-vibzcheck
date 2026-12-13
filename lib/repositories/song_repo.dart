import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/song_model.dart';

class SongRepo {
  final FirebaseFirestore _firestore;

  SongRepo(this._firestore);

  CollectionReference<Map<String, dynamic>> get _songs =>
      _firestore.collection('spotifyTracks');

  Future<void> cacheSong(SongModel song) async {
    await _songs
        .doc(song.spotifyTrackId)
        .set(song.toFirestore(), SetOptions(merge: true));
  }

  Future<SongModel?> getSong(String spotifyTrackId) async {
    final snapshot = await _songs.doc(spotifyTrackId).get();

    if (!snapshot.exists || snapshot.data() == null) {
      return null;
    }

    return SongModel.fromFirestore(snapshot.data()!);
  }

  Future<void> updateGenresAndMoods({
    required String spotifyTrackId,
    required List<String> genres,
    required List<String> moodTags,
  }) async {
    await _songs.doc(spotifyTrackId).set({
      'genres': genres,
      'moodTags': moodTags,
      'metadataUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
