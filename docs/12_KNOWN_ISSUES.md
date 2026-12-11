# Known issues and blockers

| Open issue | Affected phase and completion gate |
|---|---|
| Company authorization for repository contents | Carried forward from Phase 00. Obtain explicit company authorization for storage and public sharing of FoodSetu materials, hosted service details, and branding. Keep materials private pending authorization. |
| Long-term Android device connection | Phase 01 prototype readiness was verified over temporary wireless ADB on a Motorola Edge 50 Fusion. USB remains the preferred long-term method and awaits a cable and a separate connection check. |
| Representative Android devices | The owner approved minimum API 24. Physical testing for Phase 01 covered Android 16 (API 36). Confirm representative phones and tablets and verify API 24 support as part of the Phases 12–14 device checks. |
| Production package ID | The Phase 01 prototype uses the owner-approved temporary ID `com.example.kitchenflow`. The production identity remains open for owner approval and must be confirmed before release setup. |
| Production branding assets | The native prototype uses launcher and splash resources derived from the approved artwork. The final transparent mark, separate wordmark, and production asset review carry forward from Phase 01 closure. |
| Final application palette | Phase 03. Review all provisional colors and component combinations in both themes, measure contrast, and obtain owner approval. |
| Dedicated staging and authorized accounts | Before any live integration testing in Phases 04 and later. Obtain a dedicated staging endpoint, mutation authorization, and test accounts including at least two order takers and a chef for Phases 08 and 13. Use mocks and local fixtures until approved. |
| Cross-staff active, detail, and history reads | Phase 08, with Phase 13 regression coverage. The restaurant-wide product behavior is approved. Confirm actual backend authorization before implementing staff order access. Verify cross-staff reads in authorized staging before acceptance. |
| Cross-staff cancellation and completion | Phase 08, with Phases 11 and 13 coverage. Confirm server authorization before implementing staff order access. Verify cancellation of another staff member’s NEW order with a reason, completion of another staff member’s READY order, and current-revision handling in authorized staging before acceptance. |
| Repeated menu item IDs and separate item notes | Phase 07. Confirm the accepted request and snapshot behavior with the backend developer and verify in authorized staging before accepting the affected cart behavior. |
| Exact order replay normalization | Phase 07. Confirm how the server normalizes payloads and verify replay with the same account, UUID, and persisted payload in authorized staging before accepting recovery behavior. |
| Replay after menu price changes | Phase 07. Confirm and verify the server behavior in staging before accepting recovery for this case. |
| Replay after menu item deactivation | Phase 07. Confirm and verify the server behavior in staging before accepting recovery for this case. |
| Table format, validation, and requiredness | Phase 07, with display verification in Phases 08–09. Obtain owner approval before implementing table input and recognition. Overall notes are free text, so older and ambiguous notes need a fallback. The API supplies no table field, structured lookup, or universal table format. |
| Account-bound draft and recovery retention | Phase 07 and Phase 11 audit. Obtain owner approval for exact retention, expiry, storage limits, and deletion policy before implementation. Protect records across sign-out and account switch and preserve uncertain outcomes. |
| Distribution method and signing ownership | Phase 15, with distribution preferences to inform initialization. Obtain owner approval and verify signing and distribution before release acceptance. |

See [project progress](10_PROJECT_PROGRESS.md) for the verified prototype behavior. The open production dependencies and approval gates above carry forward from Phase 01.
