# User Stories & End-to-End Scenarios

This directory documents every user-facing flow and edge case across **Location**, **Notifications**, and **Caching/Lifecycle** in **Zad Al-Muslim (`project_azkar`)**, including how the cubits, services, OS permissions, and UI interact with one another.

## Story Index

| File | Scope | Story IDs |
|---|---|---|
| [location_stories.md](./location_stories.md) | First-time onboarding, GPS permission/service states, offline geocoding fallbacks, manual city mode, stalled fetch recovery, calculation method & Hijri offset | `US-LOC-01` .. `US-LOC-12` |
| [notification_stories.md](./notification_stories.md) | Toggle flows, OS permission dialogs, 7-day rolling schedules, `ScheduleFingerprint` skip/invalidation, external permission revocation, reboot/update pruning, OEM guidance & 5-second test | `US-NOTIF-01` .. `US-NOTIF-11` |
| [caching_and_integration_stories.md](./caching_and_integration_stories.md) | Reinstall clean slate (`allowBackup="false"`), startup invariants, write-through storage queue, lifecycle/resume race guards, Azkar daily rollover | `US-CACHE-01` .. `US-INT-05` |

## Conventions Used
- **Preconditions:** Cached disk state (`CacheService` / `AzkarCacheService`), OS permission state, and network/GPS availability before the scenario starts.
- **Trigger & Flow:** Exact user actions, `BlocListener` triggers, and lifecycle callbacks (`initState`, `didChangeAppLifecycleState(resumed)`).
- **Expected UI & Cache State:** What the user sees on `HomePage` (`SummaryCard`, `OfflineBanner`, dialogs, `AppSnackBar`), `SettingsPage`, and what is persisted on disk.
- **Automated Coverage:** Which unit, widget, or live emulator integration test covers the story.
