# How Location Search Works (Beginner-Friendly Guide)

This guide explains the search code at the bottom of [`lib/data/repos/preset_locations_repo.dart`](../lib/data/repos/preset_locations_repo.dart) in plain English, step by step, with no prior Dart experience assumed.

---

## 1. The Core Idea: Why Use an "Index"?

Imagine you have a notebook with **1,029 cities** written in it. Some names have capital letters (`Cairo`), Arabic hamzas (`أسيوط`, `إسكندرية`), taa marbuta (`القاهرة`), alef maksura (`مرسى مطروح`), or extra nicknames/aliases (`Mecca`, `البحيرة`, `شبرا الخيمة`).

When a user types in the search box, Flutter calls `PresetLocationsRepo.search(text)` **on every single keystroke**:
- Types `ب` → `search("ب")` runs
- Types `ن` → `search("بن")` runs
- Types `ى` → `search("بنى")` runs
- ...and so on!

### Without an index (the slow way)
Every single time the user presses **one key**, the app would have to clean up (normalize) **all 158 countries and all 1,029 cities + their aliases from scratch** using regular expressions. Typing an 8-letter city name would clean the entire list **8 separate times**.

### With our precomputed index (the fast way)
1. The **very first time** the user searches, the app cleans every country and city name **once** and saves the clean versions in memory (like making a clean cheat sheet).
2. On **every keystroke after that**, the app only cleans the **one short word the user typed**, then checks if that word appears inside the cheat sheet.

Result: **Zero regex work on the catalog per keystroke** — searching 1,029 cities takes **less than a millisecond**.

---

## 2. Visual Overview of the Flow

```mermaid
flowchart TD
    A["User types in search box (e.g. 'بنى سويف')"] --> B["PresetLocationsRepo.search('بنى سويف')"]
    B --> C["Clean ONLY the user's text once<br/>'بنى سويف'.normalizeArabic() → 'بني سويف'"]
    C --> D{"Is query empty?"}
    D -- "Yes" --> E["Return empty list []"]
    D -- "No" --> F{"First search since app opened?"}
    F -- "Yes (runs ONCE)" --> G["_buildSearchIndex()<br/>Pre-clean all 158 countries & 1,029 cities"]
    G --> H["Loop through cached _searchIndex"]
    F -- "No (already cached)" --> H
    H --> I["Check country.terms.contains(query)<br/>(only 158 checks total)"]
    I --> J["Loop each city in that country"]
    J --> K{"city.terms.contains(query)?"}
    K -- "Yes" --> L["Add to cityMatches (top priority)"]
    K -- "No, but country matched" --> M["Add to countryOnlyMatches (shown after)"]
    K -- "Neither matched" --> N["Skip"]
    L --> O["Return [...cityMatches, ...countryOnlyMatches]"]
    M --> O
```

---

## 3. Line-by-Line Breakdown of the Code

### Part A: The Two "Box" Blueprints (`typedef` & Records)

```dart
typedef _IndexedCity = ({PresetLocationMatch match, String terms});
typedef _IndexedCountry = ({String terms, List<_IndexedCity> cities});
```

Let's unpack every piece of this:

- **What is the leading underscore `_`?**
  In Dart, putting `_` at the start of a name (`_IndexedCity`, `_searchIndex`, `_joinNormalized`) means **private to this file**. Other files in your app can't see or accidentally use it — it's just an internal helper.
- **What is `({ ... })`?**
  In Dart, this is called a **Record**. Think of it as a lightweight, tiny box with named slots — instead of writing a whole 20-line `class` just to group two values together, you just write `({PresetLocationMatch match, String terms})`.
- **What is `typedef`?**
  `typedef` simply gives a **nickname** to a type so the code stays short and readable.
  - **`_IndexedCity`** is a box holding 2 things:
    1. `match`: the real `PresetLocationMatch(country, city)` object that the UI displays if this city matches.
    2. `terms`: one pre-cleaned string containing all searchable names of that city (Arabic name, English name, aliases).
  - **`_IndexedCountry`** is a box holding 2 things:
    1. `terms`: one pre-cleaned string containing all searchable names of that country.
    2. `cities`: the list of `_IndexedCity` boxes belonging to that country.

**Why group cities inside `_IndexedCountry`?**
Suppose Egypt has 38 cities. By grouping them under Egypt's `_IndexedCountry`, we check `"does Egypt match the query?"` **only once** instead of 38 times! Across the whole world, that's **158 country checks** instead of **1,029**.

---

### Part B: Building the Cheat Sheet Lazily (`static final`)

```dart
static final List<_IndexedCountry> _searchIndex = _buildSearchIndex();
```

- **`static`**: Belongs to `PresetLocationsRepo` itself, so there is only **one** shared index for the whole app.
- **`final`**: Once built, it is locked in memory and **never rebuilt** again while the app is open.
- **Lazy initialization (built-in Dart magic!)**: Even though `= _buildSearchIndex()` is written right there, Dart **does NOT run it when the app starts**. Dart waits until the **exact first time** code actually reads `_searchIndex` (i.e., when a user types their first letter in the search bar).
  - If a user uses GPS and never searches manually, `_searchIndex` is **never built** — it takes **0 RAM and 0 startup time**.

---

### Part C: How `_buildSearchIndex()` Fills the Boxes

```dart
static List<_IndexedCountry> _buildSearchIndex() {
  return [
    for (final country in countries)
      (
        terms: _joinNormalized([country.nameAr, country.nameEn, ...country.aliases]),
        cities: [
          for (final city in country.cities)
            (
              match: PresetLocationMatch(country: country, city: city),
              terms: _joinNormalized([city.nameAr, city.nameEn, ...city.aliases]),
            ),
        ],
      ),
  ];
}
```

Two neat Dart shortcuts are used here:

1. **Spread operator (`...`)**
   Look at `[country.nameAr, country.nameEn, ...country.aliases]`.
   Suppose United Kingdom has:
   - `nameAr`: `'المملكة المتحدة'`
   - `nameEn`: `'United Kingdom'`
   - `aliases`: `['UK', 'بريطانيا']`

   The `...` unpacks the `aliases` list into the outer list so you get **one flat list**:
   ```dart
   ['المملكة المتحدة', 'United Kingdom', 'UK', 'بريطانيا']
   ```
   *(Without `...`, you'd end up with a list trapped inside another list.)*

2. **Collection `for` (`[ for (final x in list) ... ]`)**
   This is just a shorter way to create a list by looping. Writing:
   ```dart
   return [
     for (final country in countries) (terms: ..., cities: ...),
   ];
   ```
   does the exact same thing as:
   ```dart
   final result = <_IndexedCountry>[];
   for (final country in countries) {
     result.add((terms: ..., cities: ...));
   }
   return result;
   ```
   It's purely cleaner to read.

---

### Part D: Gluing Terms Together (`_joinNormalized` & `'\u0000'`)

```dart
static String _joinNormalized(Iterable<String> terms) =>
    terms.map((t) => t.normalizeArabic()).join('\u0000');
```

Let's trace this on **Cairo**:
1. Input list: `['القاهرة', 'Cairo', 'القاهرة الجديدة', 'شبرا الخيمة', 'حلوان', 'New Cairo', 'Helwan']`
2. `.map((t) => t.normalizeArabic())` runs `normalizeArabic()` on each item:
   - Lowercases English (`'Cairo'` → `'cairo'`)
   - Removes Arabic diacritics/tashkeel (`'عُمان'` → `'عمان'`)
   - Unifies Alef (`أ إ آ ٱ` → `ا`), Taa Marbuta (`ة` → `ه`), Alef Maksura (`ى` → `ي`)
   - Result: `['القاهره', 'cairo', 'القاهره الجديده', 'شبرا الخيمه', 'حلوان', 'new cairo', 'helwan']`
3. `.join('\u0000')` glues all of them into **one single string**, placing an invisible **null character (`\u0000`)** between each name:
   ```text
   "القاهره\0cairo\0القاهره الجديده\0شبرا الخيمه\0حلوان\0new cairo\0helwan"
   ```

**Two common beginner questions here:**

- **Why glue them into one string instead of keeping a `List<String>`?**
  Checking `city.terms.contains(query)` is **one single fast check** instead of starting a third inner loop over every alias.
- **Why use `'\u0000'` instead of a normal space `' '`?**
  Imagine if you glued `'Cairo'` and `'Helwan'` with a space: `"cairo helwan"`. If a user accidentally typed `"ro he"`, `.contains("ro he")` would say **YES** even though neither word contains `"ro he"`!
  A keyboard can **never** type `\u0000`, so `\u0000` acts like a solid brick wall between terms — a search can only ever match **inside** one real name or alias, never across two different ones.

---

### Part E: What Happens When the User Types (`search`)

```dart
static List<PresetLocationMatch> search(String rawQuery) {
  final query = rawQuery.normalizeArabic();
  if (query.isEmpty) return const [];

  final cityMatches = <PresetLocationMatch>[];
  final countryOnlyMatches = <PresetLocationMatch>[];

  for (final country in _searchIndex) {
    final countryMatched = country.terms.contains(query);
    for (final city in country.cities) {
      if (city.terms.contains(query)) {
        cityMatches.add(city.match);
      } else if (countryMatched) {
        countryOnlyMatches.add(city.match);
      }
    }
  }

  return [...cityMatches, ...countryOnlyMatches];
}
```

Let's walk through two real user examples!

#### Example 1: User types `"بنى سويف"` (with `ى`)
1. `query = "بنى سويف".normalizeArabic()` → becomes **`"بني سويف"`** (`ى` turns into `ي`).
2. `query.isEmpty` is `false`, so we continue.
3. We loop through `_searchIndex`:
   - For Egypt: `country.terms` is `"مصر\0egypt"`. Does it contain `"بني سويف"`? **No** (`countryMatched = false`).
   - Inside Egypt's cities, we reach Beni Suef whose `city.terms` is `"بني سويف\0beni suef"`. Does it contain `"بني سويف"`? **YES!** → Added to `cityMatches`.
4. Returns `[Beni Suef, Egypt]`.

#### Example 2: User types `"مصر"` (a country name)
1. `query` becomes `"مصر"`.
2. For Egypt: `country.terms.contains("مصر")` is **YES** (`countryMatched = true`).
3. None of Egypt's cities have `"مصر"` in their city name, so all 38 Egyptian cities go into `countryOnlyMatches`.
4. Returns all 38 Egyptian cities!

#### Why keep TWO lists (`cityMatches` and `countryOnlyMatches`)?
Think about someone typing **`"تونس"`** (which is both the country *Tunisia* AND the capital city *تونس العاصمة*):
- `تونس العاصمة` matches `city.terms` → goes into **`cityMatches`** (shown **#1 at the very top!**).
- All the other Tunisian cities (Sfax, Sousse, Kairouan, ...) only matched `country.terms` → go into **`countryOnlyMatches`** (shown right below it).
- At the end, `[...cityMatches, ...countryOnlyMatches]` combines both lists so exact city matches always appear first.

---

## 4. Quick Dart Glossary (Cheat Sheet)

| Syntax / Term | Plain-English Meaning |
| :--- | :--- |
| `_name` | Leading underscore = **private** (only usable inside this `.dart` file). |
| `typedef` | Gives a short nickname to a data type. |
| `({Type a, Type b})` | **Record** — a lightweight unnamed bundle of fields (like a mini-object). |
| `static` | Shared by the whole class (only 1 copy exists in memory). |
| `final` | Assigned once and never changes afterward. |
| **Lazy** (`static final`) | Not calculated at app launch; calculated once on first use, then cached. |
| `Iterable<String>` | Anything you can loop over that gives `String`s (like a `List<String>`). |
| `.map((t) => ...)` | Transforms every item in a collection into a new item. |
| `=>` | Arrow shorthand for a 1-line function that returns a value. |
| `...list` | **Spread operator** — unpacks all items of `list` into a surrounding list. |
| `'\u0000'` | The invisible null character, used as a safe wall between joined terms. |
| `.contains(query)` | Fast built-in check: returns `true` if `query` appears anywhere inside the string. |
