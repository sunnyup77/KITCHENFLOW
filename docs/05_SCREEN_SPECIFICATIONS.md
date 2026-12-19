# Screen specifications

Route guards apply to direct navigation and back-stack restoration. Operational views require connectivity and applicable session verification. When offline, route to recovery and withhold previously loaded operational data. Use accessible labels and applicable loading, refreshing, empty, unauthorized, error, and retry states. Where operational access remains available during a refresh failure, clearly mark stale data. Lock repeated submission taps and preserve account-specific drafts through recoverable interruptions.

## Phase 03 Milestone 01 preview

- Startup resolves automatically to sign-in. Web shows the approved brand while Flutter loads and hands off at the first rendered frame. Android uses its native launch icon and a short Flutter name and tagline handoff on a matching surface. Reduced motion skips the handoff animation. Startup adds no entry to the Back stack. Browser refresh and direct preview routes retain their route behavior.
- Registration starts neutral with no role selected. Editing and leaving an invalid field reveals its message. Changing the role alone leaves unrelated fields neutral. Create account becomes available when every local rule passes and disables again if an input becomes invalid.
- Registration validates the trimmed name and invite at 1–100 UTF-8 bytes, an exact ten-digit mobile number starting with 6–9, and an untrimmed 8–72 UTF-8-byte password without NUL. Password confirmation stays local. The invitation rules check shape only. FoodSetu determines whether an invitation is authorized when live registration is implemented.
- At the Milestone 01 checkpoint the authentication screens retained development-only preview access. The next section records the authentication changes brought forward from Phase 04.

## Phase 03 Milestone 02

- Show the approved logo, welcome text, two-tone wordmark, and tagline during startup. On Android, preserve the logo position and size as the matching Flutter surface takes over. The approved Flutter presentation targets 2,250 ms when verification finishes within 2,000 ms. Startup work runs concurrently and Pulse appears during genuine pending work. Use a light or dark surface and a shorter static presentation for reduced motion. Route to the server-assigned workspace after verification, sign-in when signed out or expired, and recovery when a stored candidate cannot be verified.
- Keep the approved registration form and interaction-based validation. Registration success returns to sign-in with confirmation. Sign-in uses the verified server role. While an authentication request is pending, show KitchenFlow Pulse and lock repeated submission.
- On unsuccessful server logout or session verification, explain the limitation before offering local sign-out. Clear credentials and protected state on successful cleanup. The approved hosted authentication review uses an opt-in Android debug build. Create account is enabled when the locally validated fields and explicit role are complete, and it is disabled while a submission is pending. Authenticated Web access remains gated.

## Phase 03 Milestone 03

- Sign in is the primary action and Create account is the secondary action. The former demo links display the unavailable-page recovery when signed out.

## Phase 03 Milestone 04 Stage A

- Order Taker Home shows the full locale-formatted device date, first-name greeting from the verified session, and compact server role. Capitalize the first grapheme of the greeting name and preserve the original account name. Use a generic welcome when there is no usable display name. The branded header keeps theme switching. Logout remains in Profile.
- Dashboard shows New Order, New orders, Preparing orders, Ready orders, and Total active orders. While operational transport is disabled, explain that the order service is unavailable, disable New Order, and show an em dash for each count. When order creation is operational, make the whole New Order card a single interactive target.
- Home, Orders, Menu, and Profile remain the only Order Taker destinations. Use bottom navigation on narrow screens and the rail on wide screens. Orders and Menu remain placeholders in Stage A, and the Chef workspace retains its existing design.

## Phase 03 Milestone 04 Stage B

- Order Taker Profile shows initials, the registered name, the masked mobile number, the server-assigned role, and a read-only FoodSetu account summary. Show and Hide are accessible, and leaving Profile or ending the session resets visibility.
- Appearance uses the existing theme provider. Light and Dark selection follows the header toggle. About shows the app name, installed Android version name, and “Smart Orders. Smooth Kitchens.”
- Confirm before logout. Cancel and Back return to Profile without issuing a request. Confirmation uses the existing Pulse, retry, and local sign-out flow. The Chef workspace retains its existing behavior.

## Phase 03 Milestone 04 Stage D

- Order Taker Menu defaults to a responsive image grid and can switch to a compact list. Counts describe the entire retrieved menu. Local search and All, Active, and Inactive filters do not issue reads. Use em dashes until data is available, with distinct empty, filtered, offline, and unavailable states.
- Add and Edit validate the documented name and price fields. Edit lists availability, confirms activation and deactivation, and sends only changed fields. Keep edits on a definitively rejected request and require a server refresh and review after an uncertain outcome. Use KitchenFlow Pulse during saves. After a confirmed save, return to Menu with feedback while the list reconciles.
- Show skeletons during an initial load and a nonblocking indicator during refresh with verified rows. Show refresh errors with a retry action and keep writes unavailable until successful reconciliation. Disconnect and session loss hide protected rows.
- The grid, list, and item details use the Stage C placeholder. Image management awaits the image API contract.
- A card or its image opens the read-only Item Details screen. A separate pencil-and-text Edit button opens the editor directly for authorized Order Takers, including on inactive items. Each Edit touch target is at least 48 dp.
- Item Details shows the current cover area, name, formatted INR price, availability and its meaning, and the server-assigned item ID. Back restores the Menu with its current layout, search, and filters. Edit opens the existing form. Item Details provides a retry for retrieval errors and hides item data after network or session loss.

## Future per-item image management

- Open image management from a menu item's details. Present the main cover, its gallery, the current count including the cover, and remaining slots.
- Provide upload progress, full-image preview, Set as cover, Replace, and Delete with confirmation. Preserve each image's own error and recovery state, including partial failure once retry behavior is documented.
- Confirm cover deletion and replacement behavior, identifiers, ordering, and thumbnail creation before implementing those transitions. Stage C exposes the reusable image states only in the isolated harness.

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
| STF-02 | Create | Search active menu items with images or branded placeholders, show price, adjust quantity, add item notes, and enter a required table or takeaway reference separately from overall notes. |
| STF-03 | Cart and review | Show item images or placeholders. Edit or remove lines, review or edit the separate required reference, enter overall instructions, and show the estimate. Validate the combined overall notes before Send to Kitchen. Reference syntax and validation await approval. |
| STF-04 | Confirmation | Server order ID, total, current status, and links to details or a new order. An idempotent recovery may return an order that has already advanced. |
| STF-05 | Active orders | Intended restaurant-wide active list after backend authorization is confirmed. Filter NEW/PREPARING/READY, refresh, paginate, and show table identification prominently when recognizable. |
| STF-06 | Details | Prominent recognizable table or takeaway reference, items, notes, totals, status, and time. Cancel NEW with a reason or complete READY after confirmation, including eligible orders created by another order taker once backend authorization is verified. Submit the current revision. |
| STF-07 | History | Intended restaurant-wide terminal history after authorization is confirmed. Show filters, relevant table identifiers, details, and reasons. |
| STF-08 | Menu | Switch between image grid and list. Search all/active/inactive entries. Add, edit, or toggle availability subject to confirmed authorization. Each item has a dedicated image management module once the image API contract and permissions are confirmed. |
| STF-09 | Add item | Name, rupee input converted exactly to paise, and submit. |
| STF-10 | Edit item | Existing fields, validation, save, and deactivation/reactivation. |
| CHF-01 | Kitchen home | Workload, incoming cards, sync status, and prominent recognizable table identification. |
| CHF-02 | Queue | Active filters, readable quantities and notes, prominent recognizable table identification, and start/ready actions. |
| CHF-03 | Details | Table identification when recognizable, order ID, status, time, items, and notes. Financial fields, creator ID, and client UUID are excluded. |
| CHF-04 | Reject | Require a reason, confirm the action, and reload current status on a revision conflict. |
| CHF-05 | History | Terminal orders, relevant table identifiers, and reasons. Use the chef projection. |

Use Home/Orders/Menu/Profile for staff navigation and Kitchen/History/Profile for chefs. Use tabs, dialogs, and sheets where appropriate. Preserve the cart during navigation and confirm discard. Adapt the chef interface for mobile and tablets, considering a navigation rail or multi-column queue on wide screens.

Approved express checkout uses inline Table/Takeaway controls, numbered local shortcuts with Other, optional preparation chips and additional instructions. Profile configures 1–100 shortcuts per account (default 10); these indicate no occupancy or availability. Generate and persist one editable local takeaway reference and allow restoration of it. Keep references/instructions in overall notes, preserve individual notes and enforce the combined 500-byte limit. Submission stays disabled while invalid, saving or unresolved by local storage; uncertain backend submissions expose read-only details and their original retry payload. A pinned estimate/submission area moves into the scroll view when the keyboard or short viewport requires it.

Render ordinary order information and preserve notes for legacy orders with missing or unrecognizable table identification. Present newly detected relevant alerts visually after initial synchronization. The [functional specification](03_FUNCTIONAL_SPECIFICATION.md) defines polling, terminal reconciliation, and authorization gates.
