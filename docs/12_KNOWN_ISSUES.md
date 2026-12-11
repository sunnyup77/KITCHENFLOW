# Known issues and blockers

| Open issue | Affected phase and completion gate |
|---|---|
| Company authorization for repository contents | Carried forward from Phase 00. Obtain explicit company authorization for storage and public sharing of FoodSetu materials, hosted service details, and branding. Keep materials private pending authorization. |
| Android SDK, JDK, ADB, and device readiness | Native Android initialization gate. JDK 21 and Android command-line tools are installed. The owner approved physical-device testing over USB. Verify the required SDK packages, an authorized phone, and a baseline run before native acceptance. |
| Minimum Android version and representative devices | Phase 01 initialization decisions and Phases 12–14 device verification. Obtain owner approval for supported Android minimum and representative phones/tablets. |
| Package ID | Phase 01 initialization. Obtain owner approval before finalizing the application identity. |
| Production branding assets | Phase 01. Prepare and verify transparent mark, wordmark, splash, and adaptive launcher assets from the approved artwork. |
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

This register covers open dependencies. The current Master Prompt has owner approval, and application behavior remains unverified until implementation and testing.
