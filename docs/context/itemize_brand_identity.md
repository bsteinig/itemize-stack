# Itemize – Brand Identity Guide

## Overview
Itemize is a modern, personal inventory app that helps users track and organize their belongings. Inspired by tools like Notion, it connects digital structure with the physical world through scanning, metadata, and item relationships.

This document defines the name, values, voice, logo, and native-platform mapping of the Itemize brand. The web design system (tokens, type scale, components, rules) lives in [`itemize-web/DESIGN.md`](../../itemize-web/DESIGN.md); this guide does not repeat it.

---

## 1. Brand Name
**Itemize**
- Verb-based name connoting clarity, structure, and completeness
- Clean, direct, and easy to spell

> We retain "Itemize" as the working name unless trademark or collision issues arise.

---

## 2. Typography
The implemented web client is the reference (`itemize-web/index.html`,
`itemize-web/src/styles.css`).

- **UI and copy (web):** DM Sans (400–700) is the only typeface; hierarchy
  comes from size and weight. The type scale is in
  [`itemize-web/DESIGN.md`](../../itemize-web/DESIGN.md#typography).
- **Monospace:** the platform monospace stack, for scan codes, metadata keys,
  JSON, and other technical values.
- **Native apps:** use the platform system font (SF Pro on Apple platforms) with
  Dynamic Type, and its monospaced variant where the web uses monospace. Do not
  bundle web fonts in native apps.

Earlier drafts specified Space Grotesk, Geist Sans/Mono, and a Fraunces display
face; none are used.

---

## 3. Color Palette
Colors are defined as OKLCH design tokens in `itemize-web/src/styles.css`
(`:root` for light, `.dark` for dark); that file is the source of truth. Hex
values below are sRGB conversions for reference and native asset catalogs.

| Token | Use | Light | Dark |
|------------------|------------------|-----------|-----------|
| `primary` (cobalt) | Primary accent, links, focus | `#1F5DC2` | `#5F97F4` |
| `background` | App background | `#F9FAFB` | `#0C0D10` |
| `card` | Surfaces | `#FFFFFF` | `#141619` |
| `foreground` | Primary text | `#13161C` | `#F2F4F5` |
| `muted-foreground` | Secondary text | `#595E66` | `#9DA2A9` |
| `destructive` | Destructive actions | `#D73337` | `#F3625D` |
| `border` | Separators, outlines | `#DBDEE1` | 10% light overlay |

Semantic families (light foreground shown; each has a tinted `-bg` variant and
dark values in `styles.css`):

| Family | Values |
|------------------|------------------|
| Status | success `#27713D`, info `#006E9A`, warning `#975800`, error `#BA3535` |
| Entity types | item `#3065BE`, category `#6F4FA1`, location `#256D4C` |
| Charts | cobalt `#346ECD`, teal `#2FA094`, amber `#DE9C31`, violet `#8864C0`, slate `#738292` |
| Item condition, member role | `--color-condition-*`, `--color-role-*` in `styles.css` |

User-chosen colors for tags, select options, and entity assets come from the
19-color preset palette in `itemize-web/src/constants/colors.ts`
(default `#3B82F6`).

Earlier drafts specified an Emerald Green (`#00B37E`) primary with a Deep Blue
secondary; they are not used.

---

## 4. Iconography
- **Lucide** outline icons throughout (rendered on the web through Iconify,
  `itemize-web/src/lib/icons.ts`). Stored entity icons are Lucide names, so
  native clients must render Lucide glyphs, not approximations.
- Each object type has its own icon: item `box`, category `folder`, location
  `map-pin`.
- Icons must convey meaning; avoid decorative icons.

---

## 5. Logo
- **Concept:** a minimalist box with radiating lines (scanning, structure, and
  containers).
- **Current assets:** the app icons in `itemize-web/public/` (`logo512.png`,
  `logo-maskable.png`, Apple touch icons, `favicon.ico`). Native app icons should
  derive from these.
- **Variants to produce as needed:** full horizontal logo, stacked, icon only.

---

## 6. Voice and Tone
- **Tone**: Calm, capable, precise
- **Writing Style**:
  - Use clear, imperative verbs
  - Avoid passive constructions
  - Keep copy short, informative, and confident

### Example UI Copy
| Context       | Copy                                   |
|---------------|----------------------------------------|
| Empty State   | "No items here yet. Add your first one."|
| Tooltip       | "Scanned from NFC tag"                 |
| Button        | "Create New Item"                      |

---

## 7. Brand Values
| Pillar     | Description |
|------------|-------------|
| Clarity    | Every interface and concept should be intuitive and explicit |
| Control    | Users must feel they can always understand, undo, or manage their data |
| Linkage    | Build strong ties between physical world (tags, locations) and digital objects |

---

## 8. Keeping This Guide Current
The shipped web client is canonical for visual identity, documented in
[`itemize-web/DESIGN.md`](../../itemize-web/DESIGN.md). When tokens change,
update DESIGN.md and the hex reference above in the same change. Native clients map the same tokens (see the iOS parity spec's design
system foundation, `itemize-iOS/docs/parity/foundations/F06-design-system.md`).
