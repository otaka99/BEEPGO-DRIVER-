# BeepGo Driver

Android Flutter application (Arabic RTL) for BeepGo bus drivers: trips, stations, passengers, live location, wallet, documents, and support.

---

## Quick Start

```bash
dart pub global activate fvm
fvm install            # Flutter 3.41.9 (pinned in .fvmrc)
fvm flutter pub get
fvm flutter run
```

Use `fvm flutter ...` to run with the pinned Flutter SDK (`3.41.9`).

---

## Configuration

| What | Where | Notes |
|---|---|---|
| Backend URL | `lib/utils/config.dart` → `webUrl` / `serverUrl` | `https://beepgo.net/backend` |
| Firebase (Android) | `android/app/google-services.json` | Committed |
| Google Maps key (Android) | `android/app/src/main/AndroidManifest.xml` | `com.google.android.geo.API_KEY` |
| Release signing | `android/key.properties` + `.jks` | Gitignored; required for release builds |

```properties
# android/key.properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=../path/to/upload-keystore.jks
```

Never commit secrets (keystores or private keys).

---

## Architecture

```
Screen / Widget  ──►  ThisApplicationViewModel (Provider)  ──►  AllApis (all_apis.dart)  ──►  Backend
      ▲                         │
      └──── notifyListeners ────┘
```

- **State & Business Logic:** `ThisApplicationViewModel` (`lib/view_models/this_application_view_model.dart`) manages application state and API calls. Screens consume it via `Consumer<ThisApplicationViewModel>`.
- **Networking:** Requests run through `callEndpoint(...)` backed by `LoadingState` (`inLoading()`, `loadError`, `error`).
- **Dependency Injection:** Services and `AllApis` are registered in `lib/services/service_locator.dart` (`get_it`).

### Core Flows

| Flow | Entry point | Key code |
|---|---|---|
| Login | `sign_in_screen.dart` | `vm.signIn` → Firebase Auth (`utils/auth.dart`) → `authWithOurServer` → backend token |
| Onboarding / documents | `driver_information_entry_screen.dart`, `my_data_screen.dart` | Driver under review: `driver_under_review_screen.dart` |
| Today / schedule | `home_screen.dart`, `weekly_schedule_screen.dart` | `vm.getDriverTripsEndpoint` |
| Run a trip | `current_trip_screen.dart`, `trip_route_map_screen.dart` | `startTripRedesign` / `endTripRedesign`, station flow in `utils/dp1_station_flow_coordinator.dart` + `station_workflow_helper.dart` |
| Live location | Background location | `vm.updateBusLocationEndpoint`, `services/service_location_manager.dart` |
| In-app navigation | `widgets/beepgo_internal_navigation_widget.dart` | `google_navigation_flutter`, helpers `utils/navigation_*` |
| Push notifications | `main.dart` (FCM handlers) | Trip changes: `utils/dp2_trip_change_coordinator.dart`. Inbox: `notifications_screen.dart` |
| Pre-trip alarms | `services/trip_readiness_alarm_service.dart` | Local alarms at T-60 / T-15 (works offline) |
| Support / complaints | `help_support_screen.dart`, `complaints_and_reports_screen.dart` | Support tickets and driver reports |

---

## Project Structure

```
lib/
├─ main.dart                 App entry, bottom navigation, FCM setup, app lifecycle
├─ connection/
│  ├─ all_apis.dart          HTTP client (AllApis) + ApiErrorMapper
│  └─ response/              Response DTOs
├─ model/                    Data models (Trip, User, MyNotification, ...)
├─ view_models/              ThisApplicationViewModel (state + business logic)
├─ services/                 Location manager, alarms, service locator
├─ utils/                    Config, auth, trip/station/navigation helpers, formatters
└─ gui/
   ├─ design/                Design system: tokens + shared widgets (bg_design.dart)
   ├─ screens/               Application screens
   ├─ widgets/               Reusable UI components
   └─ languages/l10n/        .arb translations + generated app_localizations*.dart
test/                        Unit and widget tests
```

---

## Conventions

- **UI:** Build screens with `package:beepgo_driver/gui/design/bg_design.dart`:
  - Layout: `BgAppBar`, `BgBackButton`, `BgCard`, `BgInfoBanner`, `BgAvatar`, `BgStatusIndicator`, `BgIconButton`
  - Buttons: `BgPrimaryButton`, `BgSecondaryButton`, `BgAccentButton`
  - Tokens: `BgColors`, `BgText` (avoid hardcoded hex colors in screens)
  - RTL navigation: back button on the right pointing right; list chevrons (`BgListChevron`) pointing left
- **Localization:** Edit `.arb` files in `lib/gui/languages/l10n/`, then run `fvm flutter gen-l10n`. Do not hand-edit generated localization files.
- **Error Handling:** Map user-facing errors through `authErrorToArabic(...)` (authentication) or `ApiErrorMapper.toFriendlyMessage(...)` (API). Never display raw exceptions.

---

## Commands

```bash
fvm flutter analyze                    # static analysis
fvm flutter test                       # unit & widget tests
fvm flutter gen-l10n                   # regenerate localizations
fvm flutter build apk --debug
fvm flutter build apk --release        # requires android/key.properties
```
