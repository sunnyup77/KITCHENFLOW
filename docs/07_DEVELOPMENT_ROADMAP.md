# 16-phase roadmap

| Phase | Name | Exit evidence |
|---|---|---|
| 00 | Requirements and documentation | Owner accepts the assessment, approves applicable scope and docs, reviews open dependencies, and explicitly approves Phase 00 completion. |
| 01 | Project initialization | Verify SDK/Git, Android SDK/JDK/ADB, emulator or device readiness, approved Android identity and device targets, production branding assets, compatible dependency versions, and baseline run. |
| 02 | Core application foundation | Central API/config/errors/storage/state/DI/logging, connectivity states, and unit tests. |
| 03 | Design system | Light/dark themes, branding, accessible reusable components, widget checks, measured contrast, and owner approval of final application colors. |
| 04 | Authentication | Register/login/me/logout, secure session, expiry, local sign-out on unconfirmed revocation, and session guards. |
| 05 | Role-based navigation | Staff and chef shells, profile, protected routes, and online-only operational access with recovery. |
| 06 | Menu management | List/search/add/edit/activate/deactivate, and verify exclusion from chef access. |
| 07 | Order creation | Cart, individual and overall notes, owner-approved table input rules, combined byte validation, paise, UUID persistence, approved draft/recovery retention, and safe submission. Confirm replay and repeated-item contract questions before accepting affected behavior. |
| 08 | Staff order management | Confirm cross-staff authorization with the backend developer before implementing staff order access. Verify restaurant-wide active orders/details/history and cross-staff cancel/complete in authorized staging before acceptance. Verify dashboard counts, table display, and revision conflicts. |
| 09 | Chef kitchen management | Queue/details/start/reject/ready, readable table identification on mobile and tablets, and chef field restrictions. |
| 10 | Synchronization and notifications | Foreground polling, backoff, deduplicated visual alerts after baseline, bounded terminal reconciliation, reconnect recovery, and two-device sync. |
| 11 | Reliability and security audit | Threat model, auth, cross-staff authorization, conflicts, account-isolated recovery, and secret/dependency checks. |
| 12 | UI/UX refinement | Responsive, accessible, consistent states and interactions, including table identification and connectivity recovery. |
| 13 | Complete application testing | Unit/widget/integration/regression checks and authorized staging tests with two order takers and a chef, including simultaneous order creation and cross-staff transitions. |
| 14 | Performance and size optimization | Profile representative devices and measure startup, frame timing, size, network, and memory. |
| 15 | Release preparation | Verify signed release, documentation, and approved distribution and signing ownership. Publishing requires separate authorization. |

Inspect and propose each phase, obtain owner approval, implement, run applicable format/analyze/tests, verify manually where required, report blockers, update records, and request any Git checkpoint and next-phase authorization. Use mocks and fixtures until dedicated staging is authorized. Test and verify security in each applicable phase. The [known issues](12_KNOWN_ISSUES.md) record dependencies by phase.

Phase 00 — Requirements and Documentation is complete with owner approval. Phase 01 — Project Initialization is next and awaits separate owner authorization.
