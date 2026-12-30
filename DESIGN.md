---
name: "GatiMitra Bento Wellness"
description: "Calm, high-contrast Bento design system for GatiMitra, an Indian preventive mobility and cognitive wellness companion for seniors (65+) and family caregivers."
source_stitch_project: "projects/8952054064936243269"
---

## Overview

GatiMitra embodies **calm editorial warmth** paired with **high-legibility Bento structure**. Designed specifically for Indian seniors (65+) and their family caregivers, every surface prioritizes generous breathing room, soft organic pastel tints, crisp high-contrast ink, and generous 56px+ touch targets. The interface feels like a reassuring daily companion—never a clinical hospital form or diagnostic tool.

## Colors

The palette pairs a soft off-white canvas (`#F5F6F3`) and pure white cards (`#FFFFFF`) with deep forest pine (`#2A4E46`) and dark charcoal (`#1C2321`) anchors. Four gentle pastel Bento tints—soft mint, blush peach, soft lavender, and soft sky—organize daily wellness activities and longitudinal insights without visual noise.

- **Forest Pine (`primary`)**: Deep grounding brand accent (`#2A4E46`) used for primary actions, active states, and the top of the Wellness Index meter.
- **Dark Charcoal (`dark-charcoal`)**: High-contrast secondary anchor (`#1C2321`) for key export actions and circular directional badges.
- **Pastel Bento Tints**: Soft mint (`#E2F1E6`), blush peach (`#FCE9E4`), soft lavender (`#ECE8F8`), and soft sky (`#E8F1FC`) provide calm categorical separation with `#161D1B` ink.
- **Warm Welcome Gradient**: Blends `#F9EFE6` into `#E7F1EA` for the onboarding atmosphere.

```yaml
colors:
  primary: "#2A4E46"
  on-primary: "#FFFFFF"
  forest-pine: "#2A4E46"
  on-forest-pine: "#FFFFFF"
  dark-charcoal: "#1C2321"
  on-dark-charcoal: "#FFFFFF"
  surface: "#F5F6F3"
  on-surface: "#161D1B"
  on-surface-variant: "#4A5652"
  surface-card: "#FFFFFF"
  on-surface-card: "#161D1B"
  outline-variant: "#EAECE8"
  pastel-mint: "#E2F1E6"
  on-pastel-mint: "#161D1B"
  pastel-peach: "#FCE9E4"
  on-pastel-peach: "#161D1B"
  pastel-lavender: "#ECE8F8"
  on-pastel-lavender: "#161D1B"
  pastel-sky: "#E8F1FC"
  on-pastel-sky: "#161D1B"
  welcome-peach: "#F9EFE6"
  welcome-sage: "#E7F1EA"
  primary-40: "#41655D"
  primary-50: "#5A7E75"
  primary-70: "#8DB3A9"
  primary-80: "#A8CFC4"
  primary-90: "#C3EBE0"
  secondary-95: "#E5F4EE"
```

## Typography

**Instrument Sans** anchors display headlines and hero numerals with clean geometric clarity, while **Plus Jakarta Sans** delivers warm, open-counter legibility for 16–18px body copy and interactive labels suited to 65+ readers. **Red Hat Mono** supports subtle technical status indicators. All metrics, speeds, and scores use `tabular-nums`.

> **Flutter App Note (`AGENTS.md`):** Use `18sp` (`body-lg`) as the default minimum body font size across GatiMitra Flutter screens for 65+ accessibility; reserve `16sp` (`body-md` / `label-lg`) only for compact secondary captions or dense chart legends where needed.

```yaml
typography:
  display-lg:
    fontFamily: "Instrument Sans"
    fontSize: 52px
    fontWeight: 700
    lineHeight: 56px
    letterSpacing: -1px
  display-lg-mobile:
    fontFamily: "Instrument Sans"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 38px
    letterSpacing: -0.5px
  display-md:
    fontFamily: "Instrument Sans"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-md-mobile:
    fontFamily: "Instrument Sans"
    fontSize: 30px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Instrument Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Instrument Sans"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 18px
    fontWeight: 400
    lineHeight: 27px
    letterSpacing: 0px
  body-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  label-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  mono-sm:
    fontFamily: "Red Hat Mono"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
```

## Layout & Spacing

Mobile-first single-column Bento grid at `412px` frame width (centered `maxWidth: 480px` on desktop web per `AGENTS.md`) with `20px` outer horizontal padding and `12px–16px` card gutters on a `4px` base grid. Primary buttons and interactive rows enforce a minimum `56px` touch target height for effortless tapping by seniors. Add `112px` bottom scroll padding on screens with the floating navigation dock so lower Bento cards never hide behind the nav bar.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 20px
  2xl: 24px
  3xl: 32px
  touch-target: 56px
  floating-nav-clearance: 112px
```

## Elevation & Depth

Hierarchy relies on **tonal surface separation** (`#F5F6F3` canvas vs `#FFFFFF` and pastel Bento cards) and subtle `1px` hairline borders (`#EAECE8`) rather than heavy drop shadows. Floating navigation docks use a whisper-soft ambient shadow (`0 8px 24px rgba(22, 29, 27, 0.08)`) to float cleanly over scrolling content.

## Shapes

Generous, friendly curvature defines every Bento container: `24px` (`rounded-card`) for all primary Bento cards and camera preview frames, `16px` (`rounded-md`) for pastel icon squares, and `9999px` (`rounded-full`) for pill buttons, status chips, and segmented toggles.

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 16px
  lg: 20px
  card: 24px
  full: 9999px
```

## Button Specifications

All primary actions and interactive buttons use `9999px` pill geometry and a minimum height of `56px`:

- **Primary Brand CTA (Deep Forest Pine)**: `#2A4E46` background, `#FFFFFF` text (`label-lg` 16–18px semibold), `minHeight: 56px`, full-width or flex-fill pill (e.g., `"Start Guided Walk"`).
- **Onboarding Get Started Pill**: `#FFFFFF` surface pill, `#161D1B` text, `minHeight: 60px`, containing a `44px` circular `#1C2321` right-aligned arrow badge (`#FFFFFF` icon).
- **Export / High-Contrast CTA (Dark Charcoal)**: `#1C2321` background, `#FFFFFF` text, `minHeight: 56px` pill (e.g., `"Download Doctor PDF"`).
- **Secondary Outlined Pill**: `#FFFFFF` background, `1px solid #EAECE8` hairline border, `#161D1B` text, `minHeight: 56px` pill (e.g., `"Share with Doctor"`).
- **Assistant Action Pill**: Soft `#F5F6F3` or `#FFFFFF` pill with leading icon (`"Listen Aloud"`), `minHeight: 44px–56px`.
- **Floating Quick Check-In Button**: Centered `56px–60px` circular `#2A4E46` button with `#FFFFFF` `+` icon inside the floating bottom nav dock.
- **Segmented Pill Toggle**: Outer `#FFFFFF` or `#EAECE8` pill track containing equal-width `9999px` segments; active segment uses `#1C2321` fill with `#FFFFFF` text.

## Motion & Micro-interaction

Transitions are gentle, unhurried, and strictly limited to `transform`, `opacity`, and color changes. Nothing flashes or loops anxiously.

```yaml
motion:
  state-change:
    duration: 150ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 280ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

- **Tone**: Warm, respectful, calm, and reassuring—written for 65+ Indian seniors and family caregivers (e.g., `"Namaste, Ramesh"`, `"Baseline Steady"`).
- **Strict Non-Diagnostic Wording**: Never use medical diagnoses, clinical predictions, or alarming language (never say `"dementia detected"`, `"diagnosis"`, `"diagnosed"`, `"fall predictor"`, or `"predicts falls"`). Always use preventive wellness terms: `"Mobility & Cognitive Wellness Index"`, `"Personal Baseline"`, `"baseline trend"`, and `"Share with Doctor"`.
- **Action Labels**: Clear verb-first labels (`"Get Started"`, `"Start Guided Walk"`, `"Listen Aloud"`, `"Share with Doctor"`, `"Download Doctor PDF"`).

## Components (Stitch Reference)

Component implementations live in the Stitch project (`projects/8952054064936243269`) as HTML sticker sheet files in `components/`:

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
