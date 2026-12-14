# KitchenFlow

Smart Orders. Smooth Kitchens.

KitchenFlow is one Android-first Flutter application for restaurant order takers and chefs, backed by FoodSetu. Multiple staff members can work simultaneously. The intended workflow includes restaurant-wide order access for order takers after backend authorization is verified, plus basic table identification in existing order notes. Operational access requires connectivity. Alerts are visual and foreground-only.

## Project status

Phase 02 — Core Application Foundation is complete with owner approval. Phase 03 — Design System awaits separate authorization. Android is the production target and Web supports development previews and design verification. The existing screens remain an identified development preview. Live FoodSetu networking stays disabled until staging is authorized. Native Android retains the temporary application ID `com.example.kitchenflow` and minimum API 24. See [project progress](docs/10_PROJECT_PROGRESS.md) and [known issues](docs/12_KNOWN_ISSUES.md) for device verification results and remaining approval gates.

Company authorization is required before storing or sharing FoodSetu API materials and branding through GitHub. Keep the materials private pending authorization. Keep credentials, populated Postman environments, and signing material out of Git. Keep API fixtures and test doubles in isolated automated tests. Live integration requires a dedicated, authorized staging environment and test accounts.

## Start

Read [AGENTS.md](AGENTS.md), the [product requirements](docs/02_PROJECT_REQUIREMENTS.md), the [roadmap](docs/07_DEVELOPMENT_ROADMAP.md), and [project progress](docs/10_PROJECT_PROGRESS.md). Then use [CODEX_PROMPTS.md](CODEX_PROMPTS.md). The [API originals](docs/api/README.md) define wire behavior. The [branding reference](assets/branding/logo-reference.png) is a presentation board. Final production assets remain open in [known issues](docs/12_KNOWN_ISSUES.md).
