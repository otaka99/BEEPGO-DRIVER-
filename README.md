# BeepGo Driver

Flutter app (Android / iOS, Arabic RTL) for BeepGo bus drivers: trips, stations, passengers, live location, wallet, documents and support.

> Internal package name is still **`ezbusdriver`** (legacy template). Don't rename it: every `package:ezbusdriver/...` import depends on it.

---

## Quick start

```bash
dart pub global activate fvm
fvm install            # Flutter 3.41.9 (pinned in .fvmrc)
fvm flutter pub get
fvm flutter run
```

Always use `fvm flutter ...`. `.metadata` says 3.35.3 but is stale.

---

## Configuration

| What | Where | Notes |
|---|---|---|
| Backend URL | `lib/utils/config.dart` → `webUrl` / `serverUrl` | Currently `https://beepgo.net/backend` |
| Firebase (Android) | `android/app/google-services.json` | Committed |
| Firebase (iOS) | `ios/Runner/GoogleService-Info.plist` | **Not committed.** Get it from the Firebase console |
| Google Maps key (Android) | `android/app/src/main/AndroidManifest.xml` | `com.google.android.geo.API_KEY` |
| Google Maps key (iOS) | `ios/Runner/AppDelegate.swift` | ⚠️ Still `"YOUR-API-KEY"`, so maps won't work on iOS until it's set |
| Release signing | `android/key.properties` + `.jks` | Gitignored. Debug builds work without them; release fails with a clear message |

```properties
# android/key.properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=../path/to/upload-keystore.jks
```

Never commit secrets (keystore, plist, new keys).

---

## How the app works

```
Screen / Widget  ──►  ThisApplicationViewModel (Provider)  ──►  AllApis (all_apis.dart)  ──►  Backend
      ▲                         │
      └──── notifyListeners ────┘
```

- **One ViewModel** (`lib/view_models/this_application_view_model.dart`) holds app state and calls the API. Screens read it with `Consumer<ThisApplicationViewModel>` and call its methods.
- **Every request** goes through `callEndpoint(...)` with a `LoadingState` (`inLoading()`, `loadError`, `error`) that the UI watches.
- **Services** (and `AllApis`) are registered in `lib/services/service_locator.dart` (get_it).

### Main flows

| Flow | Entry point | Key code |
|---|---|---|
| Login | `sign_in_screen.dart` | `vm.signIn` → Firebase Auth (`utils/auth.dart`) → `authWithOurServer` → backend token |
| Onboarding / documents | `driver_information_entry_screen.dart`, `my_data_screen.dart` | Driver under review: `driver_under_review_screen.dart` |
| Today / schedule | `home_screen.dart`, `weekly_schedule_screen.dart` | `vm.getDriverTripsEndpoint` |
| Run a trip | `current_trip_screen.dart`, `trip_route_map_screen.dart` | `startTripRedesign` / `endTripRedesign`, station flow in `utils/dp1_station_flow_coordinator.dart` + `station_workflow_helper.dart` |
| Live location | Background location | `vm.updateBusLocationEndpoint`, `services/service_location_manager.dart` |
| In-app navigation | `widgets/beepgo_internal_navigation_widget.dart` | `google_navigation_flutter`, helpers `utils/navigation_*` |
| Push notifications | `main.dart` (FCM handlers) | Trip changes: `utils/dp2_trip_change_coordinator.dart`. Inbox: `notifications_screen.dart` |
| Pre-trip alarms | `services/trip_readiness_alarm_service.dart` | Local alarms at T-60 / T-15. Work offline |
| Support / complaints | `help_support_screen.dart`, `complaints_and_reports_screen.dart` | |

> Trip, station and navigation code is the most sensitive part of the app. Change it only with tests (see `test/`) and a real trip run on a device.

---

## Folder map

```
lib/
├─ main.dart                 App entry, bottom navigation, FCM setup, app lifecycle
├─ connection/
│  ├─ all_apis.dart          All HTTP calls (AllApis) + ApiErrorMapper
│  └─ response/              Response DTOs
├─ model/                    Data models (Trip, User, MyNotification, ...)
├─ view_models/              ThisApplicationViewModel (state + business logic)
├─ services/                 Location manager, alarms, service locator
├─ utils/                    Config, auth, trip/station/navigation helpers, formatters
└─ gui/
   ├─ design/                Design system: tokens + shared widgets (bg_design.dart)
   ├─ screens/               One file per screen
   ├─ widgets/               Reusable widgets (trip cards, header, auth forms, ...)
   └─ languages/l10n/        .arb translations + generated app_localizations*.dart
test/                        Unit/widget tests for trip, station, alarm and navigation logic
docs/                        UI spec (ui-proposal.html)
```

---

## Conventions

**UI:** build new screens with `package:ezbusdriver/gui/design/bg_design.dart`:
- Layout: `BgAppBar`, `BgBackButton`, `BgCard`, `BgInfoBanner`, `BgAvatar`, `BgStatusIndicator`, `BgIconButton`
- Buttons: `BgPrimaryButton`, `BgSecondaryButton`, `BgAccentButton`
- Colors and text: `BgColors`, `BgText`. No hex colors in screens
- RTL arrows: back button on the right pointing right. List chevrons (`BgListChevron`) point left
- Visual reference: [`docs/ui-proposal.html`](docs/ui-proposal.html)

**Text:** edit only the `.arb` files in `lib/gui/languages/l10n/`, then run `fvm flutter gen-l10n`. Generated `.dart` files are committed but must not be hand-edited.

**Errors:** show user-facing errors through `authErrorToArabic(...)` (auth) or `ApiErrorMapper.toFriendlyMessage(...)` (API). Never show raw exceptions.

---

## Commands

```bash
fvm flutter analyze                    # expect 0 errors
fvm flutter test                       # expect all pass except 2 known (below)
fvm flutter gen-l10n                   # after editing .arb files
fvm flutter build apk --debug
fvm flutter build apk --release        # needs android/key.properties
cd ios && pod install --repo-update && cd .. && fvm flutter build ios --no-codesign   # macOS
```

---

## Known issues

- `test/fp1_alarm_service_test.dart`: 2 tests fail (`handleTripPushEvent ...` and `syncAlarmsForTrips ...`, a `flutter_local_notifications` init issue in tests). This predates the cleanup.
- `font_awesome_flutter 9.x` doesn't compile on newer Dart (3.14+). Upgrade it before moving past Flutter 3.41.
- iOS Google Maps key is a placeholder (see Configuration).
- `main.dart` force-unwraps the FCM token (`token!`). It can crash on startup if the token is null.
- Implemented but not wired to any screen yet: delete account, late-start request status, skip requests list, resubmit documents.

History of changes: [`CHANGELOG.md`](CHANGELOG.md).
