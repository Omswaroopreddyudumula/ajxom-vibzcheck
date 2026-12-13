class UserModel {
  final String uid;
  final String displayName;
  final String email; 
  final bool pushNotificationsEnabled;
  final bool pushEnabled;
  final bool roomActivityEnabled;
  final bool trackAddedEnabled;
  final bool trackVotedEnabled;
  final bool chatMessageEnabled;
  final List<String> preferredGenreTags;
  final DateTime createdWhen;
  final DateTime lastUpdated;

  const UserModel({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.pushNotificationsEnabled,
    required this.pushEnabled,
    required this.roomActivityEnabled,
    required this.trackAddedEnabled,
    required this.trackVotedEnabled,
    required this.chatMessageEnabled,
    required this.preferredGenreTags,
    required this.createdWhen,
    required this.lastUpdated,  
  });
}