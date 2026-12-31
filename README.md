# Crimson Cinemas

**Crimson Cinemas** (Android launcher name: **Crimson**) is a Flutter and Firebase cinema ticket-booking application for Saddar Branch, Peshawar. Users can sign in or continue as guests, browse live movie catalogues and showtimes backed by Cloud Firestore, pick seats with real-time availability updates, complete a simulated payment flow with atomic duplicate-seat protection, and view persisted digital tickets.

---

## Features

- **Firebase Authentication:** Email/password registration and login, anonymous guest access, password reset emails, and Google Sign-In integration.
- **Live Movie Catalogue:** Firestore-backed **Now Showing** and **Coming Soon** tabs, featured banner, full catalog view, and remote movie posters with gradient fallbacks.
- **Movie Details & Showtimes:** Dynamic upcoming showtime loading filtered by movie, date grouping, and automatic filtering of past showtimes.
- **Real-Time Seat Selection:** 6×8 interactive seat map (`A1`–`F8`) streaming live booked seats from Firestore and automatically removing seats claimed by other users.
- **Atomic Booking & Duplicate-Seat Protection:** Firestore transactions verify showtime existence and seat availability before atomically writing both the booking and seat lock documents.
- **Simulated Payment Flow:** Contact validation and simulated payment method selection (Debit/Credit Card, Easypaisa, JazzCash) with a fixed Rs. 50 service fee.
- **Digital Tickets & Booking History:** Real-time ticket history persisted per user in Firestore, displaying movie, date, showtime, hall, seats, customer details, total, and unique `CC-XXXXXXXX` token.
- **Settings & Session Management:** Account summary, UI preference toggles, and confirmed sign-out.

---

## Technologies & Packages

| Category | Technology / Package |
|---|---|
| Framework | Flutter (Material 3), Dart SDK `>=3.0.0 <4.0.0` |
| Backend | Firebase (`firebase_core: ^5.1.0`) |
| Authentication | Firebase Authentication (`firebase_auth: ^7.0.1`), Google Sign-In (`google_sign_in: ^7.2.0`) |
| Database | Cloud Firestore (`cloud_firestore: ^7.1.0`) |
| Linting & Testing | `flutter_test`, `flutter_lints: ^6.0.0` |
| Migration & Rules Testing | Node.js tools (`firebase-admin`, `@firebase/rules-unit-testing`, `firebase-tools`) |

---

## Architecture

Crimson Cinemas follows a lightweight layered Flutter + Firebase architecture:

- **Entry Point (`lib/main.dart`):** Initializes Flutter bindings, Firebase (`DefaultFirebaseOptions.currentPlatform`), optional debug-only Firebase Emulator routing (`--dart-define=USE_FIREBASE_EMULATOR=true`), and `GoogleSignIn` on non-web platforms, then launches `CrimsonApp` (`MaterialApp`).
- **Auth State Gate (`lib/auth/auth_gate.dart`):** Subscribes to `FirebaseAuth.instance.authStateChanges()`. When unauthenticated, renders `LoginScreen`. When signed in, connects the singleton `BookingStore` to the user's bookings stream, syncs the user's profile to `users/{uid}`, and renders `HomeScreen`.
- **Service & State Layer (`lib/data/`):**
  - `FirestoreService` encapsulates Firestore reads for `movies`, `showtimes`, live `seats` streams, and `users/{uid}` profile writes.
  - `BookingStore` (`ChangeNotifier`) streams `bookings` for the signed-in user, exposes sorted `CinemaTicket` history, and executes atomic booking transactions via `addTicket(...)`.
- **UI Layer (`lib/screens/`, `lib/widgets/`, `lib/theme/`):** Stateless and stateful Material 3 screens sharing centralized color and typography tokens (`AppColors`, `AppSizes`, `AppTheme`).

---

## Authentication System

Implemented in `lib/screens/login_screen.dart`, `lib/auth/auth_gate.dart`, and `lib/screens/settings_screen.dart`:

- **Email/Password Registration & Sign-In:** Validates email format and password length (`>= 6` characters for registration) and authenticates via `signInWithEmailAndPassword` / `createUserWithEmailAndPassword`.
- **Guest (Anonymous) Login:** Uses `FirebaseAuth.instance.signInAnonymously()`. Guest bookings are flagged with `isGuest: true` to satisfy Firestore security rules.
- **Password Reset:** Opens an in-app dialog that calls `FirebaseAuth.instance.sendPasswordResetEmail(email: ...)`.
- **Google Sign-In:**
  - **Web:** Uses `FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider())` (skips `GoogleSignIn.instance.initialize()` on web).
  - **Android:** Initializes `GoogleSignIn.instance` at startup and exchanges the ID token via `GoogleAuthProvider.credential(idToken: ...)` and `signInWithCredential`. End-to-end Google Sign-In on Android requires matching SHA-1/SHA-256 app signing fingerprints and Google provider activation in the Firebase Console; it has not been verified on iOS or desktop platforms.
- **User Profile Sync:** On every sign-in, `FirestoreService.saveUserProfile(user)` creates or updates `users/{uid}` with `uid`, `email`, `displayName`, `isAnonymous`, and server timestamps.

---

## Core User Flows

### Movie Catalogue & Coming Soon
- `HomeScreen` loads all movies from the Firestore `movies` collection via `FirestoreService.loadMovies()` and splits them by `isComingSoon` into **Now showing** and **Coming soon** tabs.
- The first Now Showing movie is highlighted as a Featured card; **See all** opens `MovieCatalogScreen`.
- Coming Soon movies with `bookingAvailable == false` show a **"Coming soon"** informational dialog instead of allowing ticket booking.
- Posters are loaded from remote URLs with a multi-color gradient fallback if offline or unreachable.

### Movie Details, Dates & Showtimes
- `MovieDetailsScreen` queries `showtimes` where `movieId == movie.id`, sorts chronologically by ISO date and 24-hour time, and hides past showtimes (`Showtime.isPast`).
- Available showtimes are grouped by `showDate` and presented as selectable `ChoiceChip` slots (defaulting to `5:30 PM` on the earliest upcoming date when available).

### Seat Selection & Live Availability
- `SeatSelectionScreen` displays 48 seats across rows `A`–`F` (8 seats per row with a center aisle).
- Live seat availability is streamed from `showtimes/{showtimeId}/seats` via `FirestoreService.watchBookedSeats(showtimeId)` and merged with the current user's known booked seats.
- If another user books a currently selected seat while the user is on the screen, that seat is automatically deselected with an on-screen notice.

### Booking & Simulated Payment Flow
- `PaymentScreen` displays the booking summary (movie, show date/time, hall, selected seats, Rs. 50 service fee, and total `price * seats + 50`).
- Validates customer full name (`>= 2` characters) and phone number (`7`–`15` digits).
- Offers **Debit / credit card**, **Easypaisa**, and **JazzCash** UI options. **Payment is completely simulated**—no real payment gateway is connected and no real financial transactions occur.
- Pressing **Confirm booking** calls `bookingStore.addTicket(...)`. A confirmation dialog is shown **only** after Firestore commits the transaction.

---

## Firestore Database Structure

| Collection / Path | Purpose | Key Fields |
|---|---|---|
| `users/{uid}` | Signed-in user profile metadata | `uid`, `email`, `displayName`, `isAnonymous`, `createdAt`, `updatedAt` |
| `movies/{movieId}` | Movie catalogue entries (13 movies) | `id`, `title`, `genre`, `duration`, `rating`, `story`, `price`, `colors`, `posterUrl`, `bookingAvailable`, `isComingSoon`, `showDates`, `showTimesByDate` |
| `showtimes/{showtimeId}` | Scheduled movie showtimes (78 showtimes) | `id`, `movieId`, `movieTitle`, `hall`, `showDate`, `showTime`, `timeIndex`, `date`, `time`, `bookingAvailable` |
| `showtimes/{showtimeId}/seats/{seatId}` | Atomic seat lock documents (`A1`–`F8`) | `seatId`, `bookingId`, `userId`, `bookedAt` |
| `bookings/{bookingId}` | Confirmed user ticket records | `userId`, `isGuest`, `customerName`, `phoneNumber`, `movieId`, `movieTitle`, `movieSnapshot`, `showtimeId`, `hall`, `showDate`, `showTime`, `timeIndex`, `seats`, `total`, `token`, `bookedAt` |

Security rules are defined in `firestore.rules`:
- Users can only read their own `users/{uid}` and `bookings/{bookingId}` documents.
- `movies` and `showtimes` are read-only for signed-in users (admin claim required for writes).
- `seats/{seatId}` and `bookings/{bookingId}` are create-only (`update` and `delete` denied) and enforce strict field allowlists, UID ownership, and `isGuest` matching the auth token's `sign_in_provider`.

---

## Booking Transaction, Duplicate-Seat Protection & Nested-Array Fix

### Atomic Booking Transaction (`lib/data/booking_store.dart`)
`BookingStore.addTicket(...)` pre-generates a single `bookings/{bookingId}` reference and executes a Firestore `runTransaction`:
1. Reads `showtimes/{showtimeId}` and throws `ShowtimeUnavailableException` if it does not exist.
2. Reads each requested `showtimes/{showtimeId}/seats/{seatId}` document:
   - If any seat already exists for another booking, the transaction aborts with `SeatUnavailableException` and writes nothing.
   - If all requested seats already exist with the exact same `bookingId` and `userId` (possible if a prior attempt committed right before a network disconnect), the retry completes idempotently without creating duplicate bookings.
3. Atomically writes `bookings/{bookingId}` and every `showtimes/{showtimeId}/seats/{seatId}` document with `FieldValue.serverTimestamp()`.
4. Retries up to 3 times with exponential backoff (`500ms`, `1000ms`) strictly for transient Firestore errors (`unavailable`, `deadline-exceeded`, `aborted`).

### Nested-Array Serialization Fix (`lib/data/sample_data.dart`)
Previously, Android bookings failed with `[cloud_firestore/unknown] null` because `Movie.toFirestore()` embedded `showTimesByDate` inside `movieSnapshot` as a nested array (`List<List<String>>`). The native Android Firestore SDK rejects nested arrays client-side with `IllegalArgumentException: Nested arrays are not supported`, and `cloud_firestore`'s Android `ExceptionConverter` converts non-`FirebaseFirestoreException` errors into an empty error map (`code: unknown`, `message: null`).

**Fix implemented:**
- `Movie.toFirestore()` now serializes `showTimesByDate` as a Firestore-safe indexed map (`{'0': ['5:30 PM', ...], '1': ['5:30 PM', ...]}`), eliminating nested arrays completely.
- `Movie.fromFirestore()` transparently parses both the new indexed-map format (used in booking `movieSnapshot` documents) and the legacy nested-list format (used in existing `movies/*` documents) without requiring production data migration.

---

## Ticket Generation & History

- Confirmed bookings generate a unique token `CC-<FIRST 8 CHARS OF BOOKING ID>` and are stored in `bookings/{bookingId}`.
- `BookingStore` maintains a real-time Firestore snapshot listener on `bookings` filtered by `userId == currentUser.uid`, sorted by show date/time and booking timestamp.
- `TicketScreen` renders each `CinemaTicket` card with cinema branch, movie title, customer name and phone number, date, time, hall (`ticket.hall`), seats, QR code graphic, ticket token, and total amount. Tickets persist across app restarts.

---

## Project Structure

```text
Crimson_Cinema_Project/
├── android/
│   └── app/
│       ├── build.gradle.kts                 # Android build config (applicationId: com.example.my_first_project)
│       ├── google-services.json             # Android Firebase config (not committed with secrets)
│       └── src/main/
│           ├── AndroidManifest.xml          # App launcher label ("Crimson") and activity config
│           └── res/                         # Android launcher icons (mipmap-* & adaptive icon XML)
├── assets/
│   └── icon/
│       └── app_icon.png                     # High-resolution Crimson app launcher icon source
├── lib/
│   ├── auth/
│   │   └── auth_gate.dart                   # Auth state router, BookingStore lifecycle, profile sync
│   ├── data/
│   │   ├── booking_store.dart               # CinemaTicket model, booking stream, atomic addTicket()
│   │   ├── firestore_service.dart           # Firestore reads/streams and user profile persistence
│   │   ├── sample_data.dart                 # Movie model (Firestore-safe serialization) and catalog defaults
│   │   └── showtime.dart                    # Showtime model, sorting, and past-showtime detection
│   ├── screens/
│   │   ├── login_screen.dart                # Email/password, Google, Guest login, and password reset
│   │   ├── home_screen.dart                 # Featured movie, Now Showing / Coming Soon tabs, nav bar
│   │   ├── movie_catalog_screen.dart        # Full movie grid view
│   │   ├── movie_details_screen.dart        # Story, metadata, date & showtime picker
│   │   ├── seat_selection_screen.dart       # Interactive 48-seat map with live availability
│   │   ├── payment_screen.dart              # Contact form, simulated payment, booking confirmation
│   │   ├── ticket_screen.dart               # Persisted digital tickets list
│   │   └── settings_screen.dart             # Profile summary, toggles, sign-out
│   ├── theme/
│   │   └── app_theme.dart                   # Brand colors, spacing, and Material 3 theme
│   ├── widgets/
│   │   ├── brand_title.dart                 # "Crimson Cinemas" stylized title
│   │   ├── movie_card.dart                  # Movie grid card
│   │   ├── movie_poster.dart                # Network poster with gradient fallback
│   │   └── primary_button.dart              # Shared crimson CTA button
│   ├── firebase_options.dart                # Platform Firebase options (Android & Web)
│   └── main.dart                            # App entry point, Firebase init, optional emulator hook
├── migration/
│   └── movies.json                          # Catalog seed manifest (13 movies)
├── test/
│   ├── migration_manifest_test.dart         # Verifies movies.json matches app movie definitions
│   └── widget_test.dart                     # UI, serialization, nested-array, and error-mapping tests
├── tool/
│   ├── booking_rules_extended_test.js       # Emulator rules & booking transaction tests
│   ├── migrate_crimson_cinema.js            # Dry-run-first Firestore migration/verification script
│   └── rules_booking_test.js                # Basic rules booking write test
├── firebase.json                            # Firestore rules & local emulator port config
├── firestore.rules                          # Cloud Firestore security rules
└── pubspec.yaml                             # Flutter dependencies and SDK constraints
```

---

## Firebase Setup & Configuration

1. Create or select your Firebase project in the Firebase Console and enable:
   - **Authentication:** Email/Password and Anonymous sign-in providers (plus Google if using Google Sign-In).
   - **Cloud Firestore:** Standard Firestore database with the rules from `firestore.rules`.
2. Configure FlutterFire for your platforms (currently Android and Web):
   - Place your Android `google-services.json` in `android/app/google-services.json`.
   - Ensure `lib/firebase_options.dart` matches your Firebase project (or regenerate with `flutterfire configure`).
   - Never commit private service-account JSON keys, auth tokens, or personal credentials to version control.
3. (Optional) Seed `movies` and `showtimes` in a new environment using `tool/migrate_crimson_cinema.js` (defaults to safe dry-run mode; requires a service account only when explicitly migrating).

---

## Installation & Running the App

### Prerequisites
- Flutter SDK (tested with Flutter 3.41+ / Dart 3.x)
- Android SDK / connected Android device or emulator, or Chrome for Web
- Node.js + Java (only required if running local Firebase Emulator tests)

### Install Dependencies & Run

```bash
flutter pub get
flutter devices
flutter run
```

Run on a specific target:

```bash
# Android device
flutter run -d <android-device-id>

# Web (Chrome)
flutter run -d chrome
```

### Optional: Running Against Local Firebase Emulators (Debug Only)

To test safely without writing to production Firestore:

```bash
# 1. Start local Auth & Firestore emulators
npx --prefix tool firebase emulators:start --only auth,firestore

# 2. If testing on a physical Android device over USB, forward emulator ports
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080

# 3. Launch in debug emulator mode
flutter run --dart-define=USE_FIREBASE_EMULATOR=true
```

Optional overrides: `--dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1`, `--dart-define=FIREBASE_AUTH_EMULATOR_PORT=9099`, `--dart-define=FIRESTORE_EMULATOR_PORT=8080`.

---

## Testing & Building

### Static Analysis & Unit Tests

```bash
flutter analyze
flutter test
```

### Firestore Rules & Booking Transaction Emulator Tests

```bash
npx --prefix tool firebase emulators:exec --only firestore --project demo-crimson "node tool/booking_rules_extended_test.js"
```

### Build Targets

```bash
# Android Debug APK
flutter build apk --debug

# Android Release APK
flutter build apk --release

# Web Production Bundle
flutter build web
```

---

## Limitations & Important Notes

- **Simulated Payment Only:** The payment screen collects card/wallet selection for UI demonstration only. No real payment processor is integrated.
- **Platform Support:** `lib/firebase_options.dart` is currently configured for **Android** and **Web** only. Running on iOS, macOS, Windows, or Linux requires adding those platforms via `flutterfire configure`.
- **Google Sign-In Requirements:** Google Sign-In on Android requires valid SHA-1/SHA-256 certificates registered in the Firebase Console and is not verified across non-Android/non-Web targets.
- **Internet Requirement:** Movie data, showtimes, live seat availability, bookings, and TMDB movie posters require network connectivity to Firebase and remote image hosts (posters fall back to gradients if unavailable).
- **Fixed Branch & Hall:** Firestore rules currently enforce `hall == 'Hall 2'` for booking creation, matching the Saddar Branch single-hall schedule.

---

## License

This project is intended for educational and demonstration use.
