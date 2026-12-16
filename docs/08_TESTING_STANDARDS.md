# Testing and acceptance

Record command, environment, expected and actual results, pass/fail/not run, and evidence for each phase. Use mocks and local fixtures for development and automated testing until dedicated staging and test accounts are authorized. Obtain authorization before live mutations and restrict them to approved staging. Company and backend dependencies are tracked in [known issues](12_KNOWN_ISSUES.md).

## Unit and widget coverage

- Test envelope parsing, typed role projections, byte-based validation, exact paise conversion, transition rules, revision conflicts, session restoration and expiry, polling disposal, and obsolete response rejection.
- Test table and overall notes composition using the owner-approved format, preserving item notes and overall instructions. Cover combined 499/500/501 UTF-8 bytes after trimming, including separators and multibyte text. Verify recoveries reuse the exact final payload. Cover missing, ambiguous, and unrecognizable identifiers without losing notes.
- Test forms, guards, navigation and discard behavior, cart, operational dashboard and labelled partial counts, status actions, tagged and legacy order cards/details, loading/empty/error/recovery states, text scaling, and small and large screens. Test contrast on the actual component pairs in both themes.
- Test offline route and back-stack protection, blocked reads and mutations, absence of stale operational views, secure preservation of drafts and unresolved submissions, reconnect plus applicable session verification, backend failure, and expired-session recovery.
- Test one poll in flight per scope, bounded backoff, manual refresh, pause/resume/disposal, initial alert baseline, and deduplication of new visual events. Test active-page displacement and pagination without a false terminal alert, then detail/history reconciliation of a confirmed terminal state.
- Test account isolation across logout and account switch. Verify local sign-out when revocation is unconfirmed presents that message, clears credentials and protected state, and stops authenticated work.

## Authorized staging acceptance

| Scenario | Required evidence |
|---|---|
| Test setup | Dedicated approved staging, at least two separate authorized order taker accounts and a chef account, and backend developer confirmation of cross-staff reads and mutations. |
| Sessions and roles | Register and log in with both roles, restore, sign out, and confirm server revocation with `/me` returning 401 after successful logout. Verify unauthorized role and transition errors, chef menu denial, and omission of chef financial fields, creator ID, and UUID, including item prices on all applicable responses. |
| Menu and core order flows | Add, edit, deactivate, and reactivate menu items. Verify `NEW → PREPARING → READY → COMPLETED` and separate cancel/reject flows with required reasons. Cover pagination/history and concurrent changes on two devices. |
| Cross-staff reads | Staff A creates an order. Staff B can find it in active orders, open details, and view it in terminal history after a valid transition. Verify the inverse with a B-created order. |
| Cross-staff actions | Staff B cancels an A-created `NEW` order with a valid reason and current revision. On a separate A-created order, the chef advances it to `READY` and staff B completes it using the current revision. Verify server status, reasons, revisions, and both staff views. Exercise a stale cross-staff action that returns 409 and refetches before another attempt. |
| Table identification | Enter table identification and overall and per-item notes. Inspect the request for the existing overall notes and unchanged item notes, and the rendered table label on relevant staff and chef cards and details. Verify a legacy order with ordinary notes and no recognizable identifier. |
| Simultaneous legitimate orders | Staff A and B submit independently with matching food and table identification, using separate UUIDs. Verify two distinct orders appear without automatic rejection and synchronize after creation. |
| Technical duplicate recovery | Simulate a double tap and an uncertain create outcome. Verify repeated taps send one initial request, the initial create returns 201, and successful same-account replay with the original UUID and exact payload returns 200 with the same server order ID. Verify only one server order was created. Check current status on replay. Confirm and record backend behavior for repeated menu IDs with separate notes, replay normalization, price changes, and deactivation. |
| Failure and recovery | Exercise offline/timeout/reconnect and relevant 401/403/409/422/429/500 behavior. Use fixtures for disruptions or error conditions that staging is not authorized to induce. |

Milestone 02 checks authentication contracts, guarded navigation, request cancellation, duplicate submission, role and account isolation, expiration, and Pulse behavior with isolated automated tests. Use a separate native test namespace to verify encrypted storage across a process restart and cleanup. The regular app has no test adapter. These checks leave live server role assignment, token revocation, and device-transfer acceptance open.

The owner authorized the existing hosted service as the environment for manual Android authentication review. The owner submits test registration directly in the app using the approved role and matching invitation. An approved account holder enters credentials directly in the app for login, cold restart through `/me`, and logout. Standalone performance comparisons and automated tests run offline. Signed-in startup verification uses the authorized `/me` call. Other live integration testing retains its existing authorization gates.

At Milestone 02 closure, the owner accepted the manual Motorola startup, registration, and login checks. A signed-in cold launch returned HTTP 200 from `GET /me` and opened the assigned workspace. The final suite passed all 78 tests, and the Android debug and profile builds succeeded. Phase 04 retains the production authentication acceptance checks above, including independent logout-token revocation verification.

Milestone 03 checks signed-out direct navigation to the former demo URLs and the protected staff URL. Test role-specific navigation and logout with verified sessions supplied by isolated API and storage fixtures.

Milestone 04 Stage A checks verified names from login and restoration, blank and Unicode greetings, a locale-formatted device date, responsive and reduced-motion navigation, and unavailable counts and actions in both themes. Verify authenticated dashboard layouts in isolated tests and verify signed-out behavior in the regular Web build. Live operational tests require approved test records. Add acceptance coverage for required table or takeaway notes, completion confirmation, menu editing permissions, and image behavior when the affected features and contracts are available.

Milestone 04 Stage B covers verified Profile data, Unicode initials, masking and reset, synchronized theme controls, package version, and logout confirmation and recovery. Check cancellation on the physical review build. Live logout is reserved for the owner to initiate. Use synthetic account information for shareable Profile screenshots.

Milestone 04 Stage C tests stable geometry, image states and retry, placeholder semantics and themes, JPEG and PNG file checks and slot limits, and public image transport protections with isolated adapters. Use `tool/image_review/main.dart` as a separate build target for the visual harness. Keep it off the normal application route tree and out of public hosting.

Stage D tests the Menu contract, exact price conversion, filtering and full-list counts, retained rows during refresh, successful save followed by reconciliation, visible refresh failures, confirmation cancellation, duplicate submission, offline hiding, and session invalidation using isolated transport. Build `tool/menu_review/main.dart` separately to capture fixture states. The authorized operational Android debug build enables both Menu gates. Keep device verification to read-only GET and canceled forms unless the owner approves exact mutations. Capture only Menu views and report sanitized statuses and aggregate counts.

Verify that grid and list previews open read-only Item Details and their separate Edit controls open only the editor. Exercise both themes, a narrow screen with enlarged text, long names, missing items, offline recovery, session expiry, and a successful edit of one of two fixture rows with matching names and prices. Assert the PATCH uses the selected server ID and the details and list reflect the reconciled response.

### Live Menu mutation acceptance

Before enabling writes, obtain owner approval for the authorized account and server permissions, the unique initial and updated names and prices, and the final cleanup action. Perform the sequence below against the authorized hosted service only after that approval.

1. Retrieve the baseline menu and verify the approved identifier is unique.
2. Create one approved test item with `POST /menu` and record its server-assigned ID.
3. Retrieve the menu and verify the test item by ID.
4. Update the name on that same ID with `PATCH /menu/{id}`. Retrieve the menu and verify the name.
5. Update the price on that same ID. Retrieve the menu and verify the price.
6. Deactivate that item and verify its inactive status in a fresh retrieval.
7. Reactivate that item and verify its active status in a fresh retrieval.
8. Apply the approved cleanup to the same ID and verify the final state. The API documents no Menu DELETE operation.

Stop on an uncertain response. Refresh and reconcile the test item by its approved identifier, server ID when available, and expected fields before any further submission. Stop for owner review when the result cannot be established. Limit all changes to the approved test item and leave live mutation gates off after the review.

D44 completed the separate one-item live test. A fresh list confirmed the final item at 1550 paise with `active: 0`. The scoped acceptance policy remains in isolated tests, and its runnable target is retired. D45 authorizes normal use by verified Order Takers. It grants no additional autonomous live writes during verification.

Use a pinned compatible SDK in CI. Run `flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, and `flutter test` when the app exists. Run authorized integration tests as the environment allows. For profile/release tests, record OS, device, build mode, sample count, and metrics. Agree regression thresholds before release. Report unrun checks and unresolved critical defects. Each exit gate requires owner approval and a reviewed checkpoint.
