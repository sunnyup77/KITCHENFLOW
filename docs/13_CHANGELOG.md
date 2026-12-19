# Changelog

## Express order checkout — 2026-12-19

- Added inline Table/Takeaway details, configurable account-local table shortcuts, persistent automatic takeaway references and noncontradictory preparation chips with additional instructions. Preserved item editing, images, notes, totals and exact-payload recovery.
- Verified 209 automated tests and the Android build; installed on the Motorola and checked local selection plus reference persistence through rotation/cold restart without submitting orders. Regenerated the standalone operational testing APK. Owner visual acceptance remains pending.

## Custom voice notifications — 2026-12-18

- Bundled the five supplied MP3s unchanged and replaced generated chimes with received, cancelled, ready, rejected and confirmed-placement voices. Added role-specific Profile previews and playing/stop feedback using the existing account preference.
- Preserved visual alerts and order deduplication, serialized queued event sounds with previews, and added bounded native completion/error cleanup. All 200 tests and Android build passed; Chef previews were exercised on the Motorola without live order mutations. Personal listening approval remains pending.

## Chef card space optimization — 2026-12-18

- Compacted Kitchen and item cards while retaining the approved large typography and images, adaptive layouts, accessible gallery controls and conditional preparation notes. Corrected item plurals.
- Verified 187 tests and the Android build, installed the update, checked both themes and orientations on the Motorola, and refreshed the standalone testing APK without live mutations.

## Chef kitchen display refinement — 2026-12-18

- Added Chef-only large item typography, prominent quantities and references, larger gallery thumbnails, readable status and preparation instructions, adaptive split details and multi-column Kitchen cards.
- Preserved existing actions and synchronization. Verified 183 tests, Android build and read-only Motorola portrait/landscape checks in both themes. NEW/PREPARING physical action review and final owner acceptance remain pending.

## Operational development checkpoint — 2026-12-17

- Consolidated the 19-operation integration, image upload fix, Cart and order workflows, centralized foreground notifications and synchronization, and final Chef interaction refinements into the authorized local checkpoint.
- Recorded pending physical acceptance and company publication permission. Hosted image and order operations are enabled through the existing Android debug flags for owner-operated testing.

## Chef interaction refinement

- Moved Chef swipe actions into a bottom safe area, added the ready slider, and consolidated accessible alternatives. Added rejection quick reasons and close cancellation while retaining explicit confirmation and UTF-8 byte validation.

- Added full-width swipe confirmation for Chef preparation and rejection, accessible confirmation alternatives, larger item thumbnails and quantity typography, and Kitchen status chips below search.

## Order notification and synchronization update

- Consolidated the screen polling loops into one authenticated account feed with automatic dashboard and detail updates, lifecycle cancellation, bounded reconciliation, failure backoff, and manual refresh.
- Added Chef new-order and Order Taker ready sounds, cancellation and rejection alerts, preparation feedback, actionable order notifications, and account-specific Profile sound preferences.

## Functional workflow implementation — 2026-12-16

- Added gallery retrieval, protected image downloads and revision-aware image management using the eight FoodSetu Lite image routes.
- Added New Order, secure cart drafts, exact-payload order recovery, own-order management, Chef queues and history, dashboard data, and foreground synchronization.
- Kept cross-staff access and the new hosted operation opt-ins disabled pending approval and live verification.

## Phase 03 Milestone 04 Stage D completed and owner-approved — 2026-12-16

- Recorded owner approval of the operational Menu and authorized the local checkpoint.
- Recorded receipt of the FoodSetu Laravel documentation with 38 operations, including eight image management APIs. Compatibility assessment remains pending. The original 11 Core PHP contracts govern the current application.

## Phase 03 Milestone 04 Stage D implementation — 2026-12-15

- Added Order Taker Menu with typed retrieval and editing, search, status filters, persisted grid/list preference, and integer paise input and formatting.
- Added offline hiding, mutation confirmation and recovery, and separate live read and mutation gates. Verified application states with an isolated Menu harness.
- Added the owner-authorized hosted Menu retrieval review for Android and documented the proposed single-item live mutation test. The live mutation gate remains off pending approval of the record scope and cleanup.
- Recorded read-only owner acceptance and added a separate, one-record Android acceptance target for the subsequent D44 authorization.
- Verified hosted creation, editing, deactivation, reactivation, and final inactive cleanup for the one approved item. Confirmed the baseline records were unchanged, restored the standard read-only review APK, and recorded the create-to-refresh visual issue.
- Enabled owner-authorized operational Menu mutations for verified Order Takers in the Android debug build. Added confirmation for both availability changes, save feedback, and list reconciliation that retains verified data through ordinary refreshes, resolving the false unavailable flash.
- Added read-only Item Details with the shared image placeholder and server-assigned ID. Grid and list cards have separate Edit actions, and details and list stay synchronized after a confirmed edit.

## Phase 03 Milestone 04 Stage C completed and owner-approved — 2026-12-15

- Added shared food image states, size-aware rendering, a gated public download boundary, and JPEG and PNG upload validation. The isolated harness demonstrates grid, list, and cart layouts.
- Recorded the supervisor-confirmed limits and image operations, plus the open API and thumbnail questions. Stage D retains the Menu implementation gate.
- Replaced the pending-image spinner with a theme-based shimmer and static reduced-motion skeleton.

## Phase 03 Milestone 04 Stage B completed and owner-approved — 2026-12-15

- Added read-only Order Taker Profile with verified identity, initials, masked mobile, centralized Light and Dark selection, and installed Android version metadata.
- Added Order Taker logout confirmation and retained the existing Pulse, retry, and local sign-out recovery. Profile reuses the verified session without an extra identity request.
- The owner confirmed all eight manual acceptance checks, including actual sign-out and subsequent sign-in. Independent token revocation verification remains open.

## Phase 03 Milestone 04 Stage A completed and owner-approved — 2026-12-15

- Added the branded Order Taker header, personalized Home, unavailable order dashboard, and themed navigation. Existing session verification supplies the name and role. No new endpoint was added.
- Recorded the approved image layouts and module, table or takeaway reference, completion confirmation, and permission and test-record requirements. Operational transport remains gated.
- Capitalized the greeting's first grapheme and kept the full date format. The owner approved the full New Order card as a single interactive target once order creation is operational.

## Phase 03 Milestone 03 completed and owner-approved — 2026-12-15

- Removed Explore demo, the credential-free role picker, the demo session provider, and the former demo routes. Sign-in keeps Create account as its secondary action.
- Kept shared workspace components and both themes. Staff workspaces require a verified FoodSetu session and use its assigned role. Isolated fixtures exercise both authenticated roles, logout, and navigation protection.
- The owner passed all six manual acceptance checks on the Motorola Edge 50 Fusion, including existing login, role navigation, registration screen access, and unchanged startup. Authenticated workspace placeholders remain in place for later workflow milestones.

## Phase 03 Milestones 01 and 02 completed — 2026-12-14

- The owner personally verified KitchenFlow on the Motorola Edge 50 Fusion and approved both milestones and the local checkpoint. Manual live registration and login passed. A signed-in cold launch verified the stored session through `GET /me` and opened the assigned workspace.
- Approved the 2,250 ms Android startup target and the 750 ms static reduced-motion welcome. Physical checks covered light and dark mode, signed-in and signed-out cold launches, and background resume.
- Passed final Dart formatting, Flutter analysis, 78 automated tests, Android debug and profile builds, and Git whitespace checks. Hosted authentication remains limited to the authorized Android debug review. Production authentication acceptance remains Phase 04 work.

## Milestone 02 Android startup timing — 2026-12-14

- Timed the logo handoff, welcome entrance, and readable hold from Flutter's first frame. Exit takes 250 ms after the 2,000 ms presentation and session readiness. Reduced motion uses a shorter static welcome and a direct handoff.
- Added timing coverage for immediate and delayed results, recoverable verification failures, and foreground resume.

## Milestone 02 Android startup handoff — 2026-12-14

- Matched the centered native and Flutter marks in both themes. Began the welcome animation after the first rasterized frame and applied themed loading text. Session readiness continues to determine the destination and when Pulse appears.
- Verified cold launches on the Motorola in debug and profile. After the owner signed in, a cold debug launch verified the stored session through `GET /me` and opened the assigned workspace.

## Milestone 02 hosted Android registration — 2026-12-14

- Enabled owner-approved registration in the opt-in Android authentication review build. A valid form submits through the existing API client, displays KitchenFlow Pulse while pending, and returns to sign-in after the server confirms account creation.

## Milestone 02 hosted authentication review — 2026-12-14

- Added an opt-in Android debug transport for the authorized hosted login, identity verification, and logout operations. Registration awaited the later approval recorded above. Web, menu, and order requests remain disabled.
- Added sanitized hosted authentication diagnostics and opt-in cold-start timing for offline debug and profile comparisons.

## Phase 03 Milestone 02 — 2026-12-14

- Added “WELCOME TO”, a two-tone KitchenFlow wordmark, and the reduced-motion startup handoff. Added five-bar KitchenFlow Pulse for verification and foreground authentication progress.
- Added contract-backed registration, login, restored-session verification, and logout through the existing API client. Secure Android storage and route guards use the server role. Credential-free demos retain separate state.
- The initial integration used isolated adapters pending hosted review. Authenticated Web access remains open.

## Phase 03 Milestone 01 — 2026-12-14

- Recorded the premium minimalist, professional utility, and selected modern Bento design direction.
- Added automatic branded startup to sign-in on Android and Web, with light, dark, and reduced-motion behavior.
- Updated development registration with interaction-based field errors, FoodSetu byte and format checks, explicit role selection, and a guarded local submission.
- Passed Dart formatting, Flutter analysis, 53 tests, the Android debug and Web builds, and Chrome runtime verification. Physical Android verification followed during Milestone 02.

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
