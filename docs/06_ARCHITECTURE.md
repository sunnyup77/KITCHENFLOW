# Architecture

The approved stack is Flutter, Dart, Material 3, Riverpod, Dio, go_router, and platform secure storage. Phase 02 resolves `flutter_riverpod` 3.5.0, `dio` 5.11.1, and `go_router` 18.2.0 alongside `material_ui` 1.13.0. Phase 03 Milestone 02 brings forward Android session storage using `flutter_secure_storage` 11.2.0 and the Android backup policy.

## Shared services and feature state

Use feature-first layers from UI to notifier/provider, repository, feature API service, shared API client, and backend. Centralize configuration, endpoints, route guards, auth interception, storage, typed errors, theme, notification feedback, and sanitized logging. Attach tokens only to approved hosts. Widgets render typed state and invoke defined actions. Use one session owner and one source of order state per authenticated account, with separate staff and chef projections. In-session order state for staff can represent orders across creators only within verified backend authorization. Use immutable state, selective subscriptions, request cancellation, session-generation guards, revision checks, and lifecycle disposal.

The root provider scope, centralized routing, and theme mode provider live in `lib/app/`. The router owns authentication, session recovery, the guarded staff workspace, and recovery for unknown routes. Phase 03 Milestone 03 removes the separate demo role provider and routes. Form input, focus, password visibility, and workspace tabs stay local. Keep navigation and state wiring separate from visual composition so future redesigns can replace screens, colors, typography, or layouts independently of networking and storage. Existing Material themes and visual components stay in `lib/design/`.

Phase 03 Milestone 01 makes the root route a redirect to sign-in. Android and Web startup presentation is outside the navigation stack. Registration keeps field interaction and validation in the authentication feature. The Phase 02 session and network boundaries continue to govern future live authentication.

## Phase 02 API and session foundation

- `lib/core/config/` validates the approved HTTPS origin and API prefix and owns the 10-second connection and 30-second receive defaults. `lib/core/network/` represents the 11 original operations, their headers and path/query constraints, and validates the envelope before a feature decoder receives the data. Build feature services and repositories when their approved features need them.
- A lazy Dio client uses its request interceptor to recheck destinations and apply bearer credentials only to current protected requests. Redirects and automatic retries are disabled. Normal app configuration stops every request before transport. Only isolated tests can inject an adapter. No production HTTP client, fake operational fallback, or health check is configured.
- `lib/core/errors/` maps documented API responses and Dio failures to typed, actionable failures. `lib/core/logging/` reports safe operation names, status codes, and known error codes without retaining raw server messages, bodies, tokens, or personal data.
- The OpenAPI contract and HTML manual enumerate common failures such as `403 HTTPS_REQUIRED` and `500 SERVER_ERROR` that the shorter endpoint summaries in `API.md` omit in places. The shared mapper handles those documented failures.
- `lib/core/session/` owns verification status, account identity, request generations, expiry, cancellation, a storage interface, and connectivity states. Each session change invalidates protected work from the previous generation. Serialized credential cleanup cannot overwrite a newer session. The application has no storage adapter in Phase 02. The unit tests inject an in-memory store.
- A restored token is a verification candidate only. The API has no refresh endpoint. Phase 05 adds full operational route and role guards. Session deletion is separate from future account-bound order recovery.

## Milestone 02 authentication

- Authentication widgets invoke a Riverpod controller. The controller owns the foreground operation, cancellation, failure, and notices. The authentication service uses the existing Dio API boundary for register, login, identity verification, and logout. Loading feedback is rendered by widgets.
- The stored candidate can authorize only `GET /me` until verified. The session controller owns the bearer and server role, serializes credential writes and cleanup, and invalidates obsolete work on expiry or account changes. The staff workspace builds only for a verified session with a server-assigned role. Only Android configures a credential store.
- Use Android Keystore-backed encrypted storage for the bearer and absolute expiry. Exclude plugin preferences from Android backup and device transfer. Isolated adapter tests cover the contract.
- The hosted review uses the default native Dio adapter through the existing API client only when explicitly enabled in an Android debug build with `--dart-define=KITCHENFLOW_HOSTED_AUTH_REVIEW=true`. The API boundary allows register, login, identity verification, and logout in that mode. Default, Web, profile, and release builds keep live transport disabled. The client continues to enforce the approved HTTPS destination and disables redirects and automatic retries.

Stage B projects the verified name, mobile number, and server role from the existing login or restoration result into the Order Taker Profile. Keep identity in the session's memory and mobile visibility in the mounted Profile. Opening Profile makes no verification request. The confirmation dialog delegates logout to the same controller and recovery routes. Appearance uses the root theme provider. About reads the Android package version name through a metadata-only platform channel.

## Connectivity and synchronization

Gate protected operational routes and actions on connectivity and applicable session verification. Suspend operational access and polling while offline. Keep recovery and sign-out accessible, with separate feedback for disconnected, backend unavailable, and invalid session states. Cached operational state must stay out of offline views. On recovery, verify the session as applicable, restore operational access, and refresh. Logout or account changes clear protected in-memory state, stop polling, and cancel or invalidate obsolete requests.

Coordinate polling within each applicable foreground scope at approximately three seconds, with one polling request in flight, bounded backoff, manual refresh, lifecycle suspension, and protection against obsolete results. Reconcile tracked orders using bounded detail reads and history refresh. Account for pagination, displacement, and concurrent updates. Derive dashboard counts from authoritative data and label partial counts. Establish an initial alert baseline, then use centralized visual feedback for newly detected relevant events and deduplicate them.

In Stage A the verified session carries the display name from the existing login or restoration response in memory for the personalized Home view. Name handling adds no identity request and the secure credential store still stores only the token and expiry. The dashboard reads no operational data. Future image upload, management, and retrieval require a separate documented backend contract. Keep those concerns separate from current menu payloads and lazy-load images when the retrieval contract is available.

## Order input and recovery

Keep the required table or takeaway reference as a distinct input in cart state. Put notes composition, UTF-8 validation, and reference recognition in shared order logic so create, review, staff, and chef views apply the same rules. Serialize the reference only within the existing overall `notes` field, with item notes in their existing fields. Keep original notes available when recognition fails. Exact table and takeaway formats and validation await owner approval.

Keep drafts and durable recovery records isolated by account. Persist the originating account, UUID, and final normalized request, including the composed notes, before submitting. Lock repeated taps and replay the stored request unchanged under the originating account. Treat authorized order service by another account and replay of a submission as separate permissions. Preserve secure records through logout or account changes subject to an approved retention, expiry, size, and deletion policy. Clear local credentials and operational state at sign-out. Keep API responses out of persistent cache and keep draft/recovery storage out of ordinary preferences.

## Backend boundaries

Obtain backend developer confirmation for cross-staff reads and mutations before implementing staff order access. Verify using authorized staging before acceptance. Functional operations use FoodSetu, with mocks and fixtures limited to isolated automated tests. The approved hosted Android authentication review in D29 and D30 is the current exception to the staging gate. Keep environment credentials outside source control. Authenticated Web access needs separate approval and verification of CORS, browser redirects, credential storage, and exact integer handling. Record architecture decisions in the [decision log](11_DECISION_LOG.md).
