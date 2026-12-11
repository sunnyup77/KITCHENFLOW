# Decision log

| ID | Status | Decision |
|---|---|---|
| D01 | Approved | KitchenFlow name and existing K/fork artwork. Preserve the approved art in production asset preparation. |
| D02 | Established | Existing one-shop FoodSetu REST backend, one Flutter app, `ORDER_TAKER` and `CHEF`. |
| D03 | Approved 2026-12-11 | Android first, English with localization readiness, light and dark themes, visual foreground alerts only, responsive mobile/tablet chef interface, full staff dashboard, text-based menu, item and overall notes, account-specific cart drafts, and accurate or explicitly partial counts. |
| D04 | Approved 2026-12-11 | Flutter, Dart, Material 3, Riverpod, Dio, go_router, and platform secure storage. Evaluate compatible dependency versions in Phase 01. |
| D05 | Approved 2026-12-11 | Existing 16-phase roadmap and its gated workflow. |
| D06 | Pending | Android package ID, target minimum Android version and representative devices, distribution, signing ownership, staging and test accounts, and exact draft/recovery retention policy. See [known issues](12_KNOWN_ISSUES.md) for gates. |
| D07 | Approved 2026-12-11 | Current Master V2 reconstruction governs engineering. Exact earlier V2 is unavailable in the supplied files. Preserve the approved file. |
| D08 | Approved 2026-12-11 | Intended restaurant-wide staff order visibility, details, history, and service continuity. Cross-staff cancellation of NEW requires a valid reason and current revision. Cross-staff completion of READY requires the current revision. Backend developer confirmation is required before implementing staff order access, and authorized staging verification before acceptance. |
| D09 | Approved 2026-12-11 | Basic table identification uses a separate create/review input and the existing overall notes field. Preserve overall and item notes and the submitted table representation on replay. Show recognizable identifiers prominently on staff and chef orders. Exact format, validation, and requiredness are pending. |
| D10 | Approved 2026-12-11 | Approximately three-second foreground polling with one in-flight poll per scope, bounded backoff, manual refresh, lifecycle pause, reconnect refresh, and obsolete-response protection. Confirm terminal changes with bounded detail and history refresh. Establish an initial alert baseline and deduplicate newly detected relevant visual alerts. |
| D11 | Approved 2026-12-11 | Securely persist an account-bound recovery record with the original UUID and exact normalized payload, lock duplicate taps, and use documented 200/201 behavior. Preserve secure drafts and uncertain submissions across logout or account changes, subject to approved lifecycle policy. Shared visibility and table identification support staff coordination. Independent orders with matching items or tables remain valid. |
| D12 | Approved 2026-12-11 | Strict online operational access. Hide stale operational views offline and provide recovery with retry, connection feedback, and sign-out. Restore access after applicable session verification. If logout fails, offer local sign-out with revocation unconfirmed and clear local credentials and protected in-memory state. |
| D13 | Approved 2026-12-11 | Review the full application palette in Phase 03 and obtain owner approval for final colors. Verify actual light and dark component contrast. |
| D14 | Approved 2026-12-11 | Use mocks and local fixtures until dedicated staging and test accounts are authorized. Live mutations require authorized staging and approval. |
| D15 | Approved 2026-12-11 | Owner accepted the Phase 00 read-only assessment and authorized documentation consolidation. |
| D16 | Approved 2026-12-11 | Owner accepted the consolidated product and technical baseline, including intended restaurant-wide staff order management, basic table identification, the current Master Prompt, and the 16-phase roadmap. Owner approved Phase 00 closure and a local documentation commit. Open dependencies carry forward. Phase 01 — Project Initialization awaits separate authorization. |

Record rationale, alternatives, approval, and date for future decisions.
