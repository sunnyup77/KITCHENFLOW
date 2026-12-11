# Codex prompts

## Initial assessment

Read [AGENTS.md](AGENTS.md) and the full project documentation, including the [Master Prompt](docs/01_MASTER_PROMPT.md) and [original API references](docs/api/). Inspect the repository and environment. Summarize roles, transitions, API schemas, architecture, roadmap, missing decisions, risks, and blockers. Check the Master Prompt’s provenance and flag conflicts. Use read-only checks and wait for approval.

## Consolidate Phase 00 documentation

Apply only explicit owner approvals. Preserve the Master Prompt, API originals, and approved branding reference. Record any open product decisions and identify which backend permissions need developer confirmation and authorized staging verification. Cross-check affected docs, review the Git diff, and run `git diff --check`. Report readiness and wait for the owner’s Phase 00 completion decision.

## Start a phase

After the owner authorizes planning for the named phase, read the roadmap, progress, decisions, known issues, and applicable specifications. Propose affected files, dependencies, tests, risks, and exit evidence. Identify any staging or device prerequisites. Wait for implementation approval.

## Implement an approved phase

Implement only the approved scope. Use mocks and local fixtures until authorized staging is available. Run applicable verification, report actual results, and update the project records. Stop at the next phase gate.

## Verify or resume

Inspect Git and read the [roadmap](docs/07_DEVELOPMENT_ROADMAP.md), [progress](docs/10_PROJECT_PROGRESS.md), [decisions](docs/11_DECISION_LOG.md), [known issues](docs/12_KNOWN_ISSUES.md), and [changelog](docs/13_CHANGELOG.md). Identify the last verified checkpoint and pending task. Report pass, fail, and unrun checks against phase criteria. Wait for the next instruction.
