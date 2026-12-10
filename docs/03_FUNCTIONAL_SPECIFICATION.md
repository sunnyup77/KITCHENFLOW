# Functional specification
API.md and OpenAPI govern exact schemas. All calls Accept JSON; JSON body Content-Type; bearer except register/login. Success envelope success/message/data/error_code; validate types. Prices integer paise; UTC timestamps; positive IDs. Respect no-store: no persistent response caching by default.
## Authentication
Register name 1–100 UTF-8 bytes trimmed, mobile string 10 digits starting 6–9, password 8–72 bytes no NUL, role ORDER_TAKER/CHEF, private invitation 1–100 bytes trimmed. Confirm password local only. Register 201 then login; no token on registration. Login returns token, user, expires_in 43200; role from server. Startup validate /me; 401 clears session, network failure offers retry, 403 not automatic logout. Logout revokes presented token; clear on 200/401. On network failure offer retry; any local-only signout must warn server revocation unconfirmed. No refresh endpoint.
## Menu
Staff GET /menu all rows; active=1 picker only. POST name 1–100 bytes trimmed, price_paise integer 0–10000000; PATCH at least one name/price/active (0 or 1). Replace with returned row. No delete; deactivate. Historical snapshots unchanged. Search/filter locally. Chef forbidden.
## Orders
Staff selects active items, quantities 1–99, 1–50 item objects, item notes <=250 bytes, overall notes <=500 bytes after trim. Estimated total integer paise <=100000000; server total authoritative. Review before send. Generate hyphenated UUID client_order_id and persist exact normalized request/account before submit; lock duplicate taps. 201 new or 200 identical retry both success; uncertain result retry same UUID/body/account, never create new UUID blindly. 409 changed payload/account conflict requires investigation; do not overwrite. Clear cart only on confirmed outcome. Protect pending record and isolate by account; logout recovery policy requires approval.
## Order state machine
| Role | From | To |
|---|---|---|
| CHEF | NEW | PREPARING |
| CHEF | NEW | REJECTED |
| CHEF | PREPARING | READY |
| ORDER_TAKER | NEW | CANCELLED |
| ORDER_TAKER | READY | COMPLETED |
New order revision 1. PATCH status with current revision and optional note <=250 bytes; nonblank reason mandatory for cancellation/rejection. Terminal states no transitions. On stale revision 409 reload detail and show actual status; never blind retry. On uncertain status update refetch before action. Chef response omits client_order_id, created_by, total_paise, item price_paise; separate typed projections.
## Lists and sync
GET /orders status ACTIVE default (NEW/PREPARING/READY), ALL or exact status; page 1–100000, up to 50 per page, newest ID first, has_more. Both roles view details/history; terminal filters for history. Dashboard counts must be complete or clearly partial. Poll ~3s visible only, one in flight, backoff on failures, pause background/logout, manual refresh, discard stale responses, deduplicate alerts. In-app alerts for new/ready/rejected/cancelled as relevant; no background push claim. Retain in-memory stale data with warning, disable unsafe actions offline, preserve drafts. On reconnect refresh. Do not infer payment or table fields.
## Errors
400 INVALID_JSON; 401 UNAUTHENTICATED; 403 FORBIDDEN/TRANSITION_FORBIDDEN/HTTPS_REQUIRED; 404 NOT_FOUND; 409 CONFLICT/STALE_REVISION; 413 PAYLOAD_TOO_LARGE (65536 bytes); 422 VALIDATION_ERROR; 429 RATE_LIMITED (login/register shared 12/IP/min); 500 SERVER_ERROR. Map code and context to safe actionable messages. Honor retry delay, no blind mutation retries.
