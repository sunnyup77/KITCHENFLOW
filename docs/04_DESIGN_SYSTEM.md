# Design system

The [K/fork artwork](../assets/branding/logo-reference.png) is approved. Preserve it. The presentation board guides preparation of separate transparent mark, wordmark, splash, and adaptive launcher foreground/background assets in Phase 01.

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

## Components and layouts

Use Material 3 with centralized `ThemeData` and `ColorScheme`, default sans serif, heading sizes 32/24/18 sp, body 16 sp, secondary 14 sp, spacing 4/8/12/16/24/32/48, radius 12–16, and 48 dp touch targets. Keep 150–300 ms purposeful motion and respect reduced-motion preferences. Reuse buttons, inputs, cards, dialogs, status chips, and loading, empty, error, and connectivity recovery states. Support text scaling and responsive layouts.

Prioritize readable quantities, table identification, notes, and action labels in the chef interface on mobile and tablets. Make table identification prominent on applicable staff and chef cards and details. Preserve readability for older orders with notes alone. Keep the staff picker text-based and cart edits quick. Alerts are visual and foreground-only.
