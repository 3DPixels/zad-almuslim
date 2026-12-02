package com.ammarismail.zad_almuslim // Matches Android applicationId/namespace for manifest `.SafeNotificationBootReceiver`.

import android.content.BroadcastReceiver // Base Android class for listening to system broadcast intents (like boot completed).
import android.content.Context // Provides access to SharedPreferences and system services when the app UI is not running.
import android.content.Intent // Carries the broadcast action (BOOT_COMPLETED, MY_PACKAGE_REPLACED, etc.).
import android.util.Log // Android logger used for debug/warning diagnostics visible in `adb logcat`.
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver // Plugin's native boot receiver we delegate to after pruning expired alarms.
import org.json.JSONArray // Android's built-in JSON array parser for reading/writing the plugin's cached notification list.
import java.time.LocalDateTime // Represents the alarm's scheduled wall-clock date/time without timezone (matches plugin format).
import java.time.ZoneId // Resolves the stored IANA timezone identifier (e.g., "Africa/Cairo").
import java.time.ZonedDateTime // Combines LocalDateTime + ZoneId to compute the exact UTC epoch millisecond timestamp.

/**
 * Intercepts device-boot and app-update broadcasts BEFORE flutter_local_notifications
 * re-registers cached alarms with Android's AlarmManager.
 *
 * Without this receiver, turning a phone off across missed prayer times causes the plugin's
 * [ScheduledNotificationBootReceiver] to re-schedule past timestamps, and Android's AlarmManager
 * fires all overdue alarms simultaneously right after boot (or when the OS wakes the app).
 */
class SafeNotificationBootReceiver : BroadcastReceiver() { // Registered in AndroidManifest.xml in place of ScheduledNotificationBootReceiver.

    companion object {
        private const val TAG = "SafeNotifBootReceiver" // Logcat filter tag (`adb logcat -s SafeNotifBootReceiver`).
        private const val PREFS_NAME = "scheduled_notifications" // SharedPreferences file name used internally by flutter_local_notifications.
        private const val PREFS_KEY = "scheduled_notifications" // Key storing the JSON array of cached NotificationDetails objects.

        private const val ACTION_QUICKBOOT_POWERON = "android.intent.action.QUICKBOOT_POWERON" // Standard OEM fast-boot broadcast action.
        private const val ACTION_HTC_QUICKBOOT_POWERON = "com.htc.intent.action.QUICKBOOT_POWERON" // HTC/legacy OEM fast-boot broadcast action.
    }

    /**
     * Entry point invoked by Android when boot finishes or the app package is updated.
     */
    override fun onReceive(context: Context, intent: Intent?) { // `context` is valid for prefs access; `intent` holds the triggering action.
        val action = intent?.action ?: return // Exit early if Android delivered an intent without an action string.
        val isSupportedAction =
            action == Intent.ACTION_BOOT_COMPLETED || // Cold boot / restart finished.
                action == Intent.ACTION_MY_PACKAGE_REPLACED || // App APK updated in place (OS clears AlarmManager on update).
                action == ACTION_QUICKBOOT_POWERON || // Fast power-on used by some Android devices.
                action == ACTION_HTC_QUICKBOOT_POWERON // HTC fast power-on variant.

        if (!isSupportedAction) return // Ignore any unexpected broadcast action.

        pruneExpiredNotifications(context) // Strip overdue one-shot alarms from disk BEFORE the plugin reads them.
        ScheduledNotificationBootReceiver().onReceive(context, intent) // Delegate remaining future/repeating alarms to the plugin's receiver.
    }

    /**
     * Loads cached notifications from SharedPreferences, removes one-shot zoned alarms
     * whose trigger instant is already `<= now`, and commits the cleaned list synchronously.
     */
    private fun pruneExpiredNotifications(context: Context) {
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) // Open the plugin's private alarm cache file.
            val rawJson = prefs.getString(PREFS_KEY, null) // Read serialized JSON array string (null if nothing was scheduled).
            if (rawJson.isNullOrBlank()) return // Nothing cached; exit immediately.

            val scheduledArray = JSONArray(rawJson) // Parse the JSON string into a mutable indexable array.
            val keptArray = JSONArray() // Collects only non-expired (or repeating) notifications to write back.
            val nowMillis = System.currentTimeMillis() // Capture current wall-clock UTC epoch time in milliseconds.
            var removedCount = 0 // Track how many overdue alarms were dropped so we avoid unnecessary disk writes.

            for (i in 0 until scheduledArray.length()) { // Iterate over every cached notification entry.
                val item = scheduledArray.optJSONObject(i) ?: continue // Safely read JSON object; skip if malformed/null.

                // Repeating alarms (interval or matchDateTimeComponents) roll forward automatically in the plugin, so always keep them.
                val isRepeating =
                    !item.isNull("repeatInterval") || // Hourly/daily fixed RepeatInterval.
                        !item.isNull("repeatIntervalMilliseconds") || // Custom interval repeat.
                        !item.isNull("matchDateTimeComponents") // Calendar-component recurrence (e.g., match time daily).

                if (isRepeating) {
                    keptArray.put(item) // Preserve repeating notification unchanged.
                    continue // Move to next cached entry.
                }

                // Guard with !isNull() before optString() because Android's JSONObject converts JSON `null` to literal "null".
                val hasZonedTimestamp =
                    !item.isNull("scheduledDateTime") && !item.isNull("timeZoneName")

                if (!hasZonedTimestamp) {
                    keptArray.put(item) // Not a zoned notification (or missing fields); keep safely without guessing.
                    continue // Move to next cached entry.
                }

                try {
                    val dateTimeStr = item.getString("scheduledDateTime") // ISO-8601 LocalDateTime string written by flutter_local_notifications.
                    val timeZoneStr = item.getString("timeZoneName") // IANA timezone string (e.g., "Africa/Cairo" or "UTC").

                    val localDateTime = LocalDateTime.parse(dateTimeStr) // Parse calendar date & time without timezone offset.
                    val zoneId = ZoneId.of(timeZoneStr) // Resolve timezone rules (including DST offsets for that region).
                    val triggerMillis = ZonedDateTime.of(localDateTime, zoneId) // Bind local time to its timezone.
                        .toInstant() // Convert to an unambiguous UTC instant.
                        .toEpochMilli() // Extract epoch milliseconds for comparison against nowMillis.

                    if (triggerMillis <= nowMillis) { // Check if the scheduled prayer/Azkar time already passed while powered off.
                        removedCount++ // Count skipped expired notification.
                        continue // Drop it so AlarmManager never fires it after boot.
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Keeping unparseable notification at index $i: ${e.message}") // Fail open on bad item format.
                }

                keptArray.put(item) // Scheduled time is still in the future (or unparseable), so keep it for re-registration.
            }

            if (removedCount > 0) { // Only write back to SharedPreferences if at least one expired alarm was removed.
                prefs.edit() // Begin editing the plugin's SharedPreferences file.
                    .putString(PREFS_KEY, keptArray.toString()) // Replace cache with only non-expired alarms.
                    .commit() // Write synchronously (NOT apply()) so ScheduledNotificationBootReceiver immediately reads the cleaned data.
                Log.i(TAG, "Pruned $removedCount expired notification(s) before boot reschedule.") // Helpful confirmation in Logcat.
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to prune expired notifications; falling back to default behavior", e) // Never block boot or crash receiver.
        }
    }
}
