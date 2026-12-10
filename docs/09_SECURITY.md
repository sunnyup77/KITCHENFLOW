# Security and initial threat model
Assets: bearer tokens, invitation codes, staff identity, order integrity, financial data, signing keys. Boundaries: device/storage, network, backend authorization, Git/CI, third-party dependencies.
| Threat | Mitigation / verification |
|---|---|
| Token theft | Platform secure storage, HTTPS valid cert, host allowlist, no logs; inspect storage/logs |
| Role escalation | Server authorization plus route/action guards; chef denied menu and financial fields |
| Duplicate orders | Persist account-bound UUID/exact payload, disable double tap; retry test |
| Concurrent overwrite | Revision and refetch on 409; two-client test |
| Session leakage | Cancel requests/polling, clear protected state, account isolation; logout test |
| Input abuse | Typed validation, byte limits, server authoritative; malformed/limit tests |
| Secret exposure | No credentials in repo/assets/config/logs; review staged files and rotate exposed secrets |
| Dependency compromise | Minimal maintained packages, lockfile, vulnerability review |
| Network interception | TLS validation never bypass; release HTTPS only |
| Sensitive alerts/cache | Minimal notification content, no persistent API response cache by default |
No passwords/invites persisted; no refresh invented. No unnecessary device permissions; Android internet only baseline. No analytics or external monitoring without approval. Signing keys outside Git. Threat model is initial, not a completed audit; update per phase.
