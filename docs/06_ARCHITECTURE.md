# Architecture

The approved stack is Flutter, Dart, Material 3, Riverpod, Dio, go_router, and platform secure storage. Phase 02 resolves `flutter_riverpod` 3.5.0, `dio` 5.11.1, and `go_router` 18.2.0 alongside `material_ui` 1.13.0. Native encrypted storage and its Android backup policy belong to Phase 04. Review compatibility before adding dependencies.

## Shared services and feature state

Use feature-first layers from UI to notifier/provider, repository, feature API service, shared API client, and backend. Centralize configuration, endpoints, route guards, auth interception, storage, typed errors, theme, notification feedback, and sanitized logging. Attach tokens only to approved hosts. Widgets render typed state and invoke defined actions. Use one session owner and one source of order state per authenticated account, with separate staff and chef projections. In-session order state for staff can represent orders across creators only within verified backend authorization. Use immutable state, selective subscriptions, request cancellation, session-generation guards, revision checks, and lifecycle disposal.

Phase 02 keeps the root provider scope, preview routing, and preview state in `lib/app/`. The router owns the existing five preview routes and recovery for unknown routes or a missing demo role. Separate providers own theme mode and the in-memory demo role. Form input, focus, password visibility, and workspace tabs stay local. Keep navigation and state wiring separate from visual composition so future redesigns can replace screens, colors, typography, or layouts independently of networking and storage. Existing Material themes and visual components stay in `lib/design/`.

## Phase 02 API and session foundation

- `lib/core/config/` validates the approved HTTPS origin and API prefix and owns the 10-second connection and 30-second receive defaults. `lib/core/network/` represents the 11 original operations, their headers and path/query constraints, and validates the envelope before a feature decoder receives the data. Build feature services and repositories when their approved features need them.
- A lazy Dio client uses its request interceptor to recheck destinations and apply bearer credentials only to current protected requests. Redirects and automatic retries are disabled. Normal app configuration stops every request before transport. Only isolated tests can inject an adapter. No production HTTP client, fake operational fallback, or health check is configured.
- `lib/core/errors/` maps documented API responses and Dio failures to typed, actionable failures. `lib/core/logging/` reports safe operation names, status codes, and known error codes without retaining raw server messages, bodies, tokens, or personal data.
- The OpenAPI contract and HTML manual enumerate common failures such as `403 HTTPS_REQUIRED` and `500 SERVER_ERROR` that the shorter endpoint summaries in `API.md` omit in places. The shared mapper handles those documented failures.
- `lib/core/session/` owns verification status, account identity, request generations, expiry, cancellation, a storage interface, and connectivity states. Each session change invalidates protected work from the previous generation. Serialized credential cleanup cannot overwrite a newer session. The application has no storage adapter in Phase 02. The unit tests inject an in-memory store.
- A restored token is a verification candidate only. In Phase 04, design the narrow verification path for `/me` before granting access to ordinary protected requests. The API has no refresh endpoint. Phase 05 adds full operational route and role guards. Session deletion is separate from future account-bound order recovery.

## Connectivity and synchronization

Gate protected operational routes and actions on connectivity and applicable session verification. Suspend operational access and polling while offline. Keep recovery and sign-out accessible, with separate feedback for disconnected, backend unavailable, and invalid session states. Cached operational state must stay out of offline views. On recovery, verify the session as applicable, restore operational access, and refresh. Logout or account changes clear protected in-memory state, stop polling, and cancel or invalidate obsolete requests.

Coordinate polling within each applicable foreground scope at approximately three seconds, with one polling request in flight, bounded backoff, manual refresh, lifecycle suspension, and protection against obsolete results. Reconcile tracked orders using bounded detail reads and history refresh. Account for pagination, displacement, and concurrent updates. Derive dashboard counts from authoritative data and label partial counts. Establish an initial alert baseline, then use centralized visual feedback for newly detected relevant events and deduplicate them.

## Order input and recovery

Keep table identification as a distinct input in the cart state. Put notes composition, UTF-8 validation, and table recognition in shared order logic so create, review, staff, and chef views apply the same rules. Serialize table identification only within the existing overall `notes` field, with item notes in their existing fields. Keep original notes available when recognition fails. The exact table representation and validation await owner approval.

Keep drafts and durable recovery records isolated by account. Persist the originating account, UUID, and final normalized request, including the composed notes, before submitting. Lock repeated taps and replay the stored request unchanged under the originating account. Treat authorized order service by another account and replay of a submission as separate permissions. Preserve secure records through logout or account changes subject to an approved retention, expiry, size, and deletion policy. Clear local credentials and operational state at sign-out. Keep API responses out of persistent cache and keep draft/recovery storage out of ordinary preferences.

## Backend boundaries

Obtain backend developer confirmation for cross-staff reads and mutations before implementing staff order access. Verify using authorized staging before acceptance. Functional operations use FoodSetu, with mocks and fixtures limited to isolated automated tests. Keep live transport disabled until staging is authorized and keep environment credentials outside source control. Authenticated Web access needs separate approval and verification of CORS, browser redirects, credential storage, and exact integer handling. Record architecture decisions in the [decision log](11_DECISION_LOG.md).
