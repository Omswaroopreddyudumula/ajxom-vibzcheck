The backend design for VibzCheck includes the following capabilities:

### 1\. Authentication

- Firebase Authentication supports email/password registration and sign\-in.
- Google sign\-in is integrated through `google_sign_in` and Firebase credentials.
- The authenticated Firebase `uid` is used to identify users across profiles, rooms, memberships, votes, and chat.
- Authentication setup requires enabling providers in Firebase Console and registering Android SHA\-1/SHA\-256 fingerprints.

### 2\. User Profiles and Settings

- User profiles are stored in Firestore.
- Users can update: 
    - Display name
    - Push notification preference
    - Room activity notifications
    - Track\-added notifications
    - Track\-voted notifications
    - Chat notifications
    - Preferred genre/mood tags
- Profile data is represented by `UserModel` and managed through `UserProvider` and `UserRepository`.

### 3\. Rooms and Membership

- Authenticated users can create rooms or join rooms using an invite code.
- Rooms contain metadata such as: 
    - Room name
    - Owner
    - Invite code
    - Public/private status
    - Cover image
    - Member count
    - Track count
    - Creation time
- Memberships are stored separately so each user’s role and active status can be managed.
- Supported membership roles include owner, moderator, and member.
- Backend join logic should: 
    - Validate the invite code
    - Create or reactivate membership
    - Update the user\-room index
    - Increment the room’s member count transactionally
    - Prevent duplicate active joins

### 4\. Shared Room Queue

- Rooms contain song documents representing tracks in the queue.
- Each room song stores: 
    - Spotify track ID
    - User who added it
    - Vote count
    - Queue position
    - Whether it is playing
    - Whether it has been played
    - Added and played timestamps
- Backend operations support: 
    - Adding tracks
    - Removing tracks
    - Reordering the queue
    - Marking tracks played
    - Setting one currently playing track
- Duplicate tracks within a room should be prevented.

### 5\. Spotify Search and Metadata

- Flutter sends Spotify search requests through Firebase Callable Functions.
- The backend keeps the Spotify Client ID and Client Secret private.
- The backend uses Spotify Client Credentials to: 
    - Search public tracks
    - Retrieve track metadata
    - Retrieve artist metadata
    - Retrieve artist genres
- Spotify track data is converted into `SongModel`.
- Canonical track metadata can be cached in `spotifyTracks/{spotifyTrackId}`.
- Spotify access tokens are temporarily cached and refreshed by the backend.
- Spotify user\-specific operations are not required for public search and artist genres.

### 6\. Genre and Mood Metadata

- Spotify tracks do not directly provide a track\-level genre field.
- Genres are obtained from the associated artist records.
- Mood metadata can be handled through: 
    - User\-selected mood tags
    - Community voting on moods
    - Curated mood mappings
    - Another explicitly approved audio\-analysis provider
- Preferred genres/moods can later be used to filter rooms or playlists.

### 7\. Voting

- Individual votes are stored per user, room, and room song.
- A vote contains: 
    - Spotify track ID
    - Room ID
    - Room song ID
    - User UID
    - Vote value
    - Vote timestamp
- Each user should have only one vote per room song.
- Aggregate vote totals should be updated transactionally or through Cloud Functions rather than trusted directly to Flutter clients.

### 8\. Persistent Room Chat

- Chat messages are stored under each room.
- Supported message types include: 
    - Normal text
    - Track added
    - Track voted
    - Track played
    - Member joined
- Chat messages can reference a Spotify track.
- System messages can announce track additions or votes.
- Firestore rules or backend checks must prevent non\-members from reading or sending room chat.

### 9\. Providers and State Management

- The app uses the `provider` package and `ChangeNotifier`.
- Providers expose: 
    - Loading and error state
    - Current user profile
    - Room lists
    - Selected room
    - Membership status
    - Room queue
    - Voting state
    - Spotify search results
    - Artist genres
    - Chat messages
- Providers should call repositories/services and should not contain direct Firestore queries or HTTP requests.

### 10\. Repositories

- Repositories contain Firestore paths, reads, writes, streams, transactions, and document conversions.
- Separate repositories are used for: 
    - Users
    - Rooms
    - Room membership
    - Room songs
    - Canonical Spotify tracks
    - Votes
    - Chat

### 11\. Firebase Cloud Functions

- Cloud Functions provide a secure backend for operations that should not be fully controlled by Flutter.
- Planned functions include: 
    - Spotify search
    - Artist genre lookup
    - Room joining
    - Room creation
    - Track addition/removal
    - Vote aggregation
    - Membership updates
    - Notification triggers
- Callable functions verify Firebase Authentication automatically and should reject unauthenticated requests.

### 12\. Firestore Security Rules

- Rules enforce authentication and user/room authorization.
- Users can modify only their own profiles.
- Room members can access room songs, votes, and chat.
- Aggregate fields should not be directly writable by clients.
- Membership and room\-index writes should be server\-managed.
- Rules must be tested with the Firebase Emulator before deployment.

### 13\. Firebase Console and Deployment Requirements

- Required Firebase products: 
    - Authentication
    - Firestore
    - Cloud Functions
- Required provider setup: 
    - Email/password
    - Google sign\-in
- Required Android setup: 
    - Matching package name
    - SHA\-1 and SHA\-256 fingerprints
    - Refreshed `google-services.json`
    - Google Services Gradle plugin
- Spotify credentials must be stored as Firebase secrets, not in Flutter or Firestore.

### 14\. Remaining Backend Hardening

Before production, the backend should additionally include:

- Stream subscription cleanup and provider disposal
- Transactional aggregate updates
- Duplicate join and duplicate\-track prevention
- Security\-rule tests
- Firebase Emulator testing
- Spotify response validation
- Rate\-limit and API\-error handling
- Notification configuration
- Backup and cost\-monitoring settings

