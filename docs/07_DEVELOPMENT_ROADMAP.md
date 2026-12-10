# 16-phase roadmap

| Phase | Name | Exit evidence |
|---|---|---|
| 00 | Requirements and documentation | Approve scope, preferences, docs and read-only Codex assessment |
| 01 | Project initialization | Verify SDK/Git, initialize or inspect Flutter, identity/assets/dependencies, baseline run |
| 02 | Core application foundation | Central API/config/errors/storage/state/DI/logging; unit tests |
| 03 | Design system | Theme, branding, accessible reusable components; widget tests |
| 04 | Authentication | Register/login/me/logout, secure session, expiry and guards |
| 05 | Role-based navigation | Staff and chef shells, profile, protected routes |
| 06 | Menu management | List/search/add/edit/activate/deactivate; chef denied |
| 07 | Order creation | Cart/notes/paise/UUID persistence; safe submission |
| 08 | Staff order management | Active/history/details/cancel/complete; revision handling |
| 09 | Chef kitchen management | Queue/details/start/reject/ready; no prices |
| 10 | Synchronization and notifications | Foreground polling, backoff, dedupe, two-device sync |
| 11 | Reliability and security audit | Threat model, auth, conflicts, recovery, secret/dependency checks |
| 12 | UI/UX refinement | Responsive, accessible, consistent states and interactions |
| 13 | Complete application testing | Unit/widget/integration/regression and authorized two-role backend tests |
| 14 | Performance and size optimization | Profile representative devices, measure startup/frame/size/network/memory |
| 15 | Release preparation | Verify signed release, docs and approved distribution; no publishing automatically |

Each phase: inspect → propose plan → owner approval → implement → format/analyze/test → manual verification where required → report blockers → update records → approved Git checkpoint → explicit next phase authorization. Test/security throughout, not deferred. Phase 00 current. No code before approval.
