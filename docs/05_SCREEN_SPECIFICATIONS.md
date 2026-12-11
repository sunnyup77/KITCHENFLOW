# Screen specifications

Route guards apply to direct navigation and back-stack restoration. Operational views require connectivity and applicable session verification. When offline, route to recovery and withhold previously loaded operational data. Use accessible labels and applicable loading, refreshing, empty, unauthorized, error, and retry states. Where operational access remains available during a refresh failure, clearly mark stale data. Lock repeated submission taps and preserve account-specific drafts through recoverable interruptions.

| ID | Screen | Content and interaction |
|---|---|---|
| COM-01 | Splash | Approved logo and session verification. Route by server-assigned role, to login, or to recovery. |
| COM-02 | Login | Mobile, password visibility, validation, sign-in, and register link. Role comes from the server. |
| COM-03 | Register | Name, mobile, password and confirmation, role, and invitation. Return to login on success. |
| COM-04 | Profile | Read-only name, mobile, and role. Logout, with local sign-out available when revocation cannot be confirmed. |
| COM-05 | Settings | Approved light and dark theme support, about, and privacy. |
| COM-06 | Session expired | Explain expiration, clear the protected stack, and offer reauthentication. |
| COM-07 | Connectivity recovery | Proposed view with retry, connection feedback, and sign-out access. Distinguish connectivity loss, backend unavailability, and authentication failure. Restore access after connectivity and applicable session checks succeed. |
| STF-01 | Home | Full operational dashboard with staff name, workload counts, ready-order cards with recognizable table identification, and create-order action. Explicitly label partial counts. |
| STF-02 | Create | Search the active text-based menu, show price, adjust quantity, add item notes, and enter table identification in its own input. |
| STF-03 | Cart and review | Edit or remove lines, review or edit the separate table identifier, enter overall instructions, and show the estimate. Validate the combined overall notes before Send to Kitchen. Identifier format, validation, and requiredness await approval. |
| STF-04 | Confirmation | Server order ID, total, current status, and links to details or a new order. An idempotent recovery may return an order that has already advanced. |
| STF-05 | Active orders | Intended restaurant-wide active list after backend authorization is confirmed. Filter NEW/PREPARING/READY, refresh, paginate, and show table identification prominently when recognizable. |
| STF-06 | Details | Prominent recognizable table identification, items, notes, totals, status, and time. Cancel NEW with a reason or complete READY, including eligible orders created by another order taker once backend authorization is verified. Submit the current revision. |
| STF-07 | History | Intended restaurant-wide terminal history after authorization is confirmed. Show filters, relevant table identifiers, details, and reasons. |
| STF-08 | Menu | Search all/active/inactive entries, edit or toggle availability, and add items. |
| STF-09 | Add item | Name, rupee input converted exactly to paise, and submit. |
| STF-10 | Edit item | Existing fields, validation, save, and deactivation/reactivation. |
| CHF-01 | Kitchen home | Workload, incoming cards, sync status, and prominent recognizable table identification. |
| CHF-02 | Queue | Active filters, readable quantities and notes, prominent recognizable table identification, and start/ready actions. |
| CHF-03 | Details | Table identification when recognizable, order ID, status, time, items, and notes. Financial fields, creator ID, and client UUID are excluded. |
| CHF-04 | Reject | Require a reason, confirm the action, and reload current status on a revision conflict. |
| CHF-05 | History | Terminal orders, relevant table identifiers, and reasons. Use the chef projection. |

Use Home/Orders/Menu/Profile for staff navigation and Kitchen/History/Profile for chefs. Use tabs, dialogs, and sheets where appropriate. Preserve the cart during navigation and confirm discard. Adapt the chef interface for mobile and tablets, considering a navigation rail or multi-column queue on wide screens.

Render ordinary order information and preserve notes for legacy orders with missing or unrecognizable table identification. Present newly detected relevant alerts visually after initial synchronization. The [functional specification](03_FUNCTIONAL_SPECIFICATION.md) defines polling, terminal reconciliation, and authorization gates.
