# KitchenFlow

Smart Orders. Smooth Kitchens.

KitchenFlow is one Android-first Flutter application for restaurant order takers and chefs, backed by FoodSetu. Multiple staff members can work simultaneously. The intended workflow includes restaurant-wide order access for order takers after backend authorization is verified, plus basic table identification in existing order notes. Operational access requires connectivity. Alerts are visual and foreground-only.

## Project status

Phase 03 Milestones 01 through 03 are complete and owner-approved. They cover branded startup, KitchenFlow Pulse, early FoodSetu authentication with encrypted Android session storage, and removal of credential-free demo access. Hosted registration, login, session verification, and logout are authorized in an opt-in Android debug review build. The owner approved the Milestone 04 Stage A Order Taker Home foundation and authorized the Stage B Profile work after the Stage A checkpoint. Phase 04 acceptance remains separately gated.

Android is the production target. Web supports design review of sign-in and registration in both themes. Staff workspaces require a verified session, and live Web authentication remains disabled. The temporary Android application ID is `com.example.kitchenflow` and the minimum Android version is API 24. See [project progress](docs/10_PROJECT_PROGRESS.md) and [known issues](docs/12_KNOWN_ISSUES.md) for verification results and approval gates.

Company authorization is required before storing or sharing FoodSetu API materials and branding through GitHub. Keep the materials private pending authorization. Keep credentials, populated Postman environments, and signing material out of Git. Keep API fixtures and test doubles in isolated automated tests. Live integration beyond the approved hosted Android authentication review requires authorized staging and test accounts.

## Start

Read [AGENTS.md](AGENTS.md), the [product requirements](docs/02_PROJECT_REQUIREMENTS.md), the [roadmap](docs/07_DEVELOPMENT_ROADMAP.md), and [project progress](docs/10_PROJECT_PROGRESS.md). Then use [CODEX_PROMPTS.md](CODEX_PROMPTS.md). The [API originals](docs/api/README.md) define wire behavior. The [branding reference](assets/branding/logo-reference.png) is a presentation board. Final production assets remain open in [known issues](docs/12_KNOWN_ISSUES.md).
