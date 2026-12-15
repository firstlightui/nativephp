---
title: Firstlight Chip Bar design
description: Contract and native peek for a horizontally scrolling row of picker chips.
status: approved
sources:
  - spec/reference/catalogue-boundary.md
  - src/Elements/Select.php
  - src/Elements/DatePicker.php
---

# Firstlight Chip Bar Design

Date: 2026-12-15

Status: approved by wojt on 2026-12-15 ("Build it.")

## Objective

A bill sheet shows its date of service, provider, fee schedule and referral
as picker chips in a `<native:scroll-view horizontal>`. People miss the chips
past the screen edge. The app animated `auto-scroll-to` from PHP with
`native:poll`, which jumps twice under Reduce Motion on iOS and, on both
platforms, scrolls back after the user has dragged the row.

## Catalogue boundary amendment

A row of Firstlight picker chips is a semantic control in the catalogue: it
owns how its chips present, its accessibility name and its overflow hint.
It accepts only Select and Date Picker, always as chips. A horizontal row of
arbitrary content stays Mobile UI's `<native:scroll-view>`, and a general
scroll peek remains a possible Mobile UI feature.

## Public API

```blade
<firstlight:chip-bar a11y-label="Bill details" :peek="$sheetOpenedAt">
    <firstlight:date-picker native:model="serviceDate" label="DOS" />
    <firstlight:select :options="$providers" native:model="provider" label="Provider" />
</firstlight:chip-bar>
```

## Decisions

1. Children are forced to chips rather than requiring `variant="chip"`; an
   explicit `variant="field"` is an error.
2. The peek is offset-based (up to 48 pt/dp) rather than index-based, and
   returns to the starting offset.
3. Reduced motion and assistive technology skip the peek; there is no jump
   substitute. A touch cancels the return.
4. Each token peeks at most once per process, so redraws never repeat it.
