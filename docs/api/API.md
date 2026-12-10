# FoodSetu Lite API v1

| Environment | Base URL |
|---|---|
| Local | `http://127.0.0.1:8000/api/v1` |
| Android LAN testing | `http://<PC-private-IPv4>:8000/api/v1` |
| Hostinger | `https://foodsetu-api.shinraisystems.com/api/v1` |

Send `Accept: application/json` on all requests, `Content-Type: application/json` on requests with a JSON body and `Authorization: Bearer <token>` on all routes except register and login. Prices are integer paise. Timestamps are UTC ISO 8601. Resource IDs are positive integers. Responses specify `Cache-Control: no-store`.

All success responses use the following envelope. The endpoint sections show the contents of `data` for each success status.

```json
{"success":true,"message":"Current staff","data":{"id":1,"name":"Demo Staff","mobile":"9000000001","role":"ORDER_TAKER"},"error_code":null}
```

All errors use this shape:

```json
{"success":false,"message":"Order changed; reload before retry","data":null,"error_code":"STALE_REVISION"}
```

| HTTP | Error code | Meaning |
|---|---|---|
| 400 | `INVALID_JSON` | A route expecting a body received malformed JSON. |
| 401 | `UNAUTHENTICATED` | Incorrect credentials or missing, expired or revoked bearer token. |
| 403 | `FORBIDDEN`, `TRANSITION_FORBIDDEN`, `HTTPS_REQUIRED` | Invitation, role, transition or HTTPS check failed. |
| 404 | `NOT_FOUND` | Unknown route or resource ID. |
| 409 | `CONFLICT`, `STALE_REVISION` | Duplicate mobile, changed order payload for an existing UUID or outdated order revision. |
| 413 | `PAYLOAD_TOO_LARGE` | Body exceeds 65,536 bytes. |
| 422 | `VALIDATION_ERROR` | Input failed validation. |
| 429 | `RATE_LIMITED` | More than 12 login/registration attempts from the same IP within the minute. |
| 500 | `SERVER_ERROR` | Server or database error. |

## 1. Register staff

**POST `/register`** with JSON headers. Available to either staff role with its private invitation. Body fields are required. Supply a trimmed name of 1–100 bytes, a 10-digit Indian mobile string beginning with 6–9, a password of 8–72 bytes without NUL, role `ORDER_TAKER` or `CHEF`, and the matching invitation code of up to 100 bytes.

```json
{"name":"Demo Staff","mobile":"9000000001","password":"ExampleOnly123!","role":"ORDER_TAKER","invite_code":"<private role code>"}
```

**201** data:

```json
{"id":1,"name":"Demo Staff","mobile":"9000000001","role":"ORDER_TAKER"}
```

Errors include 400, 403 for a mismatched invitation, 409 for duplicate mobile, 413, 422 and 429. Use login to obtain a token.

## 2. Log in

**POST `/login`** with JSON headers. Available to registered staff of either role. The required mobile and password follow the register rules.

```json
{"mobile":"9000000001","password":"ExampleOnly123!"}
```

**200** data:

```json
{"token":"<64 lowercase hex characters>","expires_in":43200,"user":{"id":1,"name":"Demo Staff","mobile":"9000000001","role":"ORDER_TAKER","created_at":"2026-12-09T00:00:00Z"}}
```

Errors include 400, 401 for valid-format but incorrect credentials, 413, 422 and 429. Store the token using Android secure storage, open the role's screen and send the bearer token on subsequent calls.

## 3. Log out

**POST `/logout`** with the bearer header for either role. No path parameters or JSON body. **200** data is `null`. A missing or invalid token returns 401. Remove the local session after successful logout or a 401.

## 4. Get current staff member

**GET `/me`** with the bearer header for either role. No parameters or JSON body. **200** data:

```json
{"id":1,"name":"Demo Staff","mobile":"9000000001","role":"ORDER_TAKER"}
```

A missing or invalid token returns 401. Call this to restore the signed-in screen after app startup.

## 5. List menu

**GET `/menu`** with the order taker's bearer header. No parameters or JSON body. **200** data:

```json
[{"id":1,"name":"Vadapav","price_paise":2500,"active":1,"created_at":"2026-12-09T00:00:00Z"}]
```

Errors include 401 and 403 for chefs. Use the full menu on the management screen. Show only `active=1` entries in the cart picker.

## 6. Add menu item

**POST `/menu`** with JSON and the order taker's bearer header. Required `name` is 1–100 bytes after trimming. Required `price_paise` is a JSON integer from 0 to 10,000,000.

```json
{"name":"Sandwich","price_paise":6000}
```

**201** data:

```json
{"id":5,"name":"Sandwich","price_paise":6000,"active":1,"created_at":"2026-12-09T00:00:00Z"}
```

Errors include 400, 401, 403, 413 and 422. Use the returned ID for edits or order lines.

## 7. Edit menu item

**PATCH `/menu/{id}`** with JSON and the order taker's bearer header. Supply the positive menu ID in the path and at least one of `name`, `price_paise` or `active`. The first two follow the add rules. Set `active` to integer 0 or 1.

```json
{"price_paise":6500,"active":1}
```

**200** data:

```json
{"id":5,"name":"Sandwich","price_paise":6500,"active":1,"created_at":"2026-12-09T00:00:00Z"}
```

Errors include 400, 401, 403, 404 for an unknown ID, 413 and 422. Replace the editable menu row with the returned record. Existing orders retain their item snapshots.

## 8. Place order

**POST `/orders`** with JSON and the order taker's bearer header. Supply a UUID in `client_order_id` and 1–50 item objects in the JSON `items` array. Each item takes a positive integer `menu_item_id`, integer `quantity` from 1 to 99 and optional string `notes` up to 250 bytes. Optional order `notes` allows up to 500 bytes. The menu item must be active and the calculated order total cannot exceed 100,000,000 paise.

```json
{"client_order_id":"8c0f2084-a087-4d57-a1db-e145c82e1d7b","items":[{"menu_item_id":1,"quantity":2,"notes":"Less spicy"},{"menu_item_id":3,"quantity":1}],"notes":"Takeaway"}
```

**201** data for a newly placed order:

```json
{"id":1,"client_order_id":"8c0f2084-a087-4d57-a1db-e145c82e1d7b","created_by":1,"status":"NEW","total_paise":6000,"notes":"Takeaway","revision":1,"created_at":"2026-12-09T00:00:00Z","updated_at":"2026-12-09T00:00:00Z","status_note":"","items":[{"menu_item_id":1,"name":"Vadapav","price_paise":2500,"quantity":2,"notes":"Less spicy"},{"menu_item_id":3,"name":"Tea","price_paise":1000,"quantity":1,"notes":""}]}
```

**200** returns the existing order and its current status when the same staff member submits the same UUID and normalized payload again. Errors include 400, 401, 403, 409 for UUID reuse with different order data or staff, 413 and 422 for invalid fields or unavailable items. Keep the UUID and payload through a network failure and reuse them on retry. Use the server-calculated total in the UI.

## 9. List orders

**GET `/orders?status=ACTIVE&page=1`** with either role's bearer header. No JSON body. Optional `status` accepts `ACTIVE` (default), `ALL` or any exact uppercase order status. `ACTIVE` includes NEW, PREPARING and READY. Optional `page` defaults to 1 and accepts 1–100,000. Results list newest IDs first, up to 50 per page.

**200** data for a chef:

```json
{"orders":[{"id":1,"status":"NEW","notes":"Takeaway","revision":1,"created_at":"2026-12-09T00:00:00Z","updated_at":"2026-12-09T00:00:00Z","status_note":"","items":[{"menu_item_id":1,"name":"Vadapav","quantity":2,"notes":"Less spicy"}]}],"page":1,"has_more":false}
```

Order takers receive the order fields from endpoint 8. Chef list, detail and status responses omit `client_order_id`, `created_by`, `total_paise` and item prices. Errors include 401 and 422 for invalid filters. Poll roughly every three seconds with one in-flight request while visible, follow additional pages when needed and back off on network errors. Use `ALL` or the exact status for rejected or cancelled history.

## 10. Get order details

**GET `/orders/{id}`** with either role's bearer header. Supply a positive order ID and no JSON body. **200** data for a chef:

```json
{"id":1,"status":"NEW","notes":"Takeaway","revision":1,"created_at":"2026-12-09T00:00:00Z","updated_at":"2026-12-09T00:00:00Z","status_note":"","items":[{"menu_item_id":1,"name":"Vadapav","quantity":2,"notes":"Less spicy"}]}
```

Order takers receive the fields from endpoint 8. Errors include 401 and 404. Use this on the order detail screen and to reload an order after a revision conflict.

## 11. Update order status

**PATCH `/orders/{id}/status`** with JSON and either role's bearer header. Supply a positive order ID, destination `status` and the current integer `revision` of at least 1. An optional string `note` is limited to 250 bytes and must contain a reason for REJECTED or CANCELLED.

| Role | From | To |
|---|---|---|
| CHEF | NEW | PREPARING or REJECTED |
| CHEF | PREPARING | READY |
| ORDER_TAKER | NEW | CANCELLED |
| ORDER_TAKER | READY | COMPLETED |

```json
{"status":"PREPARING","revision":1}
```

**200** data for the chef:

```json
{"id":1,"status":"PREPARING","notes":"Takeaway","revision":2,"created_at":"2026-12-09T00:00:00Z","updated_at":"2026-12-09T00:00:05Z","status_note":"","items":[{"menu_item_id":1,"name":"Vadapav","quantity":2,"notes":"Less spicy"}]}
```

Errors include 400, 401, 403 for forbidden transitions, 404, 409 for stale revision, 413 and 422 for invalid fields or missing reason. Show only role-appropriate actions. Use the returned revision after success. On a 409, reload and present the new state before offering another action.
