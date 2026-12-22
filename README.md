# KitchenFlow

Smart Orders. Smooth Kitchens.

KitchenFlow is one Android-first Flutter application for restaurant order takers and chefs, backed by FoodSetu. Multiple staff members can work simultaneously. The intended workflow includes restaurant-wide order access for order takers after backend authorization is verified, plus basic table identification in existing order notes. Operational access requires connectivity. Foreground alerts include role-specific optional sounds and actionable visual notifications.

## Project status

Phase 03 Milestones 01 through 03 and Milestone 04 Stages A through D are complete and owner-approved. Subsequent owner-authorized implementation adds all 19 FoodSetu Lite operations, image management, New Order and Cart, own-order management, Chef workflows, centralized synchronization, notifications, and Chef interaction refinements. Live operations require the approved Android debug build flags and verified staff role. Physical acceptance and production phase gates remain open.

Android is the production target. Web supports design review of sign-in and registration in both themes. Staff workspaces require a verified session, and live Web authentication remains disabled. The temporary Android application ID is `com.example.kitchenflow` and the minimum Android version is API 24. See [project progress](docs/10_PROJECT_PROGRESS.md) and [known issues](docs/12_KNOWN_ISSUES.md) for verification results and approval gates.

The owner requires company materials, including FoodSetu references, hosted service details, branding and supplied audio, to remain private. The configured GitHub repository is currently public, so further publication is on hold until a private destination is approved. Keep credentials, populated Postman environments, and signing material out of Git. Keep API fixtures and test doubles in isolated automated tests. The owner authorized hosted Android operations for manual testing, including image and order writes. Autonomous live mutation testing still requires explicit approval of the exact operation and record.

## Download and install on an Android phone

The standalone file is **KitchenFlow-Testing.apk**, approximately **201 MB**. It supports Android 7.0 (API 24) and later. This is an internal testing build. Flutter, USB debugging and an ADB connection are not required on the phone.

**Download publication is pending an approved private GitHub destination. There is no APK release download available from this checkpoint yet.** Once an authorized private testing release is published:

1. Open the approved private KitchenFlow repository in your phone's browser. Sign in to a GitHub account with access to that repository.
2. Open **Releases**, select the approved testing release, expand **Assets**, and tap **KitchenFlow-Testing.apk**. Download the APK rather than the source-code ZIP.
3. Wait for the download to finish, then open the APK from your browser's downloads or Android's Files app.
4. If Android requests permission to install from that browser or Files app, allow the trusted source and tap **Install**. Keep Play Protect enabled; you can remove the source's installation permission afterward.
5. Open **KitchenFlow** and sign in with an approved FoodSetu account. Operational features require internet access, and permissions follow the role returned by the server. No account credentials are included in the APK.

For updates, install the matching signed APK over the existing application to retain local data. If Android reports a signature or package conflict, request a matching build instead of uninstalling an app that may contain an unresolved order draft.

Distribute testing APKs through an authorized private release or an approved private file transfer. Keep APKs and build directories out of Git source history.

## Start

Read [AGENTS.md](AGENTS.md), the [product requirements](docs/02_PROJECT_REQUIREMENTS.md), the [roadmap](docs/07_DEVELOPMENT_ROADMAP.md), and [project progress](docs/10_PROJECT_PROGRESS.md). Then use [CODEX_PROMPTS.md](CODEX_PROMPTS.md). The [API originals](docs/api/README.md) define wire behavior. The [branding reference](assets/branding/logo-reference.png) is a presentation board. Final production assets remain open in [known issues](docs/12_KNOWN_ISSUES.md).
