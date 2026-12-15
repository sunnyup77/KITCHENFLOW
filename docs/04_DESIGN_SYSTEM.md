# Design system

The [K/fork artwork](../assets/branding/logo-reference.png) is approved. Preserve it. The presentation board guides preparation of separate transparent mark, wordmark, splash, and adaptive launcher foreground/background assets in Phase 01.

## Approved visual direction

Combine premium minimalist design and professional utility, with selected modern Bento elements where grouping improves clarity. Prioritize operational efficiency, visual consistency, accessible controls, and a polished appearance. Milestones 01 and 02 apply this direction to the startup handoff and registration states. The existing palette and workspace designs remain the baseline for review.

## Phase 03 palette review

Light and dark themes are approved. All application color tokens, including the candidate values below, are provisional until the owner approves the palette. Review primary and secondary colors, backgrounds, surfaces, text, buttons, semantic statuses, borders, and interaction states in both themes. Verify WCAG AA contrast on actual component combinations, including 4.5:1 for normal text and 3:1 for qualifying large text. Support text and icon cues alongside status colors.

| Token or use | Provisional candidate |
|---|---|
| Brand and action | Brand orange `#F97316`, action orange `#C2410C`, charcoal `#17211E` |
| Light theme | Warm background `#FFF8F0`, surface `#FFFFFF`, secondary `#68716C` |
| Dark theme | Background `#111916`, surface `#24312B` |
| Feedback | Info `#2563EB`, success `#15803D`, error `#B91C1C` |
| Order status | NEW blue, PREPARING amber `#B45309`, READY green, COMPLETED `#047857`, CANCELLED `#64748B`, REJECTED red |

The assessment found that white on the candidate brand orange and the candidate secondary color on the dark surface fall short for normal text. Review those pairings with the rest of the palette before selecting component colors.

## Startup and loading

The startup sequence pairs the approved logo with “WELCOME TO”, a two-tone KitchenFlow wordmark, and the existing tagline. Android and Flutter present the same centered mark on matching light and dark surfaces.

The owner approved a 2,250 ms target for the Android presentation from Flutter's first rasterized frame when session initialization finishes within 2,000 ms. Keep the shared mark in place for 300 ms, bring in the welcome text from 300 to 750 ms, and hold the complete welcome through 2,000 ms. Fade to the prepared destination over 250 ms once session initialization finishes. If verification is still pending, retain the welcome and show Pulse until it returns a result. Reduced motion presents a static welcome for 750 ms before a direct handoff when ready. On Web, remove the branded startup surface on Flutter's first frame.

KitchenFlow Pulse uses five rounded orange bars, staggered motion, and an accessible contextual message. Use the static five-bar shape when reduced motion is enabled. Show compact Pulse inside an active form button and during sign-out or startup session verification on its corresponding surface. End loading when the operation settles. Use skeletons for future initial lists and non-blocking indicators for future background refreshes.

## Components and layouts

Use Material 3 with centralized `ThemeData` and `ColorScheme`, default sans serif, heading sizes 32/24/18 sp, body 16 sp, secondary 14 sp, spacing 4/8/12/16/24/32/48, radius 12–16, and 48 dp touch targets. Keep 150–300 ms purposeful motion and respect reduced-motion preferences. Reuse buttons, inputs, cards, dialogs, status chips, and loading, empty, error, and connectivity recovery states. Support text scaling and responsive layouts.

Prioritize readable quantities, table identification, notes, and action labels in the chef interface on mobile and tablets. Make recognizable table or takeaway references prominent on applicable staff and chef cards and details. Preserve readability for older orders with notes alone. Use consistent image proportions and a reusable branded placeholder in the staff menu grid and list, New Order picker, and Cart. Keep cart edits quick. Alerts are visual and foreground-only.

Stage A applies the existing tokens to the Order Taker header, compact role label, unavailable action, metric cards, and selected navigation indicator. Use a localized date and wrapping greeting. Give unavailable values an accessible text equivalent alongside the visible em dash. Use the platform navigation inset and honor reduced motion.

Use `FoodImage` for images in menus, New Order, the cart, detail views, and future gallery and kitchen views. Preserve the image footprint across loading, missing, success, and failure. Pending images use a subtle themed skeleton shimmer and reduced motion uses a static skeleton. The utensil placeholder is decorative next to item names. Standalone meaningful images need an accessible label, and retry is available on a failed source with room for an accessible target. Keep operational text and quantities independent of image resolution.
