# Android Boot Receiver (`SafeNotificationBootReceiver.kt`) & `AndroidManifest.xml`

**Key Files:**
- `android/app/src/main/kotlin/com/ammarismail/zad_almuslim/SafeNotificationBootReceiver.kt`
- `android/app/src/main/AndroidManifest.xml`

---

## 1. Overview: What It Does, Takes & Produces

- **Problem it solves:** Android clears all `AlarmManager` alarms whenever a phone powers off or an app APK is updated. `flutter_local_notifications` listens for boot/update broadcasts using `ScheduledNotificationBootReceiver` and re-schedules every alarm stored in `SharedPreferences("scheduled_notifications")`. Because the plugin does **not** filter out timestamps already in the past, any prayer or Azkar alarm that elapsed while the phone was powered off gets registered with `AlarmManager` in the past—causing Android to fire all overdue notifications simultaneously right after boot (or when the OS wakes the app).
- **What `SafeNotificationBootReceiver` does:** Intercepts those boot/update broadcasts *before* `ScheduledNotificationBootReceiver` runs, removes expired one-shot zoned notifications (`triggerMillis <= now`) from `SharedPreferences`, commits the cleaned list synchronously, and then delegates to `ScheduledNotificationBootReceiver`.
- **What it takes:** `(context: Context, intent: Intent?)` delivered by Android OS when a matching broadcast action fires.
- **What it produces:**
  - Updated `SharedPreferences("scheduled_notifications")` containing only future one-shot alarms (plus any repeating/non-zoned items).
  - Re-registered future alarms in `AlarmManager` via `ScheduledNotificationBootReceiver().onReceive(context, intent)` (with Logcat diagnostics under tag `SafeNotifBootReceiver`).

---

## 2. Line-by-Line Explanation: `AndroidManifest.xml`

In `android/app/src/main/AndroidManifest.xml`:

1. **Permission (line 8):**
   ```xml
   <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
   ```
   Allows the app to receive `BOOT_COMPLETED` after the user unlocks/boots the device.

2. **Receiver registration (lines 33–45):**
   ```xml
   <receiver android:exported="false"
       android:name=".SafeNotificationBootReceiver">
       <intent-filter>
           <action android:name="android.intent.action.BOOT_COMPLETED" />
           <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
           <action android:name="android.intent.action.QUICKBOOT_POWERON" />
           <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
       </intent-filter>
   </receiver>
   ```
   - `android:exported="false"`: Prevents external apps from spoofing/sending broadcasts directly to this receiver; only Android system broadcasts can invoke it.
   - `android:name=".SafeNotificationBootReceiver"`: Resolves relative to the app package (`com.ammarismail.zad_almuslim.SafeNotificationBootReceiver`) and replaces `ScheduledNotificationBootReceiver` as the direct manifest target so the plugin never runs unpruned.
   - `BOOT_COMPLETED`: Fires after a normal device cold boot/restart.
   - `MY_PACKAGE_REPLACED`: Fires right after the app updates (Store/APK install), because Android cancels an app's existing alarms during package replacement.
   - `android.intent.action.QUICKBOOT_POWERON` & `com.htc.intent.action.QUICKBOOT_POWERON`: Fired by OEM devices that use fast-boot instead of a full cold boot.

---

## 3. Line-by-Line Walkthrough: `SafeNotificationBootReceiver.kt`

### Package & Imports (lines 1–11)
- `package com.ammarismail.zad_almuslim`: Matches the Android namespace in `android/app/build.gradle.kts` so `.SafeNotificationBootReceiver` resolves cleanly.
- `BroadcastReceiver`, `Context`, `Intent`: Core Android components needed to handle system broadcasts and access `SharedPreferences` without starting Flutter or a UI activity.
- `Log`: Writes diagnostic messages under tag `SafeNotifBootReceiver` (`adb logcat -s SafeNotifBootReceiver`).
- `com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver`: The plugin's built-in boot receiver invoked *after* pruning finishes.
- `org.json.JSONArray`: Built-in Android JSON array parser matching the JSON array serialized by Gson inside `flutter_local_notifications`.
- `java.time.LocalDateTime`, `ZoneId`, `ZonedDateTime`: Standard Java 8 time APIs (available across all supported Android versions via `coreLibraryDesugaring`, enabled in `android/app/build.gradle.kts`) used to interpret the plugin's local date-time + IANA timezone string identically to the plugin.

### Class Declaration & Companion Constants (lines 20–29)
- `class SafeNotificationBootReceiver : BroadcastReceiver()`: Instantiated directly by Android whenever a matching broadcast arrives.
- `TAG = "SafeNotifBootReceiver"`: Logcat tag for debugging and verifying pruning counts.
- `PREFS_NAME = "scheduled_notifications"` & `PREFS_KEY = "scheduled_notifications"`: Exact `SharedPreferences` file name and key read/written by `FlutterLocalNotificationsPlugin.java`.
- `ACTION_QUICKBOOT_POWERON` / `ACTION_HTC_QUICKBOOT_POWERON`: String constants for OEM quick-boot actions not exposed in `Intent.*`.

### `onReceive(context: Context, intent: Intent?)` (lines 34–47)
1. `val action = intent?.action ?: return`: Defensive guard—ignores null intents or missing actions.
2. `isSupportedAction` check: Ensures we only proceed for the 4 supported boot/package-replace actions (`ACTION_BOOT_COMPLETED`, `ACTION_MY_PACKAGE_REPLACED`, `ACTION_QUICKBOOT_POWERON`, `ACTION_HTC_QUICKBOOT_POWERON`).
3. `if (!isSupportedAction) return`: Exits cleanly for anything unexpected.
4. `pruneExpiredNotifications(context)`: Cleans expired one-shot alarms from disk first.
5. `ScheduledNotificationBootReceiver().onReceive(context, intent)`: Hands off to the plugin's native receiver so every remaining future notification is re-registered with `AlarmManager`.

### `pruneExpiredNotifications(context: Context)` (lines 53–110)
1. **Load cache:** Opens `context.getSharedPreferences("scheduled_notifications", Context.MODE_PRIVATE)` and reads `"scheduled_notifications"`. Exits immediately if `null` or blank.
2. **Initialize working variables:** Parses `JSONArray(rawJson)`, creates an empty `keptArray`, captures `nowMillis = System.currentTimeMillis()`, and initializes `removedCount = 0`.
3. **Loop over every cached `NotificationDetails` entry (`0 until scheduledArray.length()`):**
   - `val item = scheduledArray.optJSONObject(i) ?: continue`: Skips any null/non-object entry safely.
   - **Repeating guard (`isRepeating`):** Checks `!item.isNull("repeatInterval")`, `!item.isNull("repeatIntervalMilliseconds")`, and `!item.isNull("matchDateTimeComponents")`. Repeating entries roll forward automatically in the plugin, so they are copied directly to `keptArray`.
   - **Null-safe field check (`hasZonedTimestamp`):** Checks `!item.isNull("scheduledDateTime") && !item.isNull("timeZoneName")`. Using `!item.isNull(...)` before `getString(...)` is essential on Android because `org.json.JSONObject.optString()` returns the literal string `"null"` for JSON `null` values. Entries lacking zoned fields are kept untouched.
   - **Epoch comparison (`try/catch` per item):**
     - Parses `scheduledDateTime` (ISO local date-time, e.g., `"2026-12-02T15:10:00"`) with `LocalDateTime.parse(...)`.
     - Resolves `ZoneId.of(timeZoneStr)` (e.g., `"Africa/Cairo"`).
     - Converts `ZonedDateTime.of(localDateTime, zoneId).toInstant().toEpochMilli()` to UTC epoch milliseconds.
     - If `triggerMillis <= nowMillis`, increments `removedCount` and `continue`s (drops the entry from `keptArray`).
     - Any parse failure inside the inner `try/catch` logs a warning and **fails open** (keeps the entry) so a single corrupt entry never blocks remaining items.
4. **Synchronous commit (`if (removedCount > 0)`):**
   - Writes `keptArray.toString()` back to `PREFS_KEY` using `.commit()` (NOT `.apply()`). `.commit()` blocks until disk/in-memory write finishes so `ScheduledNotificationBootReceiver().onReceive(...)` immediately on the next line reads the pruned JSON.
5. **Outer `try/catch`:** Logs any unexpected error and falls through safely so boot handling never crashes.

---

## 4. Flowcharts

### Scenario A: Reboot / App Update Lifecycle

```mermaid
flowchart TD
    A["Phone shuts down (AlarmManager wiped) OR App APK updated"] --> B["Device powers back on / Update finishes"]
    B --> C["Android OS sends BOOT_COMPLETED / MY_PACKAGE_REPLACED / QUICKBOOT_POWERON"]
    C --> D["AndroidManifest.xml routes broadcast to .SafeNotificationBootReceiver"]
    D --> E{"intent.action matches 4 supported actions?"}
    E -- "No" --> F["Return early (ignore)"]
    E -- "Yes" --> G["pruneExpiredNotifications(context)"]
    G --> H["SharedPreferences now holds only future/repeating alarms"]
    H --> I["ScheduledNotificationBootReceiver().onReceive(context, intent)"]
    I --> J["FlutterLocalNotificationsPlugin.rescheduleNotifications(context)"]
    J --> K["Only future prayers & Azkar are re-registered with AlarmManager"]
```

### Scenario B: Per-Item Pruning Logic Inside `pruneExpiredNotifications`

```mermaid
flowchart TD
    A["Read JSON item at index i"] --> B{"Valid JSONObject?"}
    B -- "No" --> C["Skip"]
    B -- "Yes" --> D{"Has repeatInterval, repeatIntervalMilliseconds, or matchDateTimeComponents?"}
    D -- "Yes" --> E["Keep in keptArray"]
    D -- "No" --> F{"Has non-null scheduledDateTime AND timeZoneName?"}
    F -- "No" --> E
    F -- "Yes" --> G["Compute triggerMillis = ZonedDateTime(localDateTime, zoneId).toEpochMilli()"]
    G -- "Parse error" --> H["Log warning & fail-open -> Keep in keptArray"]
    G -- "Parsed OK" --> I{"triggerMillis <= nowMillis?"}
    I -- "Yes (Expired while powered off)" --> J["removedCount++ & Drop entry"]
    I -- "No (Still in future)" --> E
```
