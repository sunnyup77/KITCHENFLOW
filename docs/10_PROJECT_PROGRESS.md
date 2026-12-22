# Project progress

**Latest completed phase** — Phase 02, Core Application Foundation.

**Current phase** — Phase 03, Design System. Milestones 01 through 03 and Milestone 04 Stages A through D are complete and owner-approved. The owner separately authorized the remaining functional implementation. Production acceptance gates remain open.

## 2026-12-22 Private distribution preparation

- Confirmed a clean local checkpoint with three source commits ahead of the public origin. The owner requested a push and Android phone download instructions, then confirmed that company materials must remain private. No source push or APK release upload is authorized to the current public destination.
- Prepared README download/install instructions for an authorized private release and excluded APKs from Git. The existing standalone testing APK is 201,239,599 bytes, with SHA-256 `706eb638a549552dc9f72fb202960f64ae96d6fd6f36c3116b8acc538fb4b58a`. No application code or binary was changed. The owner chose to keep everything local for now. Documentation/configuration edits remain uncommitted; no repository visibility change, push or APK upload occurred.

## 2026-12-19 Express order checkout

- Replaced the service dialog/dropdown with inline Table/Takeaway selection, numbered shortcuts and Other, optional preparation chips and additional instructions. Conflicting spice chips exclude each other. The fixed submission summary adapts to short/keyboard-constrained viewports, and local save failures prevent submission until resolved.
- Added an account-local Table Selection setting (default 10, range 1–100). Takeaway references are generated once, saved with the existing encrypted draft, editable and restorable. They are convenience identifiers without a server uniqueness guarantee. Neither feature introduces backend table management or new wire fields.
- Formatting, analysis, all 209 tests and the universal Android build passed. Coverage includes legacy drafts, queued edits, account preferences, 500-byte UTF-8 limits, item notes, orientation/keyboard layouts, write failure recovery and immutable submission retry payloads. Installed in place on the Motorola; table selection did not open the keyboard, and the generated reference survived rotation and a cold restart. No live order was submitted or modified. Restored the draft's original visible service/instruction values after local checks; final visual approval remains pending.

## 2026-12-18 Custom voice notifications

- Replaced the generated chimes with the owner's five supplied MP3s, retaining their descriptive filenames and bytes. Chef uses received/cancelled voices; Order Taker uses ready/rejected/confirmed-placement voices. Playback is local, role-bound, serialized and bounded, with the existing account sound preference and visual alerts preserved. No new API calls or dependencies were added.
- Both profiles now offer Notification Sounds with enable/disable, labelled role-specific previews, stop controls and playing feedback. Automatic events queue behind previews without overlapping. Historical order/revision deduplication and foreground synchronization remain intact; confirmed submission/recovery sounds once, with no sound on an unconfirmed failure.
- Formatting, analysis, all 200 automated tests, Android build and whitespace checks passed. Verified all five source hashes against the uncompressed APK assets. Installed in place, checked Chef preview playing/reset UI without visible errors, and regenerated the checksum-verified standalone APK. The owner signed in directly for review; no credentials were handled in tooling and no live order records were modified. Personal listening approval for all five voices and real event acceptance remain pending.

## 2026-12-18 Chef card space optimization

- Compacted Kitchen cards with order/status across the top, wrapping service reference, shared count/time footer, navigation chevron and correct item plurals. Item cards retain 28 sp names, 40 sp quantities and 88–104 dp images, with a right-aligned quantity/gallery column and an accessible narrow/large-text fallback. Notes occupy a separate section only when present.
- Formatting, analysis, all 187 automated tests, universal Android build and whitespace checks passed. Added checks for content-sized cards, quantity alignment, wrapping, plurals, gallery taps and enlarged-text scrolling without network requests.
- Installed in place and checked both themes and orientations on the Motorola, including an existing NEW order with preparation/rejection sliders and multiple item rows. No action was submitted and no live records were modified. Refreshed the checksum-verified standalone APK. Final visual approval and live action acceptance remain pending.

## 2026-12-18 Chef kitchen display refinement

- Retained the existing implementation and added Chef-only display components: 28 sp dish names, independent 40 sp quantities, 88–104 dp images, prominent service references and status, and emphasized wrapping instructions. Recognized table/takeaway prefixes display once without altering the stored notes. Order Taker presentation remains unchanged.
- Wide landscape details use separate summary/actions and scrolling item panels. Kitchen cards adapt to multiple columns. Existing swipe controls, rejection dialog, gallery, account state, filters, revisions, notifications and foreground polling are preserved.
- Formatting, analysis, all 183 automated tests, universal Android build and Git whitespace checks passed. Coverage includes both themes, enlarged text, long names, multiple items, quantity 99, image dimensions, notes preservation, scroll continuity, and rotation without duplicate requests or actions.
- Installed in place on the Motorola and verified Chef session restoration, portrait and landscape details, both themes, multi-column Kitchen and read-only gallery navigation. Inspected logs showed successful reads and no unhandled or rendering error markers. No NEW or PREPARING orders were available for physical slider review; those states remain covered by isolated automated tests and await owner device acceptance. No live records were modified. Regenerated the checksum-verified standalone testing APK; final visual approval remains pending.

## 2026-12-18 Order Taker quantity refinement

- Added compact ADD/quantity controls in both New Order layouts and a fixed safe-area cart summary using the existing account-bound draft. Quantity changes retain item notes and limits and issue no API calls. Order Taker Orders now reuse the existing horizontal status chips while preserving History navigation.
- Formatting, Flutter analysis, all 177 automated tests, and Git whitespace checks passed. Tests cover both layouts and themes, reduced motion, the quantity limit, returning to ADD at zero, notes, and the last item scrolling above the cart bar.
- Installed the operational universal APK in place on the Motorola. Checked list/grid controls, the live-updating cart bar, and hiding the bar at zero using a local draft only. Restored the verification quantity to zero and regenerated the checksum-verified standalone testing APK.

## 2026-12-17 Development checkpoint

- The local checkpoint covers all 19 Lite API integrations, operational image management and the preview/upload recovery fix, New Order and secure Cart, own-order and Chef workflows, one foreground synchronizer, sounds and preferences, status chips, bottom swipe actions including ready, and editable quick rejection reasons.
- The owner authorized the full hosted operation set for manual Android testing. Source defaults retain opt-in Android debug access, verified bearer sessions, role restrictions, own-order checks, revisions, and duplicate-submission protection. This authorization does not establish completion of live mutation acceptance.
- Physical checks established session restoration, successful Menu/order/gallery/detail/image reads, navigation, and polling pause/resume. The latest installed build had a READY order and no NEW order for final bottom-slider inspection. Owner listening acceptance for real notification events, the final swipe/rejection experience on NEW and PREPARING orders, interrupted upload reconciliation, order replay, and cross-account draft checks remain pending.
- Cross-staff permissions, deployed limits and replay edge cases, API 24 device coverage, production identity/signing, release performance, and permission to publish company materials remain unresolved. No production phase is closed by this checkpoint.
- Final checkpoint verification passed formatting, Flutter analysis, all 172 automated tests, and Git whitespace checks. The proposed changes contain source, isolated tests, project status records, and two notification tone assets. APKs, build outputs, local settings, and the private Lite reference are excluded. The configured origin/main reference was verified before committing; publication remains withheld pending company permission.

## 2026-12-17 Physical Android read review

- Further refined Chef order details with a safe-area bottom action panel, independently scrolling order content, larger swipe handles, and a shared accessible confirmation menu. PREPARING orders now offer Swipe to mark ready. Rejection includes editable quick reasons and an X close action. All 172 tests, formatting, analysis, universal Android build, and Git whitespace checks passed.
- Installed the refinement build in place and verified the existing READY order and Kitchen navigation without unhandled errors. No NEW order was available for physical slider review. New and preparing states, quick reasons, cancellation paths, and light/dark enlarged-text safe-area layouts were verified with isolated tests. Updated the standalone universal APK.

- Refined Chef Kitchen with horizontally scrolling status chips below search and enlarged Chef detail thumbnails and item typography. NEW order preparation and rejection now use deliberate swipe controls with separate accessible confirmation. Rejection retains mandatory reason validation. The controls lock during requests and use server-confirmed status and revision reconciliation.
- Chef refinement checks passed formatting, analysis, all 170 automated tests, the universal Android build and Git whitespace verification. Installed in place on the Motorola and visually checked Kitchen chips and both swipe controls on an existing NEW order. Read requests succeeded without unhandled errors. Live action submission remains for owner review. Updated the verified standalone testing APK.

- Added one account-scoped foreground order synchronizer across operational screens, serializing list, history, and detail reads. It reconciles missing active orders, backs off on failures, and clears protected views when offline.
- Added actionable visual order alerts and short distinct Chef new-order and Order Taker ready tones. Preparation, cancellation, and rejection alerts remain visual. Rejection messages include the server reason. Profile sound preferences persist per account and role, defaulting to enabled. Native playback respects notification volume, silent mode and Do Not Disturb, stops on backgrounding, and prevents overlapping sounds.
- Notification, preference, synchronization, and existing regression tests passed, for 164 automated tests in total. Physical event sounds require owner-generated order transitions for final listening acceptance.
- Installed the universal debug APK in place on the Motorola. Verified session restoration, the Chef Profile sound preference, ongoing order reads on Profile, zero Menu/image requests during that check, background polling pause and foreground recovery. No unhandled errors were observed. Verified APK signing and replaced the standalone testing APK outside the repository.

- Verified wireless ADB and Flutter discovery on the Motorola Edge 50 Fusion and installed the debug review APK in place. The owner signed in directly on the device. After a process restart, `GET /me` returned HTTP 200 and restored Order Taker Home.
- `GET /menu` and `GET /orders` returned HTTP 200. Checked Home, Orders, History, Menu, and New Order. The account had no menu items or visible orders, so live image retrieval and individual order details still need existing records. Image and order write flags stayed disabled.
- Startup diagnostics reported 110 and 113 skipped frames across the two debug launches. No crash or unhandled-error markers appeared in the application logs checked.
- Reproduced an image upload preview that left a dim overlay because its dialog attempted an unsupported image layout before dispatch. Fixed the preview, added bounded picker and network waits, made upload and server-processing status visible, and required a successful gallery read before resubmitting after an uncertain write. All 160 tests passed. Live upload remains for owner verification.

## 2026-12-16 Functional development

- The private 19-operation FoodSetu Lite specification supersedes the Laravel assessment. The original 11 operation definitions and their referenced schemas match the Lite specification. The eight image operations reuse the existing staff bearer and integer menu IDs. The private specification stays outside Git.
- Added authenticated thumbnails and gallery management, a menu picker and secure account-specific cart, exact-payload order recovery, Order Taker own-order workflows, and Chef queue and history. The dashboard uses server data and foreground synchronization. Local limits bound image decoding and memory use.
- Order Taker records must match the verified staff ID in `created_by`. Cross-staff reads and actions remain blocked pending backend confirmation. Chef views use the documented kitchen transitions and exclude financial and creator data.
- New hosted image and order transports remain behind separate read and write opt-ins. Production acceptance still requires authorized device, server, replay, permissions, and mutation-scope checks.
- Dart formatting, Flutter analysis, all 155 automated tests, Android debug and Web builds, and Git whitespace checks passed. The automated tests used isolated fixtures for new image and order traffic. ADB reported no connected device for installation or manual acceptance.

### Physical acceptance pending

1. Reconnect the Motorola and install the Android debug review build. Confirm sign-in restores the assigned workspace and the existing Menu, Item Details, Edit, and theme behavior still works.
2. As an Order Taker, open New Order, switch layouts, choose active dishes, and enter table or takeaway and dish notes. Reopen the app and verify the same account restores the draft while another account opens only its own draft.
3. After hosted reads are authorized, check a gallery thumbnail and its full image under both roles and check that the Order Taker sees only their own order IDs. Background and resume each operational workspace and confirm the offline recovery behavior.
4. After write scope is approved, use designated test records to verify the Chef transitions, Order Taker cancellation and completion, stale revisions, and replay of an interrupted submission. Exercise gallery upload, reorder, alt text, cover, replacement, and deletion only on the approved test item.

## 2026-12-16 Phase 03 Milestone 04 Stage D closure

- The owner approved Stage D and authorized the local operational Menu checkpoint. The approved Menu includes the grid and list, separate Edit actions, read-only Item Details, creation, editing, availability management, and reconciliation after confirmed saves. The Android review uses verified Order Taker sessions.
- Closure verification passed Dart formatting, Flutter analysis, all 145 automated tests, the operational ARM64 Android debug build, the standard Web build, and Git whitespace checks. The checkpoint review excluded credentials, bearer tokens, invitation codes, personal information, and generated build artifacts.
- The owner reported receipt of new FoodSetu Laravel API documentation covering 38 operations, including eight image management APIs. Compatibility between the original Core PHP backend and the Laravel image APIs remains to be assessed. The approved scope, original 11 API contracts, and architecture govern the current application. Backend migration and image integration require separate approval.

## 2026-12-15 Phase 03 Milestone 04 Stage D

- Started from clean Stage C checkpoint `e76d7a1`. Added the Order Taker Menu with a grid and list, returned-menu counts, local search and status filters, and isolated add and edit workflows. The initial fixture review kept both live menu gates off.
- Confirmed the original menu endpoint methods, bearer role, body and response types, and error statuses. Enforced the UTF-8-byte name limit specified in the contract prose. The schema's length keywords alone describe characters. Existing API references and the production roadmap remain intact.
- The owner approved Android's read-only network state permission. Menu connectivity loss hides data, and a fresh authorized retrieval is required for recovery.
- Dart formatting, Flutter analysis, all 132 automated tests, Git whitespace checks, the Android debug build, and both Web builds passed. Chrome verified the regular protected Web entry point and the isolated Menu grid, list, search, filter, form, loading, error, and empty states. The browser widget-runner limitation remains open.
- Installed the checksum-verified APK on the Motorola Edge 50 Fusion without clearing app data. The existing session restored through `GET /me` with HTTP 200. Verified the signed-in Menu approval notice and disabled Add action. No live menu, order, or image requests occurred.
- The owner subsequently authorized hosted `GET /menu` for verified Order Takers in an Android debug review build. Live mutations remain disabled pending exact test record and cleanup approval. Stage D visual approval and Stage E authorization remain open.
- Installed the checksum-verified read-only review APK on the Motorola Edge 50 Fusion, retaining the existing session. Sanitized diagnostics recorded HTTP 200 for `GET /me` and for both the initial `GET /menu` and explicit refresh. Verified the returned counts, search, inactive filter, grid and list, and disabled Add action. Kept Menu screenshots in the ignored review directory. No live mutations were sent.
- Re-ran Dart formatting, Flutter analysis, all 132 automated tests, and Android and Web builds for the read-only review. The regular Web build passed local Chrome smoke checks at mobile and desktop widths with zero external requests.
- The owner passed all nine read-only acceptance checks and approved the separate one-item hosted mutation review in D44, with final inactive cleanup. Final Stage D visual approval and checkpoint remain pending.
- On the Motorola Edge 50 Fusion, the scoped Android review recorded HTTP 200 for the baseline GET, HTTP 201 for the one approved POST, HTTP 200 for the edit and each availability PATCH, and HTTP 200 for final reconciliation. The approved record was created at 1000 paise, updated to 1550 paise, deactivated, reactivated, and left inactive. Counts changed from 3 total, 3 active, 0 inactive to 4 total, 3 active, 1 inactive. The prior records matched the baseline.
- Checked Add and Edit in light and dark themes, confirmed invalid inputs and unchanged edits disable submission, and observed KitchenFlow Pulse during both saves. Cancel left the item active on the next GET. The create recording shows a brief unavailable message during successful list reconciliation. This remains open for visual review.
- The scoped Android debug APK and standard Android debug and Web builds passed. The automated suite passed 135 tests. Local Chrome passed mobile and desktop smoke checks without external requests. The original Flutter browser widget-runner limitation remains open.
- Reinstalled and checksum-verified the standard read-only Android APK without clearing app data. The restored session and Menu retrieval both returned HTTP 200. Add remained disabled, and the approved inactive item opened in a read-only detail view.
- Investigated the post-create flash before the operational update. After a confirmed POST, the controller cleared the returned list before the editor closed and started a background GET. The still-mounted editor interpreted the missing list as unavailable. The refresh started without the verified rows, so Menu also briefly lost its counts.
- D45 authorizes normal Menu reads, edits, creation, and availability changes for verified Order Takers in the Android debug configuration. The API boundary requires an Order Taker bearer grant. The one-item test target was retired, and the acceptance policy remains in isolated tests.
- The controller now merges each confirmed save response before the editor closes, shows success feedback, and refreshes without clearing the verified rows. A recoverable GET failure displays a retry message alongside the last verified data and blocks writes until a later GET succeeds. Network loss, authorization failure, and session changes still clear protected data.
- A read-only GET on the installed operational APK returned IDs 1–4, with 4 total, 3 active, and 1 inactive. ID 4 remained inactive at 1550 paise. The reported three-item screenshot differs from the current response and matches the pre-create count documented in D44. No records were changed during operational verification.
- The Motorola showed the same counts after explicit refresh, leaving and reopening Menu, and a cold restart. The restart restored the verified session through HTTP 200 from `GET /me`, followed by HTTP 200 from `GET /menu`. Checked both themes and layouts, Add and Edit, canceled deactivation and discarded local edits, and count independence from search and filtering.
- The owner confirmed on the Motorola that the offline state hid the Menu and reconnection restored 4 total, 3 active, and 1 inactive.
- Passed Dart formatting, Flutter analysis, all 138 automated tests, Git whitespace checks, the operational Android debug build, and the standard Web build. The local Chrome smoke check passed at mobile and desktop widths with zero external requests. The Flutter browser widget-runner limitation remains open.
- The owner verified all eight functional acceptance checks and requested a final interaction refinement. Grid and list previews open read-only Item Details, with separate Edit controls on the cards and details. Details follows the current Menu record by server ID and session generation. Stage D awaits final visual approval.
- Installed and checksum-verified the refined APK on the Motorola Edge 50 Fusion. The restored session and live Menu returned HTTP 200. Verified the grid image, list preview, Back, separate Edit buttons, and Cancel on active and inactive items. Captured the grid, list, details in both themes, and existing editor. The latest read showed 5 total, 4 active, and 1 inactive. Item 4 remained inactive, and verification sent no live mutations.
- Dart formatting, Flutter analysis, all 145 automated tests, Git whitespace checks, and Android debug and Web builds passed. Local Chrome verified the standard Web entry and sign-in flows with zero external requests. The Flutter browser widget-runner limitation and pending image contract remain open.

## 2026-12-15 Phase 03 Milestone 04 Stage C

- Started from clean Stage B checkpoint `95aa6b3`. Added shared image presentation, source resolution, a menu-item metadata boundary, a gated public downloader, and upload validation. See D40 in the [decision log](11_DECISION_LOG.md).
- Documented the supervisor's confirmed image rules, the future per-item management screen, and outstanding API questions. The existing Menu remains a placeholder and Stage D requires separate authorization.
- Dart formatting, Flutter analysis, all 111 tests, Git whitespace, the normal Android and Web builds, and the isolated Web build passed. The regular bundles were checked for test-gallery and fixture markers. Chrome verified the protected regular Web bundle, then verified the isolated gallery at phone and desktop widths, including both themes and retry recovery. No external requests were observed in those smoke checks. The known Flutter browser widget-runner limitation remains open.
- On the Motorola Edge 50 Fusion, verified both themes and retry and thumbnail layouts in Android Chrome using a temporary loopback-only ADB tunnel. Removed the tunnel and returned to the same installed native application process with its existing data. No live FoodSetu or image API calls were made for Stage C.
- The owner approved Stage C with a skeleton shimmer for pending images. The refinement retains dimensions and retry, uses a static skeleton for reduced motion, and leaves KitchenFlow Pulse available for major operations. See D41 in the [decision log](11_DECISION_LOG.md).
- Closure passed formatting, analysis, all 112 tests, Android and Web builds, and Git whitespace checks. The refined image harness passed Chrome checks in both themes and produced updated loading screenshots. The normal builds passed fixture isolation checks.

## 2026-12-15 Phase 03 Milestone 04 Stage B

- Started from the clean Stage A closure commit `ee857d8`. Added read-only Order Taker Profile, masked mobile with explicit reveal and hide, synchronized theme controls, installed Android version name, and logout confirmation. See D38 in the [decision log](11_DECISION_LOG.md).
- Profile reads the existing verified session; opening it sends no identity request. Confirmation delegates to the existing logout implementation and recovery flow. Live logout remains owner-initiated. Stage C awaits separate authorization.
- Dart formatting, Flutter analysis, all 93 automated tests, Git whitespace, and the Android debug and Web builds passed. The regular Web bundle passed signed-out checks at phone and desktop widths. The Flutter browser test iframe also stalled on a minimal fixture independent of KitchenFlow. A separate headless Chrome check verified Profile at both widths and produced light and dark screenshots using a synthetic identity.
- Installed and checksum-verified the APK on the Motorola Edge 50 Fusion without clearing app data. The existing session restored via one authorized `GET /me` with HTTP 200. Verified Profile fields, mobile reveal and reset, both theme controls, the installed version, and dismissal of the logout dialog via Cancel and Android Back. The phone remained signed in with the number masked. No live logout or operational requests were made.
- The owner subsequently confirmed all eight manual acceptance checks, including actual sign-out and subsequent sign-in, and approved the local Stage B checkpoint. Independent verification of server-side token revocation remains open. See D39 in the [decision log](11_DECISION_LOG.md).
- The closure rerun passed Dart formatting, Flutter analysis, all 93 tests, Android debug and Web builds, and Git whitespace checks. The proposed checkpoint was reviewed for secrets, personal account data, and unrelated changes.

## 2026-12-15 Phase 03 Milestone 04 Stage A

- Started from the clean, owner-approved Milestone 03 checkpoint `dbcc020`. The owner approved the Order Taker workspace foundation and the revised future operational requirements. See D36 in the [decision log](11_DECISION_LOG.md).
- Added the branded workspace header, verified first-name greeting and localized date, disabled New Order, four unavailable counts, and themed navigation. Profile retains logout and Orders and Menu remain placeholders.
- Documented the menu grid and list, image-based interfaces and per-item image management, required table or takeaway reference in existing order notes, completion confirmation, menu authorization checks, and approved live test records. Image transport and all other operational integrations remain gated.
- Dart formatting was clean across 68 files, Flutter analysis found no issues, and all 83 automated tests passed. The ARM64 Android review APK and Web build succeeded. Chrome verified the regular Web build at 390 and 1280 logical pixels, including signed-out route protection. The Flutter browser test runner stalled. A separate local presentation fixture verified the dashboard in Chrome at both widths without external requests.
- Installed and checksum-verified the Android review APK on the Motorola Edge 50 Fusion. The owner signed in with an approved Order Taker account. Sanitized diagnostics recorded HTTP 200 for login and for the existing `GET /me` on cold restart. Verified the greeting, four unavailable counts, disabled New Order, both themes, four destinations, and Profile logout availability. The launch reported no fatal or unhandled app errors. Saved both Home captures in the ignored review build directory. No live menu, order, or image requests occurred.
- The owner visually approved Stage A. The final refinement capitalizes the first grapheme of the greeting while preserving the registered name and full date format. New Order stays disabled. The owner approved one clickable card once order creation is operational. See D37 in the [decision log](11_DECISION_LOG.md).
- Closure checks passed for Dart formatting, Flutter analysis, all 84 tests, the Android review APK, the Web build, and Git whitespace. The full diff review found only the intended Stage A changes and synthetic test inputs.

## 2026-12-15 Phase 03 Milestone 03 closure

- Removed the Explore demo button, the credential-free role picker and provider, and the demo routes. Signed-out visits to the former URLs show unavailable-page recovery. Direct staff workspace access requires a verified session and server-assigned role.
- Preserved authenticated workspace navigation and the shared light and dark design. Test fixtures cover role-specific navigation, sign-out, and guarded routes. See D34 in the [decision log](11_DECISION_LOG.md).
- Dart formatting and Flutter analysis passed. All 78 automated tests passed. The ARM64 Android debug APK and Web build succeeded. Chrome at 390 and 1280 logical pixels verified sign-in, registration, theme switching, browser Back, and route protection. It recorded no uncaught errors or external requests.
- Installed the Android review APK over the existing app on the Motorola Edge 50 Fusion and verified the installed checksum and cold launch. The launch check found no fatal or unhandled error markers.
- The owner confirmed all six manual acceptance checks on the Motorola Edge 50 Fusion, including existing login, server-assigned role navigation, access to the registration screen, and unchanged startup behavior. The owner approved Milestone 03 closure and authorized one local checkpoint. See D35 in the [decision log](11_DECISION_LOG.md).
- At closure, Dart formatting was clean across 65 files, Flutter analysis found no issues, and all 78 automated tests passed. Git whitespace and protected-file checks passed.
- Order Taker Home, Orders, and Menu and Chef Kitchen and History still display placeholders behind the verified-session guard. Profile displays session status and offers logout. Live Web authentication, live menu and order integration, and production authentication acceptance retain their existing gates.

## 2026-12-14 Phase 03 Milestones 01 and 02 closure

- The owner personally tested KitchenFlow on the Motorola Edge 50 Fusion, confirmed live registration and login, approved the final startup presentation, and authorized the local checkpoint for both milestones. See D33 in the [decision log](11_DECISION_LOG.md).
- The approved Android startup targets 2,250 ms from Flutter's first visible frame, including a 1,250 ms fully visible welcome and a 250 ms exit when verification is ready. Reduced motion uses a 750 ms static welcome and a direct handoff when ready. Verification runs concurrently. Physical checks covered signed-out and signed-in cold starts, light and dark themes, reduced motion, and background resume without replay.
- Hosted review authorization covers `POST /register`, `POST /login`, `GET /me`, and `POST /logout` in the opt-in Android debug build. The owner completed registration and login manually. A signed-in cold launch returned HTTP 200 from `GET /me` and opened the assigned workspace. Logout success, unauthorized responses, and local cleanup have automated coverage. Independent live verification of server token revocation remains open.
- Final Dart formatting and Flutter analysis passed. All 78 automated tests passed, the Android debug and profile builds succeeded, and Git whitespace checks passed. The approved Master Prompt, original API contracts, branding reference, and production roadmap were preserved.
- Authentication and Android encrypted storage were implemented early. Phase 04 retains production authentication acceptance. Hosted scope, unresolved backend contracts, staging for later features, authenticated Web, representative device coverage, release profiling, production branding and identity, signing, and distribution carry forward.

## 2026-12-14 Milestone 02 branded startup timing refinement

- The owner approved the startup visuals and a 2,250 ms target presentation from Flutter's first frame. See D32 in the [decision log](11_DECISION_LOG.md). The centered mark carries across the first 300 ms. The text enters over the next 450 ms. The full welcome remains through 2,000 ms, followed by a 250 ms exit when session initialization is ready. Reduced motion uses a 750 ms static welcome when ready.
- Startup and session verification run concurrently. Pulse appears during genuine pending work. An outstanding verification retains the welcome, and returning from the background preserves the completed startup state.
- Flutter formatting and analysis passed, and all 78 automated tests passed, including timing boundaries, fast and slow verification, early and late verification failures, reduced motion, and resume.
- On the Motorola, the regular signed-out dark debug and light profile APKs displayed their destinations 2,285 ms and 2,266 ms after the first Flutter frame, respectively. The fully visible welcome held approximately 1.33 seconds in debug and 1.24 seconds in profile. The first Flutter raster took 1,968 ms and 158 ms after Dart entry in those respective samples. Reduced motion displayed a static welcome with a direct handoff after 753 ms. Sequential screenshots preserve the recording timestamps.
- In the signed-in debug cold launch, the first Flutter raster took 1,830 ms after Dart entry. The presentation took 2,260 ms, including approximately 1.12 seconds with the welcome fully visible. Hosted `GET /me` returned HTTP 200 and the assigned workspace opened. A background and hot-resume check retained the same process and the same single presentation. The owner reviewed this installed debug build for closure.

## 2026-12-14 Milestone 02 final Android startup review

- The owner confirmed live login and registration and requested a startup-only fix. The baseline recording reproduced Android's launcher-icon fallback and an unthemed loading label during the handoff. Android now passes the centered K/fork mark to Flutter on matched light and dark surfaces. Flutter uses normal Material typography and starts the welcome entrance after the first frame is rasterized.
- Dart formatting and Flutter analysis passed. All 77 tests passed, including fast initialization, stationary logo placement, loading typography, reduced motion, and restored-session navigation. The Android debug and profile builds passed.
- Recorded actual cold launches on the Motorola Edge 50 Fusion. Signed-out launches reached sign-in in dark debug and both profile themes. The owner signed in using the restored debug build and the sanitized log confirmed HTTP 200 for login and for `GET /me` on the next cold launch. The capture showed Pulse during verification, then the assigned workspace.
- At this checkpoint the installed debug app was available for the owner's final visual review. The approval is recorded in the closure entry above.

## 2026-12-14 Milestone 02 hosted registration activation

- The owner explicitly approved hosted registration in the Android review build and will submit their test account directly. See D30 in the [decision log](11_DECISION_LOG.md). Removed the separate registration gate and kept the existing form validation, selected role and invitation payload, Pulse, and duplicate-submission guard. Menu, order, and Web requests remain disabled.
- Dart formatting, Flutter analysis, all 74 tests, and the Android debug build passed. Installed and launched the updated review APK on the Motorola Edge 50 Fusion. Live registration is ready for owner testing.

## 2026-12-14 Milestone 02 hosted authentication and startup review

- The owner conveyed supervisor authorization to use the existing hosted FoodSetu environment for approved-account Android authentication testing. See D29 in the [decision log](11_DECISION_LOG.md). The opt-in Android debug build permits login, session identity verification, and logout. Live registration requires separate confirmation before enabling its build gate. Menu, orders, Web, and release traffic remain disabled.
- Formatting and Flutter analysis passed, all 74 tests passed, and the opted-in debug APK installed and launched on the Motorola Edge 50 Fusion. The Web build stayed offline in Chrome even with both Android review flags supplied.
- The sanitized log recorded a hosted login response of HTTP 401. The owner authorized a cold restart, which produced no observed `/me` request. These initial attempts had yet to demonstrate sign-in, server-role navigation, restoration, or logout. Registration had yet to be submitted.
- Measured three cold launches per mode on the same API 36 phone using offline builds and Android's Activity Manager. Median activity startup was 2,881 ms in debug and 587 ms in profile. Debug logged 134–167 skipped frames. Profile emitted no skipped-frame warning in these samples.
- The median first Flutter rasterized frame was 1,997 ms after Dart entry in debug and 165 ms in profile. The median secure-storage read took 1,141 ms in debug and 377 ms in profile, including platform dispatch and scheduling. The read overlaps startup, and the timings do not isolate Keystore operations. The delay was already evident before the first Flutter frame. No startup design, session verification, or security changes were made.

## 2026-12-14 Phase 03 Milestone 02 checkpoint

- The owner authorized the branded text animation, KitchenFlow Pulse, and early authentication integration. See D28 in the [decision log](11_DECISION_LOG.md).
- Added automatic branded startup and theme-aware reduced-motion behavior. Replaced simulated credential flows with the documented registration, login, session verification, and logout operations through the existing API client. Credential-free previews use separate state and routes.
- Resolved Flutter Secure Storage 11.2.0 for Android, preserving minimum API 24. The debug APK includes cloud backup and device-transfer exclusions. The isolated test on the Motorola Edge 50 Fusion running Android 16 verified encrypted write and read, persistence across a process restart, and credential cleanup. The storage test used a separate namespace and a synthetic value.
- Dart formatting and Flutter analysis passed. All 72 automated tests passed. The Android debug and Web builds succeeded. Chrome smoke checks covered mobile and desktop layouts, guarded routes, both themes, registration and login validation, browser navigation, both demos, and zero external requests or uncaught exceptions.
- Installed the regular debug APK after the isolated storage check, verified its hash on the Motorola, and cold-launched it with Flutter attached. The checked logs contained no crash, ANR, or unhandled Flutter exception. The debug launch reported 179 skipped frames. Startup appearance and interactions await manual owner review. The plugin dependency build automatically installed Android SDK Platform 35 and CMake 3.22.1 using existing licenses. KitchenFlow still compiles and targets API 36.
- The authorized backend and test account details remain open. Live requests are disabled. Phase 04 retains live authentication and revocation acceptance, and authenticated Web access has a separate approval gate. Physical API 24 compatibility and actual device-transfer testing remain open.

## 2026-12-14 Phase 03 Milestone 01 checkpoint

- Recorded the approved design direction and milestone scope in D27 of the [decision log](11_DECISION_LOG.md). Updated the design system, screen specifications, and architecture records.
- Replaced the interactive welcome screen with automatic branded startup and sign-in. Web removes the branded startup surface on Flutter's first frame. Android retains the native icon and hands off to Flutter on a matching light or dark surface. The startup transition respects reduced motion and is outside navigation history.
- Updated registration to show errors after editing and leaving invalid fields. Create demo account remains disabled until all fields pass local contract validation and a role is selected. Submission stays in the isolated development preview and guards against duplicate activation.
- Dart formatting covered 37 files, Flutter analysis found no issues, and all 53 automated tests passed. The ARM64 Android debug APK and Web build succeeded. Chrome at 390 and 1280 logical pixels verified the startup redirect, registration state, role selection, themes, refresh, browser Back, both demo roles, and unknown-route recovery. Chrome reported no uncaught errors or external requests.
- At this checkpoint, physical Android verification of the updated handoff remained pending and live FoodSetu transport was disabled. Later checkpoints record the device review and hosted authentication authorization.

## 2026-12-14 Phase 02 closure checkpoint

- The owner reviewed the B1–B6 reports, confirmed all 21 manual checks on the Motorola Edge 50 Fusion running Android 16 (API 36), reported no blocking issues, and approved Phase 02 closure and the final local Git checkpoint. See D26 in the [decision log](11_DECISION_LOG.md).
- Stages B1–B6 are complete. The final Dart formatting check covered 33 files. Flutter analysis found no issues and all 45 automated tests passed. The phase also verified Android and Web builds, Chrome preview flows, and native wireless debugging.
- Live FoodSetu networking remains disabled. Authorized staging, live integration, production authentication and encrypted storage, backend contract clarifications, physical API 24 coverage, release profiling, production branding and identity, signing, and distribution remain open.
- The B6 record below preserves the debug skipped-frame, Android Back dispatcher, and Flutter debug intent warnings. Phase 03 awaits separate approval.

## 2026-12-14 Phase 02 Stage B6 runtime checkpoint

- Verified a Motorola Edge 50 Fusion running Android 16 (API 36, ARM64) over wireless ADB. Installed the verified debug APK in place, kept `com.example.kitchenflow`, and attached the Flutter debugger.
- Observed welcome rendering, login and registration validation, password masking, both registration roles, both preview workspaces, light and dark mode, keyboard dismissal and registration Back, logout and Back after logout, and Home/resume with the preview tab retained. Hot reload preserved the Chef tab and theme. Hot restart cleared the in-memory preview state.
- The debug cold activity launch took 3.21 seconds. Hot reload reported 370 ms and hot restart reported 3.38 seconds. App logs showed skipped-frame, Android Back dispatcher, and Flutter debug launch-intent warnings. The inspected app logs contained no crash, ANR, or unhandled Flutter error. Release performance profiling remains open.
- Reran formatting, analysis, and all 45 tests successfully. Live FoodSetu transport remains disabled. The demo required no real credentials, and no real tokens or operational fixtures were introduced.
- The owner confirmed the native splash, welcome screen and Get Started action, blank sign-in validation, password visibility, registration opening, and both registration-role selections on the Motorola.
- The owner confirmed Order Taker Home, Orders, Menu, and Profile, and Chef Kitchen, History, and Profile. In both previews, light and dark mode, logout, and Android Back after logout passed. The owner also verified Home and resume, keyboard opening and dismissal, and scrolling, and observed no unexpected crashes or layout issues.
- After the hands-on review, verified that the installed APK SHA-256 matched the Phase 02 build and reran all 36 network and session tests successfully. Relaunched the installed app to restore the Flutter debug session after it disconnected.
- No application code, dependencies, or Android configuration changed during B6 verification. The subsequent closure approval is recorded above.

## 2026-12-14 Phase 02 Stages B1–B5 checkpoint

- The owner approved real FoodSetu data for functional features, Android as the primary production platform, and Web for development previews. The existing role demo remains an identified development preview. See D22 and D23 in the [decision log](11_DECISION_LOG.md).
- Resolved Flutter Riverpod 3.5.0, Dio 5.11.1, and GoRouter 18.2.0. The isolated probe passed Dart formatting, analysis, the six baseline widget tests, Android and Web builds, and a Chrome runtime exercise of all three packages. Existing locked package versions were preserved. The reviewed active Pub advisory for Dio affects versions earlier than 5.0.0.
- Migrated theme selection and demo role to separate Riverpod providers and centralized routing with GoRouter. Preserved the welcome screen, branding, forms, explicit role selector, responsive navigation, and both development roles.
- Mapped all 11 FoodSetu operations to the original OpenAPI contract. Added approved-destination checks, typed envelopes and failures, bearer injection, cancellation, and sanitized diagnostics. Application transport remains disabled with zero automatic retries. Tests use injected adapters.
- Added session verification state, account and request generations, expiry, connectivity state, and an injectable credential storage interface. Automated tests use an in-memory store. Native encrypted storage and real authentication remain Phase 04 work.
- Final lockfile resolution, Dart formatting, Flutter analysis, and all 45 tests passed. The ARM64 Android debug APK and isolated Web build succeeded. The debug APK is 116.7 MB. Release size and startup profiling remain Phase 14 work. Chrome at 390 and 1280 logical pixels verified the demo routes, both roles, responsive layout, theme switching, refresh, Back, logout, direct workspace access, and unknown-route recovery. The Chrome test observed zero external requests.
- No live FoodSetu calls, native runtime installation, Git commit, or push occurred. Android runtime verification on a physical device is required before Phase 02 closure. Keep the original API contracts, approved artwork, Master Prompt, and production roadmap intact.

## 2026-12-11 Phase 01 closure checkpoint

- The owner manually verified native KitchenFlow on the Motorola Edge 50 Fusion over wireless ADB, accepted the implementation and verification results, and approved Phase 01 closure and a local Git checkpoint. See D21 in the [decision log](11_DECISION_LOG.md).
- Added the Kotlin Android host, Gradle configuration, launcher resources, and native splash derived from the approved artwork. KitchenFlow `0.1.0+1` uses the temporary ID `com.example.kitchenflow`, minimum API 24, and compile and target API 36.
- Verified the Flutter Android toolchain and SDK licenses with `flutter doctor -v`. Dart formatting and Flutter analysis passed, all six widget tests passed, and the isolated web build succeeded. The existing loopback and Wi-Fi previews both returned HTTP 200.
- At closure, reran Dart formatting, Flutter analysis, and all six widget tests successfully. Flutter added `android/**` to the analyzer exclusions alongside the existing platform and build exclusions.
- Built the ARM64 debug APK and checked its manifest, version, and SDK levels. Installed with `flutter run` over wireless ADB on a Motorola Edge 50 Fusion running Android 16 (API 36). Confirmed foreground launch, welcome screen rendering, and hot reload. USB remains preferred for ongoing development.
- On the phone, verified credential-free entry to both demo roles, Orders and History navigation, theme switching, logout, and explicit selection of either registration role. The first debug launch logged skipped frames. Startup profiling remains part of Phase 14.
- Preserved the shared Dart app, web files, dependency manifest and lockfile, approved artwork, Master Prompt, original API references, and production roadmap. Physical Android testing covered API 36. API 24 device coverage, production identity and branding, and release signing remain open.

## 2026-12-11 approved web prototype checkpoint

- Verified Dart formatting, Flutter analysis, all six widget tests, and a web build in an isolated output directory. The existing previews retained their build.
- Reviewed the checkpoint for credentials, private configuration, and generated artifacts. The checkpoint preserves the web app, themes, branding, and registration role selector.

## 2026-12-11 prototype milestone 02 checkpoint

- Replaced the registration dropdown with a reusable sliding role selector. Both roles remain visible, and registration still requires an explicit choice. Formatting, analysis, all six widget tests, and the refreshed web build passed.
- Kept the approved welcome layout and added Get Started. Centralized the warm light and dark palettes, typography, controls, cards, feedback states, and reusable branding.
- Added simulated login and registration, credential-free demo entry for both roles, role-specific placeholder navigation, and logout. The session stores only a demo role and the selected theme in memory. Fictional sign-in opens the Order Taker preview. Production role resolution remains with FoodSetu.
- Formatting and analysis passed, all five widget tests passed, and the web build succeeded. Verified Chrome sign-in navigation, demo entry, theme switching, and logout at desktop, tablet, and phone widths. The updated build is served on local loopback.
- The full Order Taker and Chef workflows await approval for a later prototype milestone. No new packages were required.

## 2026-12-11 web prototype checkpoint

- Imported a web-only Flutter scaffold from a temporary directory. KitchenFlow `0.1.0+1` opens a responsive welcome screen with the approved branding reference and a temporary Material 3 light theme.
- Verified Flutter 3.50.2, Dart 3.14.2, and Chrome 158.0.8127.108. Resolved `material_ui` 1.13.0, `flutter_lints` 6.0.0, and the SDK packages for the app and widget test.
- Dart formatting and `flutter analyze` passed. The widget smoke test passed at a phone-sized viewport and exercised opening and closing the prototype dialog. `flutter build web` passed. Chrome rendered the locally served build at desktop and phone widths with no uncaught page exceptions.
- The local review server uses loopback access. This milestone covers the welcome screen. Mock workflows require separate approval, and native setup, staging verification, and release checks remain subject to the [production roadmap](07_DEVELOPMENT_ROADMAP.md).

## 2026-12-11 completion checkpoint

The owner accepted the read-only assessment and documentation consolidation and explicitly approved Phase 00 closure. The approved development baseline includes the product and technical decisions, intended restaurant-wide staff order access, basic table identification, the current Master Prompt, and the 16-phase roadmap. Final approval is recorded in the [decision log](11_DECISION_LOG.md).

The owner authorized a local Git checkpoint for `AGENTS.md`, `README.md`, `CODEX_PROMPTS.md`, and the project specs and records in docs 02–13. The approved Master Prompt, original API references, and branding artwork are preserved. Flutter initialization, application testing, and staging verification remain outside this documentation checkpoint.

Documentation checks passed for the approved change scope, relative links, original roadmap phases, protected files, API notes limits, and Git diff whitespace.

## Open gates

- Await authorization for Stage E. D45 covers normal Order Taker Menu use in the authorized Android build. Additional autonomous live mutations require separate exact approval.
- Assess Core PHP and Laravel image API compatibility when authorized. Keep image integration gated pending the assessment and owner approval.
- See [known issues](12_KNOWN_ISSUES.md) for company authorization, platform readiness, application identity, production assets, backend and staging dependencies, table rules, retention policy, palette, and release decisions.

Update future checkpoints with the date, task, changed files, checks and actual results, blockers, next authorized action, and commit ID if authorized.
