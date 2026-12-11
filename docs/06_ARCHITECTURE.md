# Architecture

The approved stack is Flutter, Dart, Material 3, Riverpod, Dio, go_router, and platform secure storage. Evaluate exact compatible versions during Phase 01. Consider `flutter_secure_storage` for platform secure storage, ordinary preferences only for non-sensitive settings, and a UUID dependency only if justified. Review compatibility before adding any dependency.

## Shared services and feature state

Use feature-first layers from UI to notifier/provider, repository, feature API service, shared API client, and backend. Centralize configuration, endpoints, route guards, auth interception, storage, typed errors, theme, notification feedback, and sanitized logging. Attach tokens only to approved hosts. Widgets render typed state and invoke defined actions. Use one session owner and one source of order state per authenticated account, with separate staff and chef projections. In-session order state for staff can represent orders across creators only within verified backend authorization. Use immutable state, selective subscriptions, request cancellation, session-generation guards, revision checks, and lifecycle disposal.

The proposed structure remains `lib/app/router`, core config, network, auth, storage, errors, theme and notifications, shared widgets and validators, and feature modules for authentication, staff, menu, orders, kitchen, and profile as needed. Use `test/` and `integration_test/` when development is authorized. Keep project docs outside app bundles.

## Connectivity and synchronization

Gate protected operational routes and actions on connectivity and applicable session verification. Suspend operational access and polling while offline. Keep recovery and sign-out accessible, with separate feedback for disconnected, backend unavailable, and invalid session states. Cached operational state must stay out of offline views. On recovery, verify the session as applicable, restore operational access, and refresh. Logout or account changes clear protected in-memory state, stop polling, and cancel or invalidate obsolete requests.

Coordinate polling within each applicable foreground scope at approximately three seconds, with one polling request in flight, bounded backoff, manual refresh, lifecycle suspension, and protection against obsolete results. Reconcile tracked orders using bounded detail reads and history refresh. Account for pagination, displacement, and concurrent updates. Derive dashboard counts from authoritative data and label partial counts. Establish an initial alert baseline, then use centralized visual feedback for newly detected relevant events and deduplicate them.

## Order input and recovery

Keep table identification as a distinct input in the cart state. Put notes composition, UTF-8 validation, and table recognition in shared order logic so create, review, staff, and chef views apply the same rules. Serialize table identification only within the existing overall `notes` field, with item notes in their existing fields. Keep original notes available when recognition fails. The exact table representation and validation await owner approval.

Keep drafts and durable recovery records isolated by account. Persist the originating account, UUID, and final normalized request, including the composed notes, before submitting. Lock repeated taps and replay the stored request unchanged under the originating account. Treat authorized order service by another account and replay of a submission as separate permissions. Preserve secure records through logout or account changes subject to an approved retention, expiry, size, and deletion policy. Clear local credentials and operational state at sign-out. Keep API responses out of persistent cache and keep draft/recovery storage out of ordinary preferences.

## Backend boundaries

Obtain backend developer confirmation for cross-staff reads and mutations before implementing staff order access. Verify using authorized staging before acceptance. Use mocks and local fixtures for development and automated tests until staging is authorized. Keep environment credentials outside source control and require HTTPS in release. Record architecture decisions in the [decision log](11_DECISION_LOG.md).
