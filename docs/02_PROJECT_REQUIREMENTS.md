# Product requirements

KitchenFlow is an internal restaurant order-taking and kitchen management app backed by the existing one-shop FoodSetu REST API. The approved name, K/fork logo, and tagline “Smart Orders. Smooth Kitchens.” define the brand. Multiple order takers and chefs can work simultaneously. The text-based menu represents food sold by the restaurant, including starters, soups, gravies, dal, rice, breads, beverages, and other dishes.

## Development prototype

The owner approved a Flutter Web prototype for early design feedback and then verified native Android. Android is the primary production target. Web remains supported for development previews and design verification.

Functional registration, sign-in, staff identity and profile, menu management, dashboard totals, order creation and management, kitchen workflows, history, and logout will use FoodSetu. Dashboard counts must come from documented server data and identify incomplete counts. The existing role demo remains an isolated, explicitly identified development preview until the real flows replace it. Keep fictional credentials, substitute API responses, and business fixtures in isolated automated tests. Live integration requires authorized staging and separate approval for live mutations.

Prototype checks cover interaction and design feedback. Android readiness, integration, security, and release acceptance remain governed by the [production roadmap](07_DEVELOPMENT_ROADMAP.md) and the [Master Prompt](01_MASTER_PROMPT.md).

Phase 03 Milestone 02 brings registration, sign-in, session verification, sign-out, and Android encrypted credential storage forward from Phase 04. Authentication uses documented FoodSetu operations. Automated tests use isolated adapters, and the owner approved manual Android authentication review against the hosted service, including owner-submitted registration. The credential-free role preview stays separate from staff sign-in. Authenticated Web access requires separate approval.

## Approved product requirements

- Android is the first native production target. Use English with localization-ready architecture and support light and dark themes. Support responsive layouts, including mobile and tablet chef workflows.
- Order takers manage the menu, create orders with individual item notes and overall notes, preserve account-specific cart drafts, and use a full operational dashboard. Show accurate counts when available and explicitly label partial counts.
- The intended product behavior is restaurant-wide access for authenticated `ORDER_TAKER` users. They should be able to view active orders, details, and history across staff accounts, cancel any `NEW` order with a valid reason and current revision, complete any `READY` order with its current revision, and continue serving orders started by another staff member. Confirm actual authorization with the backend developer before implementing staff order access and verify it in authorized staging before acceptance.
- Chefs receive orders, see quantities and notes, start or reject `NEW` orders with a reason required for rejection, and mark `PREPARING` orders `READY`. Chef views exclude prices, totals, creator IDs, and client order UUIDs.
- Both roles register with their role invitation, sign in, restore sessions, view profile and order history, and sign out. The backend remains authoritative for roles and actions.
- Provide a separate table-number input in order creation and review, and show recognizable table identification prominently on relevant staff and chef cards and details. Use the existing overall `notes` string, preserve the staff member’s overall and individual item notes, and handle older orders without a recognizable table identifier. Exact identifier format, validation rules, and requiredness are pending owner approval.
- Provide deduplicated visual foreground alerts for relevant changes after initial synchronization. Notification sound, vibration, and background push are out of scope.

## Nonfunctional requirements

Follow the [Master Prompt](01_MASTER_PROMPT.md) for HTTPS, secure session storage, contrast, scalable text, 48 dp touch targets, typed state, and efficient rendering. Use approximately three-second foreground polling with one polling request in flight per applicable scope, bounded backoff, and lifecycle controls. Aim for 60 FPS, cold start under three seconds, and Android download under 20 MB. Measure on representative devices.

Operational screens and actions require a connection and applicable session verification. Block access to stale operational views while offline. Preserve secure account-bound drafts and unresolved submissions and offer a connectivity recovery view with retry, connection feedback, and sign-out. Exact retention, expiry, storage limits, and deletion policy require owner approval.

Prevent technical duplicates through submission locking, a persistent account-bound client order UUID, and recovery using the same UUID and exact normalized payload. Reduce human mistakes through shared visibility, table identification, timely synchronization, and staff coordination. Multiple legitimate orders can share a table and identical dishes. Matching items or a table identifier must never cause automatic rejection.

## Exclusions

Payment, billing/GST, dedicated table management, reservations, occupancy tracking, table-wise billing, inventory, admin, multiple branches, customer-facing delivery, photos/categories, QR, printers, OTP/reset, push or WebSockets, offline operations or mutation queues, submitted-order editing or deletion, menu deletion, and unsupported backend additions are outside scope. Completion records that service finished.
