# Security and initial threat model

Protected assets include bearer tokens, invitations, staff identities, order data and integrity, financial data, table and order notes, drafts and recovery payloads, and signing keys. Trust boundaries include device storage, network, backend authorization, Git/CI, and dependencies.

| Threat | Mitigation and verification |
|---|---|
| Token theft | Use platform secure storage, HTTPS with valid certificate verification, approved hosts, and sanitized logs. Inspect storage and logs. |
| Role escalation or cross-staff access | Server authorization governs staff visibility and mutations. Confirm with the backend developer before implementing staff order access and verify in authorized staging before acceptance. Use route and action guards, role projections, and server denial tests. Chefs are denied menu access and financial data. |
| Technical duplicate submissions | Securely persist the originating account, UUID, and exact payload before submission, then lock duplicate taps. Verify same-account replay and reject cross-account recovery. Matching order content is insufficient to identify a technical duplicate. |
| Concurrent overwrite | Require current revision and refetch on 409 or uncertain status updates. Verify two-client behavior. |
| Session leakage and offline exposure | Stop polling and obsolete requests, clear credentials and protected in-memory state on sign-out or account changes, and block offline operational views and actions. Verify reconnect and applicable session checks before resuming. |
| Draft or recovery leakage | Protect account-bound records at rest and deny access from other accounts. Keep pending records through uncertainty. Obtain approval for retention, expiry, limits, and deletion policy before implementation. |
| Input abuse and free text | Apply typed validation and UTF-8 byte limits. Treat overall notes and recognizable table identification as untrusted display data. Backend authorization never depends on the table string. |
| Secret exposure | Keep credentials, signing keys, and populated Postman environments out of Git, configs, app bundles, and logs. Review tracked content and rotate any exposed secrets. Company authorization governs sharing of API materials and branding. |
| Dependency compromise | Use minimal maintained compatible packages, a lockfile, and vulnerability review. |
| Sensitive alerts and caches | Use minimal visual foreground alerts, avoid exposing sensitive notes, and avoid persistent API response caching. |

Never persist passwords or invitations. The API provides no refresh endpoint. If the server cannot confirm logout, explicitly state that revocation remains unconfirmed before offering local sign-out. Keep Android internet as the baseline permission. Extra permissions, analytics, and external monitoring require approval. Use authorized staging for live operations. Keep substitute transport and storage in isolated automated tests. Update this threat model as phases advance.

Phase 02 keeps live transport disabled and stores no authentication tokens. The request boundary checks scheme, host, port, and API prefix before attaching a bearer token to a protected request. Logout, expiry, and account changes invalidate current request authorizations. Credential cleanup errors keep access blocked. Phase 04 still needs the native encrypted adapter, backup exclusions, and restore and cleanup verification on Android. Keep authenticated Web traffic disabled pending separate owner approval and verification.
