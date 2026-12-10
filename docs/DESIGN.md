# Design direction

**Goal:** feel like an app Apple might ship in System Settings, calm, precise and trustworthy, rather than a "cleaner" app with alarming red numbers.

## Principles

1. **Native first.** Standard `NavigationSplitView`, grouped `Form`s, toolbar, Settings scene, `MenuBarExtra`. No custom chrome. It inherits light/dark mode, the user's accent color, Dynamic Type sizes and accessibility for free.
2. **One number per screen.** Each screen leads with a single large figure in SF Pro Rounded (available space, ready to clean, freed). Units are set smaller and secondary, so the eye lands on the number.
3. **Show, then act.** Sizes are always visible before anything is removed. The primary button reads "Clean" with the exact size beside it, and confirmation explains whether it's reversible.
4. **Quiet color.** Color carries meaning only: accent = used, orange = reclaimable, red only when the disk is above 92% full. Category icons use the System Settings–style gradient tiles.
5. **Gentle automation.** Reminders only fire when there's more than 500 MB to clear, low-space alerts at most once a day.

## Screens

- **Overview**: hero card with available space and a segmented capacity bar (used · reclaimable · free), then two cards (Ready to clean, Upkeep) and a free-space trend chart.
- **Clean Up**: categories grouped into "Safe to remove" and "Review before removing". Each row has a checkbox, icon tile, description and size, and expands to list individual items with Show in Finder. A bottom bar holds the selected total, the removal mode and the Clean button.
- **Schedule**: reminders, automatic cleaning, low-space alerts.
- **Menu bar**: a 320 pt panel with a usage ring, available space, a one-click Clean for safe categories, and shortcuts to the window and Settings. The menu bar icon can optionally show free space as text.
- **Settings**: open at login, Dock and menu bar visibility, removal mode, skip recently used items, Full Disk Access status.

## Motion

Numbers use `.numericText()` content transitions, bars and rings animate with `.smooth`, rows expand with `.snappy`. Nothing bounces except the success checkmark.
