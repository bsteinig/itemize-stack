---
applyTo: "itemize-web/src/**/*.{tsx,ts,css}"
---

Before changing UI, read [itemize-web/DESIGN.md](../../itemize-web/DESIGN.md).
It is the single source for color tokens, the type scale, shapes, elevation,
motion, and component rules; `itemize-web/src/styles.css` holds the token values.

- Use semantic color utilities, never raw Tailwind palette colors or hex.
- Use the type roles: `headline`, `text-base font-semibold`, `CardTitle`,
  `text-sm`, `text-xs`, `eyebrow`, `font-mono text-xs`. Nothing below `text-xs`.
- Golos Text is the only typeface. No arbitrary `text-[…]` sizes or `tracking-[…]`.
- `pnpm --dir itemize-web lint` enforces these rules.
