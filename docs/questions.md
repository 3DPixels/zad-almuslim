I reviewed the recent changes you made to the project and have several detailed questions about the implementation, design choices, and architecture.

### Instructions for Your Response
1. **Do not skip or dismiss any question.** Every bullet and sub-question below is important—please answer all of them thoroughly.
2. **Create a documentation file:** Write all of these explanations into a well-organized Markdown file inside the `docs/` folder (e.g., `docs/architecture_and_changes_qa.md`) so I can read through them easily.
3. **Add code comments (only code edit requested):** Add clear explanatory comments beside every variable/field declared in or passed to the cubits and models (see `PrayerTimesCubit` #6). Do **not** change any logic or implement the off-topic notification question at the end.

---

### 1. `ScheduleFingerprint`
1. **Date formatting helper (`yyyy-MM-dd`):** Why do we need to parse/format the date to `yyyy-MM-dd` when saving, and why is there a dedicated helper function for this that is also reused in `NotificationScheduler`?
2. **`isStillValid` parameter:** Why do you pass `DateTime now` into `isStillValid` instead of just calling `DateTime.now()` inside the function?
3. **UTC, DST, and `DateTime` mechanics:** Please break down every part of this:
   - What do the abbreviations **UTC** and **DST** mean, and what is the "23h/25h day" concept?
   - Why are we constantly converting to/from UTC or parsing dates this way? What is Dart's default `DateTime` timezone (local or UTC)?
   - How does `DateTime.parse` know that a date string is formatted as `yyyy-MM-dd` and not `yyyy-dd-MM`?
   - What do the phrases *"DST day-shift/duplicate bug"* and *"Use calendar-day construction so DST transitions never duplicate or skip a day"* mean?
   - Why is writing `final date = now.add(Duration(days: i));` wrong? Aren't we simply adding a duration of `i` days to the date?
4. **`Equatable`:** What is the purpose of using `Equatable` on this class?

---

### 2. `CacheService`
1. **Store abstractions & `@visibleForTesting`:**
   - I assume you created `InMemoryStore` for unit testing, but why did you also introduce `_KeyValueStore` and `_SharedPrefsStore` just to wrap `SharedPreferences` methods that are already simple?
   - Can you explain the syntax and purpose of `@visibleForTesting` (which I noticed in the code)?
2. **`const` vs. non-`const` keys:** Why were some cache keys declared as `const` while others were not?

---

### 3. `NotificationService`
1. **Timezone refresh, fallbacks, and `flutter_timezone`:**
   - Why do we need to refresh the timezone, and what do "travel" and "OEM aliases" mean in this context?
   - What does `flutter_timezone` actually do under the hood?
   - What happens inside the `catch` block—does it fall back to UTC with zero offset?
   - What does `tz.getLocation('UTC')` actually return?

---

### 4. `NotificationScheduler`
1. **Injected test seams (`_nowProvider` and `_distanceBetween`):**
   - What are `_nowProvider` and `_distanceBetween`, and why are they passed through the constructor instead of just calling `DateTime.now()` and the distance function directly?
   - Did you add these solely for unit testing? If so, do developers usually leave test seams like this in production code, or are they removed later?
   - Why do unit tests need them injected like this—do `DateTime.now()` or external packages not behave reliably in tests?
2. **Async queue (`_operationQueue` and `_enqueue`):**
   - What do you think of `_operationQueue` and the `_enqueue` function? Is this a good approach, or are there more efficient/direct ways to serialize async operations?
   - Since this was my first time managing a queue and using a `Completer`, I'm not sure if I used it properly—specifically reassigning `_operationQueue = _operationQueue.then((_) ...)`. Did I implement that correctly?
3. **Pre-scheduling checks:** In the updated code, before scheduling notifications, it always checks the timezone and retrieves the calculation method (which the old code didn't do). Does this negatively affect performance or execution time, and are both checks strictly necessary to avoid bugs?
4. **Post-increment ID syntax (`prayerIdCounter++`):**
   - Why did you change `id: prayerIdCounter++` to `final id = prayerIdCounter++;` and then pass `id: id` (and the same for `morningId`)?
   - Doesn't `prayerIdCounter++` increment before the ID is registered—meaning the first ID would be `1001` instead of `1000`? Or does post-increment assign the current counter value to `id` first and then increment `prayerIdCounter` by 1?
   - If it assigns first and increments second, didn't my previous inline `id: prayerIdCounter++` syntax already work the exact same way?

---

### 5. `PrayerTimesCubit`
1. **Constructor:** I don't understand its constructor at all—neither why it is structured that way nor the Dart syntax used. Please explain it line by line.
2. **`_fetchToken` logic:** Explain how the `_fetchToken` mechanism works and what race conditions it prevents.
3. **Repeated cancellation checks:** You wrote `if (isClosed || token != _fetchToken) return;` multiple times inside `_fetchGpsLocation`. Should we extract this into a helper function, or is keeping it inline better? Also, are all of those checks actually necessary?
4. **Complete block-by-block walkthrough:** Walk me through **every function** in `PrayerTimesCubit` block by block. Explain what each block does, what data is passed between functions, and why—without skipping any details. In particular, clarify:
   - Why values like `isManualRefresh`, `UserLocation`, `initialState`, `nextState`, and `calculationMethod` are passed around across multiple methods.
   - Exactly when and why `calculatePrayers` is called.
   - How `onAppResumed` works and how it interacts with the rest of the cubit.
5. **Background hangups, timeouts, and app resume behavior:**
   - I asked you to consider cases where leaving the app while fetching or scheduling could cause hangups or leave the app stuck in a loading state—is that actually a real concern we need to guard against?
   - For context, I only brought it up because I noticed once that when I reopened the app, the location-fetching spinner was stuck until I manually refreshed. I'm not sure if that was caused by backgrounding or because, at the time, I didn't have Dart `Future.timeout()` wrappers on both location and geocoding (I only had `timeLimit` in `LocationSettings`).
   - Also, if the app is mid-fetch and goes to the background, when the user returns, does execution resume where it left off inside that same function, or does it trigger and continue via `onAppResumed`, or both?
6. **Add variable comments to cubits and models:** Please add inline comments beside every variable/field declared in or passed to the cubits and models so I know why each one exists (for example, why `countryCode` is in `UserLocation`, why `isManualRefresh` / `force` exists in multiple places, etc.).

---

### 6. `HomePage`
1. **Lifecycle observer & KeepAlive:**
   - Explain how the `WidgetsBindingObserver` setup works on this page.
   - Did I implement the code for keeping this page alive (`AutomaticKeepAliveClientMixin`) correctly?
   - Is keeping `HomePage` alive the right architectural approach here (given that it preserves the countdown timer and avoids re-running initialization functions every time the page loads)?

---

### 7. `TimeRemainingContainer`
1. **`_notifyCompletionSafely`:** Why did you introduce `_notifyCompletionSafely`? Was the way I was triggering completion previously unsafe?

---

### 8. Global / Cross-Cutting Questions (Services, Cubits, and UI)
Please cover these across all services, cubits (`PrayerTimesCubit`, settings cubits, etc.), and UI widgets in the `docs/` Markdown file:
1. **Function lifecycle & arguments:** Why and when each function is called, and why each argument is passed to it (what it contains and how it is used).
2. **`listenWhen` & `buildWhen` logic:** Explain the `listenWhen` and `buildWhen` conditions used for each cubit in the UI.
3. **Variable reference:** What every variable/field represents and why it is used in its respective class.
4. **Unit-testability patterns in production code:** Some classes, constructors, and cubits seem written specifically to accommodate unit tests (for example, having nullable parameters or dependencies passed into the constructor). Should they remain like this in production code, or not? Why do unit tests require this structure? (It currently makes the classes harder to read because I keep wondering why certain values are nullable or passed in at all.)

---

### 9. Off-Topic Curiosity (Do NOT Implement)
One of my testers asked if it's possible for prayer time notifications to replace each other when a new one arrives—for example, if the *Fajr* notification hasn't been dismissed and *Shuruq* arrives later, *Shuruq* completely removes/replaces the *Fajr* notification instead of appearing alongside it.

The only idea that came to mind was giving them the same notification ID, though I don't think that's possible when pre-scheduling multiple future notifications at once. **Please do not implement this**—I'm just curious if there is a way to achieve this behavior in Flutter local notifications.