# Screen specifications — proposed
Every screen supports applicable loading, empty, error, stale, unauthorized and retry states; preserve navigation state, prevent duplicate taps, use accessible labels.
| ID | Screen | Content and interaction |
|---|---|---|
| COM-01 | Splash | Approved logo; validate session; route by role or retry/login |
| COM-02 | Login | Mobile, password visibility, validation, sign in, register link; no role picker |
| COM-03 | Register | Name, mobile, password/confirm, role, invitation; success to login |
| COM-04 | Profile | Read-only name/mobile/role; logout |
| COM-05 | Settings | Approved theme preference, about/privacy; no fake controls |
| COM-06 | Session expired | Explain and reauthenticate; clear protected stack |
| COM-07 | Recovery | Retry, safe stale indication |
| STF-01 | Home | Name, workload counts, ready orders, create order CTA |
| STF-02 | Create | Search active menu, price, quantity +/- and item notes |
| STF-03 | Cart | Edit/remove lines, overall notes, estimate, Send to Kitchen |
| STF-04 | Confirmation | Server ID/total, details or new order |
| STF-05 | Active orders | Filter NEW/PREPARING/READY, refresh, paginate |
| STF-06 | Details | Items, notes, totals, status/time, cancel NEW with reason or complete READY |
| STF-07 | History | Terminal status filters, details and reasons |
| STF-08 | Menu | All/active/inactive, search, edit/toggle, add |
| STF-09 | Add item | Name, rupee input converted exactly to paise, submit |
| STF-10 | Edit item | Existing fields, validate, save, deactivate/reactivate |
| CHF-01 | Kitchen home | Workload, incoming cards, sync status |
| CHF-02 | Queue | Active filters, readable quantities/notes, start/ready actions |
| CHF-03 | Details | ID/status/time/items/notes, no financial fields |
| CHF-04 | Reject | Mandatory reason, confirm, handle conflicts |
| CHF-05 | History | Terminal orders and reasons, no financial fields |
Staff bottom nav Home/Orders/Menu/Profile; Chef Kitchen/History/Profile. Use tabs/dialogs/sheets where appropriate instead of unnecessary pages. Preserve cart on navigation, confirm discard; guard routes and back stack. On wide screens consider navigation rail and multi-column kitchen queue. No UI-only authorization reliance.
