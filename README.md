# Mini AI Chat App

Flutter × Firebase × Clean Architecture × BLoC

## Quick Start

### 1. Prerequisites
- Flutter >= 3.22 (stable)
- Firebase CLI + FlutterFire CLI
- Apple Developer account (Sign in with Apple)

### 2. Install
```bash
flutter pub get
```

### 3. Firebase Setup
```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=YOUR_PROJECT_ID
```

### 4. Google Sign-In — Android
Add SHA-1 + SHA-256 to Firebase console -> Android app
```bash
cd android && ./gradlew signingReport
```

### 5. Google Sign-In — iOS
Add REVERSED_CLIENT_ID from GoogleService-Info.plist to Info.plist URL Schemes.

### 6. Sign in with Apple (iOS)
Enable capability in Xcode -> Signing & Capabilities -> Sign in with Apple

### 7. Env
```bash
cp .env.example .env
```

### 8. Firestore Rules
```bash
firebase deploy --only firestore:rules
```

### 9. Run
```bash
flutter run
```

## Architecture
```
Presentation (BLoC) -> Domain (UseCases, Entities) -> Data (Repos, DataSources)
```
- Clean Architecture — strict one-way dependency
- BLoC for state management
- Either<Failure,T> for typed errors
- GetIt for dependency injection
- Firestore (remote) + SharedPreferences (guest/local)

## AI Responses
Responses are simulated locally. Replace AiDataSourceImpl.streamResponse()
with an HTTP POST to a Firebase Cloud Function that proxies your LLM API key.
