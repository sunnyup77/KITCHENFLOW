# Functional specification

[API.md](api/API.md) and [OpenAPI](api/openapi.yaml) govern the wire schema. Send `Accept: application/json` on all requests, `Content-Type: application/json` for JSON bodies, and bearer authorization except for registration and login. Validate the `success`, `message`, `data`, and `error_code` envelope. Use integer paise, UTC timestamps, and documented ID ranges. Respect `Cache-Control: no-store` and avoid persisting API responses.

## Authentication and connectivity

Register with a trimmed name of 1–100 UTF-8 bytes, a 10-digit mobile string starting with 6–9, a password of 8–72 bytes without NUL, a supported role, and a private trimmed invitation of 1–100 bytes. Password confirmation stays local. Registration returns 201 with staff identity and issues no token. Continue to login. Login returns a token, the server-assigned user and role, and `expires_in` of 43,200 seconds. Validate a restored session with `/me`. A protected 401 clears the invalid session. A 403 alone does not trigger logout. The API has no refresh endpoint.

Logout revokes the presented token. Clear the local session on 200 or 401. When server logout cannot be confirmed, offer retry or local sign-out. Explain that server-side token revocation remains unconfirmed before local sign-out. Clear local credentials and protected in-memory state, and stop polls and obsolete requests.

Milestone 02 wires the forms to the documented operations. Authorized hosted testing includes owner-submitted registration in the Android debug authentication review. Registration success displays confirmation and returns to sign-in. Login and session restoration open the workspace for the role returned by FoodSetu. Invalid or expired credentials return to sign-in. Temporary verification failures preserve the candidate and show recovery. Milestone 03 removes the credential-free role chooser and workspace routes.

Block operational screens and actions while offline, including menu reads and management, order creation, queue and history access, and status updates. Hide previously loaded operational data. The proposed connectivity recovery view offers retry, connection feedback, and sign-out. Distinguish connectivity loss, backend unavailability, and authentication failure. Restore operational access only after connectivity and applicable session verification succeed, then refresh. Preserve secure account-bound drafts and unresolved submissions. There is no offline mutation queue.

## Menu

Staff uses `GET /menu` for all rows. Show only rows with `active: 1` in the image-based order picker. Search and filter locally. Menu editing requires confirmed backend authorization. Creation requires a trimmed name of 1–100 UTF-8 bytes and integer `price_paise` from 0 to 10,000,000. A patch supplies at least one of name, price, or integer `active` (0 or 1). Replace the edited row with the server response. Deactivate items to remove them from the picker. Historical order snapshots remain unchanged. Menu access is denied to chefs.

Stage D counts all rows from the documented unpaginated response before applying local filters. Distinct IDs remain distinct even when names and prices match. Confirm activation and deactivation and explain that inactive items cannot be selected for new orders. A timed-out or otherwise uncertain change requires refreshing and checking the current menu before submitting again. Never automatically resend a menu mutation.

Menu supports a switchable image grid and list. Menu, New Order, Cart, and order details can use the same branded image component. The dedicated module will handle JPEG and PNG upload, replacement, individual deletion, and cover selection through separately documented upload, management, and retrieval APIs. Limit each item to 10 images including the cover and each file to 5 MB, with the byte definition pending. Retrieval returns unauthenticated URLs for ready-to-use cover and thumbnail images. The thumbnail creation and delivery mechanism is pending and the backend will not generate them automatically. Use lazy retrieval once authorized. Cropping, rotation, filters, and photo editing are outside scope. Current menu payloads retain their documented fields.

## Order creation and table identification

Select active items, 1–50 item objects per order, quantities of 1–99, and item notes of at most 250 UTF-8 bytes after trimming. Review the estimated total before sending. The order cap is 100,000,000 paise and the server total is authoritative. Handling repeated menu item IDs with separate notes requires backend confirmation.

Require a table or takeaway reference separately from overall instructions in order creation and review. Serialize both into the existing overall `notes` string. This table example illustrates the concept. Exact table and takeaway syntax and validation rules await owner approval. The API continues to treat overall notes as optional free text.

```text
Table: 4
Medium spicy, no onion.
```

Preserve the staff member’s overall notes and leave per-item notes in the corresponding item objects. Validate the final combined overall notes against the 500 UTF-8 byte limit after trimming, including the table label, value, and separator. Send only documented fields. Persist the final notes string within the exact submitted payload and reuse it unchanged on recovery.

Prominently display recognizable table identification on relevant staff and chef cards and details. Where a table identifier is absent, ambiguous, or unrecognizable, show the order and its notes normally without inventing an identifier. FoodSetu stores this as free text. There is no structured table identifier, guaranteed table format on existing orders, table entity, or server-side table filter. Different clients can write free text that resembles a table label.

## Submission and duplicate prevention

Before sending, generate a hyphenated `client_order_id` UUID and securely persist it with the originating account and exact normalized request. Lock duplicate submission taps. A 201 creates a new order. A 200 for the identical account, UUID, and normalized payload returns the existing order and its current status. If the result is uncertain, recover with the original UUID, exact payload, and originating account. Keep the pending record and cart through uncertainty. Clear the submitted cart after a confirmed outcome. A conflict caused by changed data or account requires investigation. An unresolved submission must not get a replacement UUID.

A staff member can serve another staff member’s order through authorized reads and status updates, while submission replay remains tied to its originating account. Shared visibility, table identification, and prompt synchronization support staff coordination. Independent orders with identical food or table identification may be legitimate. Submit them with their own UUIDs and avoid automatic content-based rejection.

## Shared staff access and order state machine

The approved product intends restaurant-wide active orders, details, and history for authenticated order takers, including orders entered by another order taker. The intended cross-staff actions are cancellation of any `NEW` order with a nonblank reason and completion of any `READY` order, both with the current revision. Confirm actual read and mutation authorization with the backend developer before implementing staff order access and verify it in authorized staging before acceptance. Apply server denials and keep the same transition rules. Submitted-order editing and deletion are excluded.

| Role | From | To |
|---|---|---|
| CHEF | NEW | PREPARING |
| CHEF | NEW | REJECTED |
| CHEF | PREPARING | READY |
| ORDER_TAKER | NEW | CANCELLED |
| ORDER_TAKER | READY | COMPLETED |

Ask the order taker to confirm completion before submitting the READY-to-COMPLETED request with the current revision.

A new order starts at revision 1. Status updates carry the current revision and an optional note of up to 250 UTF-8 bytes. Rejection and cancellation require a nonblank reason. Successful transitions increment the revision. Terminal states have no transitions. On `409 STALE_REVISION` or an uncertain status update, refetch the order and show its current state before offering another action. Chef list, detail, and mutation responses omit `client_order_id`, `created_by`, `total_paise`, and item `price_paise`. Use separate typed projections.

## Lists, synchronization, and visual alerts

`GET /orders` accepts `ACTIVE` by default (`NEW`, `PREPARING`, `READY`), `ALL`, or an exact status. Pages run from 1–100,000 with up to 50 orders each, newest ID first, and `has_more`. Use terminal status filters for history. Show accurate dashboard counts when available and explicitly label partial counts.

Poll approximately every three seconds in the relevant foreground view, with at most one polling request in flight per applicable scope. Use bounded backoff, allow manual refresh, pause outside the scope, when backgrounded, or at logout, and refresh after connectivity restoration and applicable session verification. Cancel or ignore obsolete responses. Reconcile tracked orders through bounded detail requests and applicable history refresh. Absence from an `ACTIVE` page may reflect pagination, displacement, or concurrent changes. Use confirmed status for terminal events.

Treat initial synchronization as the alert baseline. Surface only newly detected relevant events after it, such as incoming, ready, rejected, or cancelled orders where applicable. Deduplicate alerts and use visual foreground feedback. Alert sound, vibration, background push, and server real-time capabilities are outside scope.

## Errors

Map HTTP status and API code in context. Handle 400 `INVALID_JSON`, 401 `UNAUTHENTICATED`, 403 `FORBIDDEN`, `TRANSITION_FORBIDDEN`, or `HTTPS_REQUIRED`, 404 `NOT_FOUND`, 409 `CONFLICT` or `STALE_REVISION`, 413 `PAYLOAD_TOO_LARGE` (65,536-byte limit), 422 `VALIDATION_ERROR`, 429 `RATE_LIMITED` (login and registration share 12 attempts per IP per minute), and 500 `SERVER_ERROR`. Honor retry guidance when provided. Refetch before resolving uncertain status updates and use the documented UUID replay path for unresolved order creation.
