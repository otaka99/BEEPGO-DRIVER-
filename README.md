# BeepGo Driver

Flutter driver application for **BeepGo**.

> **Note:** The internal Dart/Flutter package name in `pubspec.yaml` is still `ezbusdriver`. Do **not** rename it, as all `package:ezbusdriver/...` imports depend on it.

---

## Toolchain Setup

This project uses **Flutter `3.41.9`** pinned via [FVM](https://fvm.app/) (`.fvmrc`).

> **Note:** `.metadata` still lists `3.35.3` (stale). Always use **`3.41.9`** via FVM.

```bash
dart pub global activate fvm
fvm install
fvm flutter pub get
```

---

## Firebase & Signing Configuration

### Firebase (required to build)
- Android: `android/app/google-services.json` is committed in the repo.
- iOS: `ios/Runner/GoogleService-Info.plist` is **not** in the repo — download it from the Firebase console (project owner) and place it locally before building iOS. Do **not** commit it.

**Never commit new secrets or credentials.**

### Android Release Signing
Release builds require `android/key.properties` and the upload `.jks` keystore (both are gitignored):

```properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=../path/to/upload-keystore.jks
```

- **Debug builds** work without `android/key.properties`.
- **Release builds** fail immediately with a clear error (`Missing android/key.properties — release build requires the upload keystore.`) if `android/key.properties` is absent.

---

## Common Commands

```bash
# Static analysis (expect 0 errors)
fvm flutter analyze

# Run tests (2 known failing tests in test/fp1_alarm_service_test.dart)
fvm flutter test

# Build Android APKs
fvm flutter build apk --debug
fvm flutter build apk --release

# Build iOS (macOS)
cd ios && pod install --repo-update && cd .. && fvm flutter build ios --no-codesign
```

---

## Project Structure

- `lib/connection/` — HTTP/API client (`all_apis.dart`, `utils.dart`) and response DTOs
- `lib/view_models/` — `ThisApplicationViewModel` state management & business logic
- `lib/gui/screens/` — Application screens
- `lib/gui/widgets/` — Reusable feature, auth, and trip widgets
- `lib/gui/design/` — Design system tokens & shared UI components (`bg_design.dart`)
- `lib/gui/languages/l10n/` — Localization `.arb` sources and generated `app_localizations*.dart`
  - **Rule:** Edit `.arb` files only, then run `fvm flutter gen-l10n` (never hand-edit generated `.dart` files).

---

## UI Rules for New Screens

1. Use shared components from `package:ezbusdriver/gui/design/bg_design.dart`:
   - `BgAppBar`, `BgBackButton`, `BgListChevron`
   - `BgPrimaryButton`, `BgSecondaryButton`, `BgAccentButton`
   - `BgCard`, `BgInfoBanner`, `BgAvatar`
2. Use `BgColors` and `BgText` tokens — **no hardcoded hex colors**.
3. Follow RTL navigation direction:
   - Back arrow on the **right** pointing **right** (`BgBackButton`).
   - List chevrons pointing **left** (`BgListChevron`).
4. See [docs/ui-proposal.html](docs/ui-proposal.html) for the visual design spec.
