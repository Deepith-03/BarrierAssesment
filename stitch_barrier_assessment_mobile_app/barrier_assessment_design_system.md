---
name: "Barrier Assessment — Field & Control Room"
description: "A map-first Material 3 Android design system for forest barricade assessment, pairing crisp #0055FF interactive chrome with natural-green topographic terrain."
---

## Overview

**Barrier Assessment** is an outdoor-ready Android mobile application built for forest field officers and control room staff. The interface pairs a high-contrast, daylight-legible **Corporate / Modern Material 3** light theme with a natural-green topographic map canvas. Interactive controls, active routes, and primary actions use vibrant Cobalt Blue (`#0055FF`) and Deep Navy (`#101D40`) over crisp white cards (`#FFFFFF`) and cool slate-tinted grounds (`#F5F7FB`), while the map itself preserves authentic forest greens, contour lines, and water bodies.

## Colors

The palette anchors all UI chrome in `#0055FF` (Primary Blue) and `#101D40` (Dark Navy) on a `#F5F7FB` canvas with pure `#FFFFFF` cards. Semantic status colors (`#16A34A`, `#F59E0B`, `#DC2626`) and issue-category colors (Orange, Purple, Red, Grey) are reserved strictly for state badges, progress, and map markers. Map terrain tokens remain strictly separated from UI component tokens.

```yaml
colors:
  primary: "#0055FF"
  on-primary: "#FFFFFF"
  primary-container: "#DCEBFF"
  on-primary-container: "#0039B3"
  secondary: "#101D40"
  on-secondary: "#FFFFFF"
  secondary-container: "#E8ECF6"
  on-secondary-container: "#101D40"
  background: "#F5F7FB"
  on-background: "#101D40"
  surface: "#FFFFFF"
  on-surface: "#101D40"
  surface-container-low: "#F5F7FB"
  surface-container: "#EFF3FA"
  surface-container-high: "#E2E8F0"
  on-surface-variant: "#505F76"
  secondary-text: "#64748B"
  outline: "#CBD5E1"
  outline-variant: "#E2E8F0"
  success: "#16A34A"
  on-success: "#272727"
  success-container: "#DCFCE7"
  on-success-container: "#005320"
  warning: "#F59E0B"
  on-warning: "#101D40"
  warning-container: "#FEF3C7"
  on-warning-container: "#653E00"
  error: "#DC2626"
  on-error: "#FFFFFF"
  error-container: "#FEE2E2"
  on-error-container: "#93000B"
  issue-gap: "#EA580C"
  issue-gap-container: "#FFEDD5"
  issue-damage: "#7C3AED"
  issue-damage-container: "#EDE9FE"
  issue-breach: "#DC2626"
  issue-breach-container: "#FEE2E2"
  issue-other: "#64748B"
  issue-other-container: "#F1F5F9"
  map-forest-base: "#D9F0C7"
  map-forest-mid: "#C2E5AC"
  map-forest-deep: "#A8D88E"
  map-forest-tree: "#2E7D32"
  map-water: "#7DD3FC"
  map-water-deep: "#38BDF8"
  map-trail: "#94A3B8"
```

## Typography

**Plus Jakarta Sans** drives all display, headline, and title roles with geometric clarity and strong outdoor legibility. **Instrument Sans** handles body copy, form labels, and metadata, while **Red Hat Mono** formats stretch codes (`NTR-S-0020`), GPS coordinates, and tabular measurements.

```yaml
typography:
  headline-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 20px
    fontWeight: 700
    lineHeight: 26px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 17px
    fontWeight: 700
    lineHeight: 22px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 15px
    fontWeight: 700
    lineHeight: 20px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Instrument Sans"
    fontSize: 15px
    fontWeight: 400
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
  label-md:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 11px
    fontWeight: 600
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-md:
    fontFamily: "Red Hat Mono"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
  mono-sm:
    fontFamily: "Red Hat Mono"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0px
```

## Layout & Spacing

Designed for a **393 × 852 Android mobile viewport** with edge-to-edge map backgrounds, safe-area top/bottom insets, and generous touch targets (minimum `44px` height on buttons and list rows). A strict `4px` / `8px` spacing rhythm separates inner card padding (`16px`) from section gaps (`16px`–`24px`).

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy relies on crisp surface contrast (`#FFFFFF` cards over `#F5F7FB` sheets and `#D9F0C7` map terrain) paired with subtle, diffused ambient shadows (`0 2px 10px rgba(16, 29, 64, 0.06)` for cards; `0 4px 16px rgba(16, 29, 64, 0.12)` for floating map controls and search bars). Glassmorphism, backdrop-blur, heavy borders, and decorative gradients are avoided so UI remains sharp in bright outdoor sunlight.

## Shapes

Generous, friendly Material 3 corner radii: `16px`–`20px` on cards, `24px` on bottom sheets, `14px` on form inputs, and `9999px` (full pill) on search bars, filter chips, and primary action buttons.

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 16px
  lg: 20px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Animations are lightweight, battery-conscious, and calibrated to 150–250ms for Flutter (`Curves.easeOutCubic`, spring-based bottom sheets). Only `transform`, `opacity`, and color transitions are animated; no continuous looping animations.

```yaml
motion:
  state-change:
    duration: 150ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 250ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 180ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Direct, field-practical, and unambiguous. Officers working outdoors need scannable labels and clear status verbs.
- **Capitalisation:** Sentence case for headings, chips, form labels, and buttons (`Not started`, `In progress`, `Continue to barricade details`, `Save issue`).
- **Terminology:** Always use `Stretch`, `Stretch code` (e.g., `NTR-S-0020`), `Barricade`, `Gap`, `Damage`, `Breach`, `Other`, `Territorial`, `NTR`, `Control Room`, `Field Officer`.
- **Numbers & Units:** Kilometers (`4.8 km`), meters (`12 m`), and `tabular-nums` for counts, percentages, and GPS coordinates.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
