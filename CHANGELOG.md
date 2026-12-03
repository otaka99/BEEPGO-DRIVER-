# Changelog

## `ui-polish`
- **Design System (`lib/gui/design/`):** Added unified design tokens (`BgColors`, `BgSpacing`, `BgRadius`, `BgHeights`, `BgText`) and shared components (`BgAppBar`, `BgBackButton`, `BgListChevron`, `BgPrimaryButton`, `BgSecondaryButton`, `BgAccentButton`, `BgCard`, `BgInfoBanner`, `BgAvatar`), plus [docs/ui-proposal.html](docs/ui-proposal.html).
- **Navigation & Headers:** Unified `BgAppBar`, `BgBackButton`, and `BgListChevron` across in-scope screens; updated `BeepgoHeader` (`BgAvatar`, time greeting, always-reachable rating pill showing `"تقييمي"` when unrated); updated bottom navigation bar to white surface with `BgColors.border` top divider and orange/navy active state.
- **New Screen & Auth UX:** Added `ChangePasswordScreen` (`lib/gui/screens/change_password_screen.dart`) with pre-filled read-only email and `authErrorToArabic` error handling (`lib/utils/auth_error_messages.dart`); applied Arabic auth error mapping to sign-in, sign-up, and forgot-password flows.
- **Profile Consolidation & Polish:** Removed `"تعديل البيانات"` (`my_profile_screen.dart`) and routed all profile entry points to `MyDataScreen` (`"بياناتي"` with support info banner & button); fixed overflow issues on complaints/reports forms and onboarding document buttons; fixed `"معلومات أساسية"` typo in `app_ar.arb` and regenerated `app_localizations_ar.dart`; swept in-scope hardcoded legacy primary/accent colors to `BgColors`.

## `Clean-Time`
- **Dead Code & Template Removal:** Deleted unreachable EzBus-template screens, widgets, models, and utilities (`d744d1e`); removed dead ViewModel methods and unused state fields (`9f7eada`, `fb6468f`).
- **Social Login Removal:** Removed unused Google, Apple, Twitter, and Facebook sign-in flows (`8c8a638`).
- **Legacy EzBus API Removal (`c601a09`):** Removed dead API methods from `lib/connection/all_apis.dart` (`getAllDevices`, `deleteDevices`, `updatePreferredPaymentMethod`, `getPreferredPaymentMethod`, `updateProfile`, `getRouteDetails`, `pickupPassenger`, `dropOffPassengers`, `getSettings`) along with orphaned model/response files (`device.dart`, `route_details.dart`, `route_direction.dart`, `devices_response.dart`, `settings_response.dart`, `update_bus_location_response.dart`).
- **Packages & Assets Cleanup:** Removed 25 unused packages, moved `flutter_native_splash` to `dev_dependencies`, dropped `icomoon` font (`22dee5b`), removed unused assets/audio (`b4b38bd`), and removed unused `NSMicrophoneUsageDescription` from `ios/Runner/Info.plist` (`fb6468f`).
- **Toolchain & Build Hygiene:** Pinned Flutter `3.41.9` via FVM (`4ce7d0c`), regenerated `pubspec.lock` (`38f9e3d`), removed default `test/widget_test.dart` (`164154f`), and made Android release signing optional for non-release builds (`fa93185`).
