# Vibzcheck

**A collaborative music app by Team AjxOm**

Vibzcheck gives friends one shared space to discover music, vote on the next track and chat. Built with Flutter and Firebase, the application keeps room membership, playlists and conversations synchronized across connected users.

## Team

| Member | Responsibilities |
|---|---|
| Om Swaroop Reddy Udumula | Flutter frontend, screen navigation, UI state, repository adapter, integration verification and Android release |
| A.J. Orea | Backend foundation, data models, repositories, providers, authentication services and Spotify integration |

**Course:** Mobile App Development  
**Project:** Final Group Project — Undergraduate Track

## Downloads

- [Final PowerPoint Presentation](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/releases/download/final-project-2026-12-13/AjxOm_Vibzcheck_Final_Presentation.pptx)
- [Android APK](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/releases/download/final-project-2026-12-13/AjxOm_Vibzcheck.apk)
- [Release Page](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/releases/tag/final-project-2026-12-13)

## Features

### Accounts and profiles

- Email/password registration, sign-in and sign-out.
- Google sign-in integration and password reset.
- Persistent listener name, preferred moods and appearance settings.
- Profile image uploads with progress feedback.

### Shared listening rooms

- Create a room or join through an invitation code.
- Separate owner and member permissions.
- Owner controls for removing members and tracks.
- Search rooms and combine mood filters.

### Spotify search and queue

- Search Spotify tracks through a server-side integration.
- Add tracks to a room without duplicate entries.
- Display artwork, artist information and preview availability.
- Open tracks in Spotify when a preview is unavailable.

### Voting

- One active vote per listener per track.
- Revoke a vote by selecting it again.
- Firestore transactions maintain shared vote totals.
- Deterministic ordering uses votes, added time and stable identifiers.

### Room chat

- Persistent, member-only conversations.
- Consistent ordering using server timestamps.
- Pending messages synchronize after reconnection.
- Stable message identifiers prevent duplicate retries.

### Next-track recommendations

- Rank up to three tracks using votes and completed-preview listens.
- Prioritize artist variety during selection.
- Explain recommendations through **Why these?**
- Fall back to recent additions when feedback is insufficient.
- Let listeners switch to recent order.

### Preview playback

- Playback controls for available 30-second previews.
- Persistent caching for audio explicitly permitted for download.
- Saved-preview management and removal.
- Clear handling of unavailable previews.

## Approved Wireframe

![Vibzcheck wireframe](docs/Vibzcheck_Wireframe.png)

The application follows six connected screens:

1. Sign in
2. My rooms
3. Shared room and queue
4. Search and add tracks
5. Room chat
6. Profile and settings

## Technology Stack

| Layer | Technology |
|---|---|
| Interface | Flutter and Dart |
| Application state | ChangeNotifier, screen state and Firestore streams |
| Authentication | Firebase Authentication |
| Persistent data | Cloud Firestore |
| Image storage | Firebase Storage |
| Server operations | TypeScript Cloud Functions on Node.js 22 |
| Notifications | Firebase Cloud Messaging |
| Runtime settings | Firebase Remote Config |
| Monitoring | Firebase Analytics and Crashlytics |
| Music metadata | Spotify Web API |
| Verification | Flutter tests, Firebase emulators and GitHub Actions |

## Architecture

```text
Flutter screens
      ↓
AppController and repository interface
      ↓
Firebase repository adapter
      ↓
Authentication, Firestore, Storage and Cloud Functions
      ↓
Firestore streams return updates to the interface
```

Screens manage temporary input, loading and validation states. The repository adapter maps those actions to the shared Firebase data model.

Protected operations, including room membership changes and vote totals, run through authenticated Cloud Functions. Spotify credentials remain in Secret Manager.

See [A.J.’s backend overview](backend_overview.md) for the backend structure and service responsibilities.

## Firestore Data Model

| Path | Purpose |
|---|---|
| `users/{uid}` | Listener profile and preferences |
| `userRooms/{uid}/rooms/{roomId}` | Listener’s room index |
| `roomMembers/{roomId}/members/{uid}` | Active membership and role |
| `rooms/{roomId}` | Room metadata |
| `rooms/{roomId}/songs/{trackId}` | Track metadata and aggregate signals |
| `rooms/{roomId}/songs/{trackId}/votes/{uid}` | Individual votes |
| `rooms/{roomId}/messages/{messageId}` | Room conversation |
| `roomInvites/{code}` | Invitation details and expiry |

Security rules restrict access according to identity, membership and ownership. Composite indexes support the queue queries.

## Firebase Integration

- **Authentication:** account access, Google integration and password reset.
- **Firestore:** persistent profiles, memberships, queues, votes and chat.
- **Storage:** profile images with ownership, file-type and size rules.
- **Messaging:** room notifications, in-app alerts and authorized navigation.
- **Functions:** callable room operations and Firestore notification triggers.
- **Remote Config:** recommendation and seasonal-theme flags.
- **Analytics:** custom events and an account-onboarding funnel.
- **Crashlytics:** crash reporting with a controlled test-crash verification.

## Local Recommendation Helper

The helper combines two normalized signals:

```text
Score = 0.70 × normalized votes
      + 0.30 × normalized completed-preview listens
```

It first selects different artists, then fills remaining positions from the ranked candidates. Score ties prefer newer additions and stable identifiers.

The evaluation compares the helper against the three most recently added tracks across four fixed synthetic scenarios.

| Measure | Helper | Recency baseline |
|---|---:|---:|
| Mean precision-at-3 | 0.917 | 0.833 |

The novelty scenario exposes a failure case: historical popularity can displace a relevant new track. The recent-order override gives listeners an alternative.

Evaluation uses synthetic room signals. The helper runs locally and does not send chat or account information to an external AI service.

Run the evaluation:

```bash
dart run tool/evaluate_helper.dart
```

## Run Locally

### Environment

- Flutter **3.47.2**
- Dart **3.13.2**
- Android SDK and an Android device or emulator
- Node.js **22** for backend development
- JDK **21** for Firebase emulator checks

### Flutter application

```bash
git clone https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck.git
cd ajxom-vibzcheck
flutter pub get
flutter run
```

The Android client configuration targets the team Firebase project, `aj-om-vibzcheck`. Server deployment requires authorized access to that project.

For the explicitly fictional interface preview:

```bash
flutter run --dart-define=VIBZCHECK_DEMO=true
```

This preview mode uses local demo data instead of Firebase.

### Backend build

```bash
npm --prefix functions ci
npm --prefix functions run build
```

Spotify credentials belong in Firebase Secret Manager. Never place secrets, service-account keys or signing credentials in the repository.

## Testing

### Flutter analysis and tests

```bash
flutter analyze
flutter test
```

### Firebase emulator tests

```bash
npx firebase-tools@15.35.0 emulators:exec \
  --only firestore,auth,storage \
  --project demo-vibzcheck \
  'npm --prefix functions test'
```

### Verified behavior

Retained checks cover:

- **34 Flutter unit/widget tests** and **20 backend, security and deployment-contract tests**.
- Live email authentication, profile persistence and room sharing.
- Spotify search, track addition and duplicate prevention.
- Concurrent voting and repeated-vote handling.
- Member-authorized chat and image upload/download.
- Native Android navigation and sign-in recovery.
- Remote Config changes and real FCM topic notification navigation.
- Offline playback and relaunch using an original permitted test tone.
- Recommendation evaluation against recency.

[View the passing main-branch verification](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/actions/runs/49187459754).

## Install the APK

1. Download the APK from the release link above.
2. Open it on an Android device or install it on an Android emulator.
3. Allow installation from the download source if Android prompts.
4. Open Vibzcheck and register a permitted demonstration account.

For an emulator or connected device:

```bash
adb install -r AjxOm_Vibzcheck.apk
```

**APK SHA-256**

```text
ea6a37d584cbd7aa8edd04396ebb707e899996272e09a02194bea43413511302
```

## Contributions

The repository preserves both members’ commit history and the merged integration work.

- [Frontend and backend integration — PR #1](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/pull/1)
- [Verification and feature completion — PR #3](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/pull/3)
- [A.J.’s backend overview — PR #4](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/pull/4)
- [Spotify compatibility fix — PR #5](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/pull/5)
- [Native live-app walkthrough — PR #6](https://github.com/Omswaroopreddyudumula/ajxom-vibzcheck/pull/6)

## Scope and Future Improvements

Spotify controls preview availability and licensing. Downloads require explicit permission; offline cache verification uses an original synthetic audio fixture.

The recommendation results come from fixed scenarios rather than a user study. Future work includes broader device and accessibility checks, more diverse recommendation scenarios and exploration policies that give new music more visibility.

Development assistance, verification and attribution are documented in the team’s [AI assistance record](AI_Assitance_REcord.md).
