# Changelog

## Phase 02 completed — 2026-12-14

- Completed Stages B1–B6. The owner confirmed all 21 manual Android checks and approved closure and the final local checkpoint. Final formatting, analysis, and all 45 tests passed.
- Recorded the B6 debug skipped-frame, Android Back dispatcher, and launch-intent warnings. Live FoodSetu transport remains disabled. Open production dependencies carry forward, and Phase 03 awaits separate authorization.

## Phase 02 Stage B6 Android verification — 2026-12-14

- Installed the existing Phase 02 APK in place on the Motorola over wireless ADB. Verified the native debug session, demo flows, system Back, resume, hot reload, and hot restart. Formatting, analysis, and 45 tests passed again.
- The owner confirmed the native splash, welcome and forms, both preview roles, logout and Android Back, Home and resume, keyboard behavior, and scrolling.

## Phase 02 Stages B1–B5 — 2026-12-14

- Verified and locked Flutter Riverpod 3.5.0, Dio 5.11.1, and GoRouter 18.2.0. Moved theme and demo state to separate providers and preserved the responsive preview with centralized routes.
- Added a contract-tested FoodSetu client, typed failures, sanitized diagnostics, session generation and cancellation, and an injectable storage interface. Live transport is disabled and test doubles stay in isolated tests.
- Passed Dart formatting, Flutter analysis, 45 tests, both platform builds, and Chrome smoke testing. Physical Android runtime verification and Phase 02 closure await separate approval. Production authentication and native encrypted storage remain open for Phase 04.

## Phase 01 completed — 2026-12-11

- Added native Android support with Kotlin, the temporary application ID `com.example.kitchenflow`, minimum API 24, and compile and target API 36. Added a branded launcher icon and splash.
- Passed Dart formatting, Flutter analysis, six widget tests, the web build, and the ARM64 Android debug build. Verified install, launch, welcome rendering, and hot reload on the Motorola Edge 50 Fusion over wireless ADB.
- The owner manually verified the native app and approved Phase 01 closure and a local Git checkpoint. The approved web prototype and its mock behavior remain intact. Open production dependencies carry forward, and Phase 02 awaits separate authorization.

## Web prototype milestone 02 — 2026-12-11

- Added reusable light and dark styling while preserving the approved welcome layout, branding, and tagline.
- Added simulated sign-in and registration, credential-free role selection, role-specific placeholder destinations, and logout.
- Passed formatting, analysis, five widget tests, the web build, and Chrome checks across three viewport sizes. The next milestone awaits owner feedback.

## Phase 01 web prototype initialization — 2026-12-11

- Initialized KitchenFlow `0.1.0+1` as a Flutter Web prototype and added a responsive welcome screen using the approved artwork and a temporary Material 3 light theme.
- Verified formatting, analysis, the welcome-screen smoke test, the web build, and Chrome rendering at desktop and phone widths.
- Paused native Android setup and kept the 16-phase production roadmap in effect. The next prototype milestone awaits owner feedback.

## Phase 00 completed — 2026-12-11

- The owner accepted the consolidated development baseline and explicitly approved Phase 00 closure and a local documentation checkpoint.
- Open requirements, risks, and phase gates carry forward in the [known issues register](12_KNOWN_ISSUES.md). Phase 01 — Project Initialization is next and awaits separate authorization.

## Phase 00 documentation consolidation — 2026-12-11

- Recorded the owner’s acceptance of the initial assessment and approval of the Android-first product, stack, Master Prompt, and 16-phase roadmap.
- Aligned online-only access, connectivity recovery, failed logout, secure draft and submission recovery, visual alerts, and authorized staging requirements across specs.
- Documented intended restaurant-wide staff order access with backend authorization gates, basic table identification in overall notes, and separate handling of technical duplication and human mistakes.
- Added acceptance scenarios for cross-staff visibility and actions, notes byte validation, table display and legacy fallback, same-account replay, and simultaneous legitimate orders. Recorded open decisions and affected phase gates.

## Starter pack 1.0

- Added repository instructions, master contract reconstruction, product/functional/screen/design/architecture specifications, roadmap, testing/security and persistent records.
- Included supplied API originals, sanitized Postman environment template and approved logo reference.
- Documentation only at this checkpoint.
