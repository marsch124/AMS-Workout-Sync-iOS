# AMS Triathlon Training — Specification

> **Name note.** This app was called **Workout Sync** up to version 1.1 (72). From 1.2 (73) the shown name is **AMS Triathlon Training**. It is the same app: same bundle id `com.schabbauer.AMSWorkoutSync`, same URL scheme `amsworkoutsync://`, same repository. Source file names, the Xcode target and the Swift package still say "WorkoutSync" or "WorkoutCore". Where this document quotes a text the app shows, the quote is what the code says today (version 1.2 (73)); section 12.6 records the texts that were renamed in 1.2 and the places that keep the old word on purpose.

This document describes the app **as the code is today** (2.57 build 147, 25 December 2026; the "New in …" sections are later than sections 1 to 15 and win where they differ, the newest, "New in 2.57 (147)", at the end). Sections 1 to 15 were written for 1.2, where the plan lives in Excel; **from 2.0 the plan may instead live in the app — read the last section, "New in 2.0 (74)", beside every section that speaks of the workbook, Dropbox or waiting to sync.** **From 2.2 the app also runs on iPad and Mac and shares the plan through iCloud; sections 1.2 (iPhone only, portrait only) and 2 (the bottom bar) describe the iPhone, and the last section, "New in 2.2 (76)", describes the rest.** **From 2.3 the app can suggest changes by a fixed rule book, can ask Claude to pick among them (optional, off until a key is typed), and talks to two neighbour apps; the last section, "New in 2.3 (77)", describes them.** Where a code comment and the code disagree, the code wins. Every rule names the file that holds it. All examples are invented.

Source layout:

| Folder | Holds |
|---|---|
| `App/Sources` | the SwiftUI app (iPhone) |
| `Core/Sources/WorkoutCore` | the rules library (a Swift package): zip, xlsx, mapping, plan, writer, edits, extras, sync, stats, effort, load, zones |
| `Core/Sources/*` (other folders) | seven Mac command-line checks: `plan-dump`, `write-dump`, `sync-check`, `form-check`, `stats-dump`, `zones-dump`, `soak` |
| `Core/Tests/WorkoutCoreTests` | model tests (XCTest, eleven files) and one fixture workbook |
| `UITests` | UI tests and an invented fixture workbook |
| `tools` | parity checks against the older web app, icon scripts, export options |
| `project.yml` | XcodeGen project description |

---

## 1. What the app is for

### 1.1 Purpose

A training plan lives in an Excel workbook (`.xlsx`) in the user's Dropbox. The app:

1. reads the workbook and shows the week, the day, every session and some progress figures;
2. lets the user say what was done (a session as planned, a session with details, a missed session, a moved or swapped session, an extra workout the plan did not ask for);
3. writes that back **into the cells that already exist**, and nowhere else, keeping every other part of the workbook byte for byte as it was.

The plan is built for swim, bike, run, strength and mobility, with bricks (bike plus run) and a race. It is a triathlon plan, but the reader is generic: any workbook whose headings the mapping can recognise works (section 4).

### 1.2 Platform

| Item | Value | Source |
|---|---|---|
| Device | iPhone only (`TARGETED_DEVICE_FAMILY: "1"`) | `project.yml` |
| Orientation | Portrait only | `project.yml`, `Info.plist` |
| Minimum iOS | 17.0 | `project.yml`; `Core/Package.swift` also says macOS 14 for the Mac checks |
| Language | English only; dates are formatted with locale `en_GB`, time zone UTC | `Theme.swift` (`Dates`) |
| UI toolkit | SwiftUI, with Swift Charts on Progress | |
| Swift | `SWIFT_VERSION 5.0` for the app; package tools version 5.9 | |
| Category | `public.app-category.healthcare-fitness` | `project.yml` |
| Entitlement | HealthKit (read only; `com.apple.developer.healthkit` and an empty access list) | `AMSWorkoutSync.entitlements` |
| Permissions text | Calendar (full access), Camera, Health read, Health update (text required by Apple, nothing is written) | `project.yml` |
| Extras in Info | `ITSAppUsesNonExemptEncryption` false; `LSSupportsOpeningDocumentsInPlace` true; `UIFileSharingEnabled` false | |
| URL scheme | `amsworkoutsync` (used for the Dropbox sign-in return) | `Info.plist`, `Dropbox.swift` |

### 1.3 Where data lives

| Data | Where | Notes |
|---|---|---|
| The plan, results, extras, zones, test results | The workbook in Dropbox (or a read-only copy picked in Files) | The only record that counts. |
| Last workbook read successfully | `Application Support/workbook.xlsx` | Lets the app open offline. Overwritten on every successful read that is not from cache. |
| Waiting log ("the queue") | `Application Support/queue.json` | Logged on the phone, not yet in Dropbox. **The only copy** until it is sent. If it cannot be read, a copy is kept as `queue-unreadable.json`. |
| Photographs | `Application Support/photos/<id>.jpg` and `photos/index.json` | Never in the workbook, never in Dropbox. Included in the iPhone's own backup. |
| Move log | UserDefaults key `moveLog` | One record per moved session; at most 600 kept. |
| Which sessions had Health numbers used | UserDefaults key `healthFilled` | At most the last 800 ids. |
| Dropbox refresh token | Keychain, service `com.schabbauer.AMSWorkoutSync`, account `dropbox.refresh`, accessible after first unlock | Never in UserDefaults. |
| Other settings | UserDefaults: `dropboxPath`, `dropbox.account`, `workbookBookmark`, `workbookName`, `workbookReadAt`, `health.asked`, `health.enabled`, `log.showAllFields`, `calendar.enabled`, `calendar.start`, `calendar.allDay`, `calendar.id`, `calendar.events`, `calendar.count`, `calendar.lastSync` | |
| Calendar events | The iPhone Calendar app, in a calendar called "Training" | Section 9.7. |

From 2.0, once the plan has moved in, the plan itself is kept on the phone as well (`plan.json`, `plan-original.xlsx`, `backups/`, and spreadsheet copies in Documents; see P.6), and `plan.home`, `plan.switchedAt` and `plan.lastSpreadsheet` join the UserDefaults keys.

What is kept **only on the phone** and is not in the workbook: the waiting log, photographs, the move log (used by Progress "moved rather than lost"), the Health-used marks, the cached copy, the calendar memory, and all settings.

### 1.4 Dependencies

`WorkoutCore` (local package), `HealthKit`, `EventKit`, `PhotosUI`, `AuthenticationServices`, `CryptoKit`, `Security`, `Charts`, `Compression`. No third-party packages.

---

## 2. Navigation: the bottom bar and swiping

Source: `AMSWorkoutSyncApp.swift`.

### 2.1 Root

* `RootView` is a `TabView` in page style (`.tabViewStyle(.page(indexDisplayMode: .never))`) with four pages tagged `today`, `plan`, `progress`, `settings`. The pages are swiped between; there is no system tab bar.
* The keyboard does not move the layout (`ignoresSafeArea(.keyboard)`).
* A custom `BottomBar` sits in a bottom safe-area inset.
* The accent tint of the whole screen is the open page's colour: Today green, Sessions blue, Progress violet, Settings slate (section 11).

### 2.2 The bottom bar

> **2.50:** six tabs (Today, Sessions, Body, Coach, Progress, Settings) with marks of their pages; the side list on iPad and Mac is Today, Plan, Body, Coach, Progress, Settings, ⌘1…⌘6. See "New in 2.50 (138)" › 2.50.2. The table below is the 1.x bar.

Four equal cells, left to right:

| Id | Word | Glyph | Colour |
|---|---|---|---|
| `today` | Today | swim | Today green |
| `plan` | Sessions | bike | Plan blue |
| `progress` | Progress | run | Progress violet |
| `settings` | Settings | strength | Settings slate |

* Every glyph keeps its own colour whether open or not. The word is in the colour only when the tab is open, otherwise grey.
* The open tab fills its whole cell with its colour at 16 % opacity, from the top of the bar to the bottom of the phone.
* Each cell is at least 50 points tall; the bar has a 0.5 point top line and a bar material background.
* Tapping another tab animates (0.2 s ease) to it. **Tapping the tab already open** resets that tab's navigation path to its first screen (Today, Sessions, Settings; Progress has no path).
* Accessibility identifiers: `tab-today`, `tab-plan`, `tab-progress`, `tab-settings`.

### 2.3 App life

* On every return to the foreground (`scenePhase == .active`) the app calls `store.refresh()` and `HealthImport.readMorning()` (the night's numbers arrive while the app is closed).
* The Store is created once and shared through the environment.

---

## 3. The Store: what the app holds and how it behaves

Source: `Store.swift`.

### 3.1 Loading states

`Store.Phase`: `empty`, `loading`, `ready`, `failed(message)`.

* On start the queue is loaded, then the cached workbook (if any) is parsed as "from cache".
* Every screen shows `EmptyWorkbook` when there is no mapping yet (section 5.2).
* A read that fails keeps the old plan if there is one and sets `lastProblem`; if there is no plan the phase becomes `failed`.

### 3.2 Where the plan comes from

1. **Dropbox (normal).** `dropboxPath` is set (the file the user chose in the app's Dropbox browser) and Dropbox is connected. Refresh downloads the file through the Dropbox API and remembers its revision `rev`.
2. **Files (read only).** A workbook picked with the Files app is remembered as a security-scoped bookmark and read with a coordinated read (so Dropbox's provider hands over its current copy). A stale bookmark is renewed. This path can never write.
3. **Cache.** The last good copy.

`refresh()`:

* If Dropbox is connected and a path is set: **if the queue is not empty it calls `syncNow()` and returns** (it does not download separately). Otherwise it downloads, stores `rev` and the file name, and parses.
* Else if a bookmark exists: a background coordinated read, parsed on the main actor.
* Pull-to-refresh on Today and Sessions calls `refresh()`.

A successful (non-cache) parse: clears `lastProblem`, stamps `readAt`, and writes the bytes to the cache file. Every parse also tells the calendar to update (section 9.7).

`parse` builds, from one `Workbook`: the mapping (`Plan.mapping`), the plan (`Plan.build`), the extras (`Extras.read`), the zones (`Zones.read`). If no mapping is found the error is "Nothing in this workbook looks like a training plan."

**2.0:** when the plan lives in the app (`home == .app`) none of the three sources above is used: the plan is the book `plan.json`, `refresh()` does nothing, and nothing is downloaded. See P.1.

### 3.3 The displayed plan

`displayed = Sync.overlay(plan, queue)`: the sheet's plan with the waiting log laid over it, so what was just logged or moved shows at once (rules in 9.2). `view` is a `PlanView` of the displayed plan plus `allExtras`.

`allExtras` = waiting extras first (newest first), then the sheet's extras (already newest first). A waiting **correction** to a saved extra is not a row of its own: it is laid over the row it corrects (the last correction for that row wins) and that row is marked waiting.

### 3.4 "Today"

`store.today` is the phone's own calendar date as `YYYY-MM-DD` (`PlanView.todayKey`). In DEBUG builds `AMSWS_TODAY` overrides it (section 14).

### 3.5 Can the app write? — `canLog`

`canLog` is true when `dropboxPath != nil` **and** Dropbox is connected (a refresh token is in the Keychain). In DEBUG, `AMSWS_SHOW_BUTTONS` forces it true.

When `canLog` is false (not connected, or connected but no plan chosen):

* Today shows a **Connect Dropbox** / **Choose your plan** button in the header instead of the waiting chip.
* Hidden: the Extra workout pill; the Done / Log details / Missed / Move row on a session; the pen buttons (on sessions in the list, on a session screen, on extras); "Fill from Garmin"; the **Add** button on Settings → Extra workouts; the Waiting to sync and Dropbox sections show their not-connected forms.
* Still available: reading everything, Progress, zones, photographs (viewing, and since 2.57 adding on the session's page), sharing a session, Health and Calendar settings, the guide.
* All the Store's writing methods (`log`, `logAsPlanned`, `logExtra`, `editExtra`, `move`, `swap`) return without doing anything when `canLog` is false.

### 3.6 Logging methods (all queue first, then send)

| Method | What it queues |
|---|---|
| `logAsPlanned(w)` | Only when planned seconds > 0. A `LogEntry` with `actualDuration` = whole minutes of the planned length, rounded half up (`floor(seconds/60 + 0.5)`) as a string. Nothing else. |
| `log(w, entry)` | The entry from the log form (only changed boxes). |
| `markMissed(w, note)` | `missed = true`; `notes` = trimmed note if not empty. |
| `move(w, to)` | Only if the day differs and `canLog`. `moveTo = day`. Also remembers the move (3.7). |
| `swap(a, b)` | Only if the days differ. Two queue entries: a moves to b's day, b moves to a's day (both days read before either is queued). Remembers both moves. |
| `logExtra(e)` | A `QueuedEntry` carrying the extra. |
| `editExtra(original, entry, fields)` | See 9.4. |

Each of these saves the queue file (atomic write) and then calls `syncNow()`. Saving the queue also tells the calendar to update.

### 3.7 The move log

`moves[workoutKey] = MoveRecord(from, to, disciplineId, at)`. A session moved twice is one move from where the plan first put it (`from` is kept from the first record). Kept only while the sport still matches the row (`Stats.moveFor`). Over 600 records, the oldest are dropped. Stored as JSON in UserDefaults `moveLog`. `movesSince` is the date of the oldest record.

### 3.8 Waiting too long

`waitedTooLong` is nil until the oldest queue entry is at least 24 hours old. Then it is `"<n> entry has / entries have waited a day|N days. <reason>"` where N days is shown from 48 hours, and the reason is the last queue entry's `lastError`, else `lastProblem`, else "The phone may have been offline, or Dropbox unreachable." Today shows it as a red-framed card (5.1).

### 3.9 Sync from the Store

`syncNow()` runs only when not already syncing, the queue is not empty, a path is set and Dropbox is connected. It takes a snapshot of the queue and runs `Sync.run` (section 9.3). Afterwards:

* entries in `written` or `dropped` are removed from the queue;
* every entry in `failed` gets `attempts + 1` and its `lastError`;
* the queue is saved;
* if an upload happened: `rev` is updated and the uploaded bytes are parsed as the new plan;
* `lastProblem` = "Some logging could not be written — see Settings." if any failed, else nil;
* a second conflict: "The plan kept changing in Dropbox while sending. Your logging is still waiting; try again in a moment.";
* any other error: "Could not send your logging just now: <error> It is still waiting on this phone."

`discard(id)` removes one queue entry (Settings → Discard).

### 3.10 Progress inputs

`store.progress` is derived on the spot from the displayed plan: `Stats.summarise`, `Stats.trends`, `Stats.load` over the last 12 **completed** weeks, `Stats.road`, and the fitness/fatigue curve (section 10). Nothing is cached and nothing is written.

---

## 4. Reading the workbook

Sources: `Zip.swift`, `Xlsx.swift`, `Mapping.swift`, `Plan.swift`, `Extras.swift`, `Zones.swift`.

### 4.1 Zip and xlsx

* `ZipArchive` reads the central directory for sizes and CRC, and the local header for where the data starts. Writing copies every unchanged entry **still compressed with its original CRC**; only parts an edit touched are compressed again. Headers are written one fixed way (version 20, UTF-8 flag, fixed 1996-01-01 date, no extra fields) so that the native and web writers differ only in deflate bytes.
* `Workbook` reads `xl/workbook.xml` (sheet names, hidden state `hidden`/`veryHidden`, the 1904 date system), the relationships, shared strings (rich text joined across runs), and styles. Only the `<cellXfs>` table maps a cell's `s=` index.
* A style is a **date style** if its number format id is one of the built-ins 14–22, 45, 46, 47, or its custom format code contains one of `y m d h s` after removing quoted text, bracketed text and backslash escapes.
* Cell types: shared string, inline string, formula string and error (raw value as text), boolean (`TRUE`/`FALSE`), number. A number in a date style becomes a date and its text is its `YYYY-MM-DD` key (read in UTC, so no timezone slides a workout a day). Other numbers become text the way JavaScript prints a number (`40`, not `40.0`; `jsNumberString`).
* 1904 workbooks add 1462 days. A cell's formula text is kept; the value read is **Excel's last answer, never recalculated**.
* Errors: "This file is not a workbook — xl/workbook.xml is missing."; "This workbook has no readable sheets."; "No sheet named "<name>" in this workbook."; "This workbook has no relationships part, so a sheet cannot be added."

### 4.2 Finding the plan: header detection (`Mapping.swift`)

The mapping is guessed from the workbook; there is no screen to correct it.

**Fields.** Each field has an id, label, group (plan, section, result) and a list of synonyms (English and German). Headings are normalised first: lower case; ä ö ü ß flattened; accents removed; anything outside `a–z 0–9 /` becomes a space; spaces collapsed.

| Group | Field id (label) | Synonyms (normalised) |
|---|---|---|
| plan | `date` (Date) | date, datum, day, tag, when, workout date, trainingstag |
| plan | `phase` (Phase or block) | phase, block, period, mesocycle, trainingsphase, zyklus, makrozyklus, stage |
| plan | `weekday` (Weekday) | day, weekday, tag, wochentag, week day |
| plan | `discipline` (Discipline) | discipline, sport, sportart, activity, aktivitat, type, art, workout type, trainingsart, disziplin |
| plan | `title` (Session name) | session, workout, title, name, einheit, training, session name, ubung, beschreibung kurz |
| plan | `plannedDuration` | planned duration, plan duration, duration plan, target duration, soll dauer, geplante dauer, dauer plan, planzeit, target time, duration, dauer, zeit, time |
| plan | `plannedDistance` | planned distance, plan distance, target distance, soll distanz, geplante distanz, distance, distanz, strecke, km, meter |
| plan | `description` | description, details, detail, beschreibung, inhalt, content, ubung, vorgabe, aufgabe, programm, purpose, zweck, focus |
| plan | `plannedIntensity` | intensity, intensitat, zone, target zone, zielzone, belastung, target hr, ziel puls, target, ziel, pace target |
| section | `warmup` | warm up, warmup, warm-up, aufwarmen, aufwarmung, einlaufen, einschwimmen, einrollen, warming up |
| section | `intervals` | intervals, interval, intervalle, main set, mainset, main, hauptteil, hauptsatz, set, sets, belastung, kernsatz, body |
| section | `cooldown` | cool down, cooldown, cool-down, abwarmen, auslaufen, ausschwimmen, ausrollen, abkuhlen |
| section | `technique` | technique, technik, drills, drill, form, technikubungen, skills, koordination |
| section | `sectionLabel` | section, abschnitt, teil, part |
| result | `actualDuration` (Duration) | actual duration, duration actual, ist dauer, dauer ist, real duration, tatsachliche dauer, actual time, ist zeit, gesamtzeit, moving time, elapsed time, actual min/mins/minutes/h/hours/hrs, ist min, ist minuten |
| result | `actualDistance` (Distance) | actual distance, ist distanz, distanz ist, gelaufen, real distance, tatsachliche distanz, actual km |
| result | `avgHr` (Average heart rate) | avg hr, average hr, avg heart rate, average heart rate, hr, heart rate, puls, herzfrequenz, durchschnittspuls, hf, mittlere hf, ø puls |
| result | `maxHr` (Max heart rate) | max hr, maximum hr, max heart rate, maxpuls, max puls, maximalpuls, hf max, max hf |
| result | `avgPace` (Pace) | pace, avg pace, average pace, tempo, schnitt, min/km, pace /100m, pace per km |
| result | `avgSpeed` (Speed) | speed, avg speed, average speed, geschwindigkeit, km/h, schnitt kmh, ø geschwindigkeit |
| result | `avgPower` (Power) | power, avg power, average power, watt, watts, leistung, np, normalized power |
| result | `cadence` (Cadence) | cadence, kadenz, trittfrequenz, schrittfrequenz, rpm, spm |
| result | `elevation` (Elevation gain) | elevation, elevation gain, ascent, hohenmeter, hm, anstieg, climb |
| result | `calories` (Calories) | calories, kalorien, kcal, energy, energie |
| result | `rpe` (Perceived effort (RPE)) | rpe, perceived effort, effort, anstrengung, borg, empfinden, gefuhl, feeling |
| result | `notes` (Notes) | notes, note, notizen, notiz, comment, comments, kommentar, bemerkung, bemerkungen, remarks |
| result | `done` (Completed) | done, completed, complete, erledigt, fertig, status, abgehakt, absolviert, ok |
| result | `completedAt` (Logged on) | logged, logged on, completed on, completed date, erfasst, eingetragen, log date |

The **result fields** are the ones the app may write (`write: true`): the eleven from `actualDuration` to `completedAt` plus `done`; the plan fields are never written except `date` and `weekday` by a move.

**Heading score** (`scoreHeading`) for a heading and a field, over its synonyms, taking the best:

* heading equals the synonym: `1000 + 10 × length`;
* heading starts with `synonym + " "` or ends with `" " + synonym`: `400 + 10 × length`;
* heading contains the synonym: `200 + 10 × length`;
* otherwise 0.

**Header row** (`scoreHeaderRow`), for rows 1 to min(last row, 40) of every non-hidden sheet:

* a row with fewer than 2 non-empty cells, or with any real date cell, is not a header;
* every (cell, field) pair with a score is sorted by score, ties by order met; then assigned greedily: a field takes one column, a column takes one field;
* total = sum of the assigned scores; **if neither `date` nor `discipline` was assigned the total is divided by 4** (integer division);
* a row with no assignment is not a header.

The best-scoring row over all sheets wins (first one on a tie).

**Section column.** If `sectionLabel` was claimed, it is dropped unless it *looks like* one: within 120 rows after the header, at least 3 non-empty cells and at least `max(3, 40 %)` of them equal or contain a section synonym.

**Mode.**

| Mode | When |
|---|---|
| `section-rows` | `sectionLabel` survived. One session spans several rows (one per section). |
| `section-columns` | any of warmup, intervals, cooldown, technique has a column. |
| `simple` | otherwise. |

**Sheets.** The plan sheet, plus every other non-hidden sheet whose heading row (same row number) has the same normalised text in the same order.

**Last data row** (`findLastDataRow`): from the first data row, a row with any non-blank cell counts; 12 blank rows in a row end the search (the search never goes past last row + 5).

### 4.3 Units and the done marker (`Plan.mapping(for:)`)

Always build the mapping with `Plan.mapping(for:)`, never the bare detection; the wrapper reads units.

* **Duration unit** (`hours`, `minutes`, `time`): taken from the actual-duration heading, else the planned-duration heading (a word like min/mins/minute/minutes/minuten gives minutes; h/hr/hrs/hour/hours/std/stunden gives hours; hh, hh mm, hh mm ss, h mm gives time); else inferred from the data in the actual column, then the planned column (first 200 data rows): if at least one cell has a date style and at least half of the numbers do, `time`; else the median of positive numbers ≥ 10 means minutes, below 10 hours; else `hours`.
* **Distance unit** (`km` or `m`): heading words (km, kilometer…; m, meter, metres, meilen) else the median of positive numbers ≥ 400 means metres; else `km`.
* **`paceIsTime`**: true when at least half of the pace column's styled cells have a date/time style.
* **Done and missed markers**: read from COUNTIF formulas anywhere in the workbook that reference the done column and a quoted word of 1–24 characters. The first quoted word among {✓ ✔ ✅ x yes y ja done ok erledigt fertig complete completed true 1} is the **done value**; the first among {missed miss skipped skip verpasst ausgefallen versaumt nein no not done dnf abgebrochen false 0} is the **missed value**. Defaults: `Yes` and `Missed`.

Durations convert to seconds: `time` × 86400; `minutes` × 60; `hours` × 3600.

### 4.4 Building sessions (`Plan.build`)

For each plan sheet, for rows from the first data row to the last data row:

* The date is the row's date; an empty date **carries over** from the row above.
* A date cell is read from a date-styled number, else from text: ISO `YYYY-M-D` at the start, or `D.M.YY(YY)` / `D/M/YY(YY)` (two-digit years become 20xx). An impossible day rolls over like JavaScript's `Date.UTC` (31 February = 3 March) in the plan reader.
* A row with no discipline text, no title, no section text and no description is empty; an empty row ends the current session group.
* In `simple` and `section-columns` mode a row **must** have a discipline text.

**Simple / section-columns mode**: one session per row. Key = `<sheet>!<row>`.

**Section-rows mode**: consecutive rows with the same day and the same normalised discipline (a blank discipline carries the one above) are one session; its key is `<dayKey>|<normalised discipline>`; its `rows` lists every row. The section text is the description, else the title; its kind is classified from the section column. Planned durations of the rows are added up.

**Sections** (the blocks shown on a session): in column mode, one per non-empty section column in the order warm-up, intervals, technique, cool-down; if none, one "Session" block from the description, else the title (its heading is the description column's heading if there is one). Labels: Warm-up, Intervals, Cool-down, Technique, Session. Sorted into that order, ties keep sheet order.

**Discipline** (`Disciplines.classify`): normalise the text; empty gives Other. Match against every synonym of Brick, Race, Rest, Swim, Bike, Run, Strength, Mobility: equal, or starts with, or contains; **the longest matching synonym wins**; none gives Other.

| Id | Label | Synonyms |
|---|---|---|
| swim | Swim | swim, swimming, schwimmen, schwimmtraining, pool, open water, freiwasser, kraul, crawl, bahnen |
| bike | Bike | bike, biking, cycling, cycle, rad, radfahren, radeln, velo, ride, spinning, mtb, rennrad, turbo, rollentraining, indoor bike |
| run | Run | run, running, laufen, lauf, jog, jogging, joggen, trail, trailrun, dauerlauf, bahn |
| strength | Strength | strength, kraft, krafttraining, gym, weights, lifting, core, rumpf, stabilisation, stabi, athletik |
| mobility | Mobility | mobility, mobilitat, beweglichkeit, yoga, faszien, foam roll, faszientraining, mobi, stretch, stretching, dehnen, dehnung, flexibility, dehnprogramm |
| brick | Brick | brick, bike run, bike + run, rad lauf, koppeltraining, koppel |
| race | Race | race, rennen, wettkampf, ironman, event, competition |
| rest | Rest | rest, rest day, ruhetag, ruhe, pause, frei, off, day off, recovery day |
| other | Other | (none) |

`Disciplines.order`: swim 0, bike 1, run 2, strength 3, mobility 4, anything else 5.

**Title.** If empty it becomes the discipline label, plus " — " and the first 40 characters of the first section.

**Results.** For each result field with a column, the cell's trimmed text (and number and date). A session is **logged in the sheet** (`loggedInSheet`) if any of `actualDuration`, `actualDistance`, `avgHr`, `done`, `notes`, `rpe` is not empty. **Missed** is true when the `done` cell's normalised text equals the normalised missed value.

**Order.** Sessions are sorted by date, then row, then reading order.

**Planned seconds** = planned duration cell × the duration unit (section 4.3); nil if the cell has no number.

### 4.5 What is shown vs. hidden: rest rows (`Week.swift`)

A rest row says "nothing today". `PlanView.visible` hides a rest row on a day that also has a training session (a session moved onto a rest day). The rest row stays in the plan; moving the session away brings the rest day back. If the whole plan has no training at all, everything is visible.

### 4.6 The Extras sheet reader (`Extras.swift`)

* Sheet name: `Extras`. If a sheet by that name exists but its first row is not ours (see below), the names `AMS Extras`, `AMS Extras 2` … `AMS Extras 20` are tried in turn; if all are taken by foreign sheets, the error "There is already a sheet called "Extras" that is not this app’s, and no free name to use instead."
* **Ours** means row 1 has `Date` in column A, `Activity` in column C, and a heading starting `Duration` in column E (normalised).
* Columns, in order: `Date`, `Day`, `Activity`, `What it was`, `Duration (min)`, `Distance (km)`, `Avg HR`, `Effort`, `Counts as training`, `Notes`, `Ref`.
* Reading: rows 2 to last; a row with neither date nor activity text is skipped. The activity text is matched to a known activity label (normalised) else becomes "other" with the text as label (empty gives "Something else"). "Counts as training" is true when the text starts with `y`, `j`, `1` or `true` (any case). Sorted newest day first, then higher row first.
* The reader is used only if the sheet is ours; otherwise there are no extras.

### 4.7 The zones sheet reader (`Zones.swift`)

Details in section 9.8.

---

## 5. Today

Source: `TodayView.swift`. Page colour: Today green. No navigation bar. Pull to refresh re-reads the plan.

### 5.1 Order of things, top to bottom (when a plan is loaded)

> **2.50:** the order is now session first (with its own Done), then morning figures, feel, the one week card and the notes, one open at a time. See "New in 2.50 (138)" › 2.50.1; the list below is the old order, kept as history.

1. **Header row.** Left: the phase title — the plan's phase for today (the phase of today's session, else the nearest earlier session with a phase, else the first phase in the plan), in bold green; if there is none the word "Today". Right: if `canLog`, the **plan chip**; otherwise the **Dropbox chip**.
   * *Plan chip* shows only when something is to say: "Sending…" while syncing; "N waiting" when the queue has N entries; "TEST COPY" (white on orange) when the file name contains "test" (any case) and nothing is waiting. Otherwise nothing.
   * *Dropbox chip* is a small bordered button: "Connect Dropbox" or, if Dropbox is connected but no plan is chosen, "Choose your plan". It switches to the Settings page. Identifier `today-connect-dropbox`.
2. **Waiting warning** (only when the oldest waiting entry is a day old, 3.8): a card with a red frame: heading "Logging has not reached Dropbox", the reason text, and a small green button **Send it now** (green since 2.4: it is the step that puts things right; the red frame is the warning) (reads "Sending…" and is disabled while syncing).
3. **Morning line** (5.3).
4. **The morning question** (5.3, `FeelCard`; section "New in 1.2" below): "How do you feel?" with five faces. Present only while today has no answer, or while the answer is being changed.
4a. **Suggestion area**, straight after the morning question: a suggestion card when there is one, or one grey line when suggestions are paused (see the suggestions section).
5. **This week card** (5.4).
6. **Today's sessions.** If the day has none: a rest card "Nothing planned today". If every row of the day is a rest row: a rest card with the rest row's title. Otherwise one session card per session (5.5).
7. **Extras of today** under the heading "EXTRA, OUTSIDE THE PLAN": one extra card each. Tap opens the extra's detail screen (8.5).
8. **Extra workout pill** (only if `canLog`): since 2.19 (95) it stands on its own line directly above the WEEK SO FAR card (item 9), at the right, on every day, whether or not there is a Tomorrow block. Before 2.19: alone at the right when there was no Tomorrow block, otherwise at the right end of the TOMORROW line.
9. **Behind you, not recorded** (heading "BEHIND YOU, NOT RECORDED"): training sessions with a day before today and not logged, **only from the last 7 days** (`dayKey >= today − 7`), each as a session card that also shows its day.
10. **Tomorrow block** (only if tomorrow has any visible row): on a pale blue ground (section 11). A "TOMORROW" tab with a rounded top (until 2.18 the Extra workout pill sat at the right end of this line; since 2.19 it is above WEEK SO FAR, item 8). Under it: a rest card if every row is a rest row; otherwise the non-rest sessions' cards (rest rows hidden).

11. **[Removed in 2.35 (115).]** *Before:* "Not well?", one small grey pill, centred, the last thing on Today, under the Tomorrow block. *Now:* none there; the plate with Stop sign and I'm ill opens from the first face, Unwell, at the top (see "New in 2.35 (115)"). The pill still stands at the foot of a session's page (see "The one pill").

Only tomorrow is shown, not the week ahead.

Each session card on Today is a link to the session detail (section 7). If a session has photographs, up to three micro-thumbnails (30 × 30 points) sit in the card's bottom-right corner and the pills keep clear of them. Session cards' identifiers: `today-session-<dayKey>-<disciplineId>`.

Extra workout pill: small bordered "＋ Extra workout" (plus glyph and text), identifier `today-add-extra`. It opens the extra form (8.1) for today.

### 5.2 Empty state (no plan loaded)

Centered: the plan glyph in green, "Your training plan", the failure message in red (if the phase failed) or a spinner (if loading), a full-width green button **Choose the workbook** (opens the Files picker, read-only), and the line "In Files, open Dropbox and pick your plan. This app only reads it." The same empty state appears on Sessions. On Progress the empty card says "Nothing loaded — Choose your plan in Settings and this fills itself in."

### 5.3 The morning line

A single row, footnote size, one line (shrinks to 80 %), directly under the heading (pulled up by 9 points), identifier `morning-line`. It is shown only if Health gave at least one of sleep, resting heart rate, HRV, or today's morning question has an answer (1.2). Parts in this order, separated by three spaces:

* `Slept 7h 24m` — name grey, value bold. If whole minutes are 0, `7h`.
* `Resting 48 (−2)` — resting heart rate, rounded.
* `HRV 64 (+6)` — HRV, rounded.
* `Feeling good` — last, only once the morning question is answered (1.2); name grey, word bold (`Feeling OK` for the middle answer). A tap on the line brings the question back to change the answer.

The bracket always follows resting and HRV:

* with a normal: the difference `value − normal`, rounded to a whole number, shown as `+n`, `−n` or `±0`;
* the bracket is **green** if the difference is at least `max(1, 4 % of normal)` in the good direction (lower is good for resting heart rate, higher for HRV), **red** if that big in the bad direction, otherwise grey;
* without a normal: the bracket says `(normal tomorrow)` when one more day is needed, else `(normal in N days)`, where N = `max(1, 4 − days available)`; grey.

The spoken label (VoiceOver and tests) is the same in words: "Slept 7h 24m. Resting heart rate 48, 2 below your normal. HRV 64, 6 above your normal." (and, since 1.2, "Feeling good." last) with "as usual" when the difference is small and ", normal tomorrow" / ", normal in N days" without a normal.

The line is read again every time the app comes to the front and when Today appears (`readMorning`). Rules for the numbers: section 9.9.

### 5.4 The "This week" card

> **2.50:** the figures at the right, the per cent and the week hairline with its notch are replaced by ONE line `1h 15m of 3h 40m · 5m less than planned` (`week-line`); Week so far is inside this card behind Show sports; only Key toggles the key. See 2.50.1.

* Title "This week" and a small **Key** button (becomes **Hide key**); tapping anywhere on the card also toggles the key.
* At the right, top: if anything is done: `<done> of <planned>` else `<planned> planned`, in semibold digits (`formatDuration`).
  * *planned* = the sum of the planned seconds of the week's training sessions (Monday to Sunday of today's week).
  * *done* = the sum, over this week's sessions that are done, of the **actual** time (the waiting log first, then the sheet), or the planned time where a session was marked done without a time.
* Under it, if planned > 0, the **week hairline** (96 × 4 points): a capsule in the surface colour; filled green for `done / planned` (at least 3 points wide if > 0); a faint grey notch at `dueByToday / planned` where `dueByToday` = planned seconds of days up to and including today (drawn only between 2 % and 98 %). Under it, **extra blocks**: for extras this week that count as training, one block per quarter hour (`round(seconds / 900)`, at least 1, at most 13), 5 points wide with 2 points gap; every 4th block is amber (`extraHour`), the others green at 75 %. Identifier `week-extra-blocks`, label "Extra activities this week: <time>". Extras are **never** in the week's hours; they get their own blocks.
* **Seven columns**, Monday to Sunday, each 96 points tall, with a one-letter weekday below (today's letter is heavy, green, on a green 18 % circle).
  * One bar per training session, stacked. Bar height = `max(9, columnHeight × seconds / tallest − 3)` where `tallest` is the largest day total (planned plus extra seconds) of the week, at least 1. Bar fill: the sport colour, by state (section 11.3).
  * A **done** bar carries a small green tick in its top-right corner (7 points if the bar is under 16 points tall, else 10).
  * One dotted bar per extra of that day (height by its minutes), with a paler tick.
  * A rest day (all rest rows, no extras) is a flat grey line, 60 % of the column wide and 3 points tall.
* **Key** (also shown in Settings → Colours and shapes): see section 11.5.

### 5.5 The session card (used on Today, Sessions, Move)

Layout: the sport badge (44 points; the sport colour at 22 % behind the sport's glyph in the sport's ink colour); then a column: the sport name in capitals (caption, bold, tracked) in the sport ink; the title (headline, up to 3 lines); a flowing row of pills; the green tick at the right if done.

Pills, in this order, wrapping to the next line when full:

1. the short day (only where `showDay` is set; only the **Behind you** list on Today sets it; the Sessions list does not, because it groups by day);
2. planned length (`formatDuration`), if the planned seconds > 0;
3. planned intensity text;
4. a red **Missed** pill if missed;
5. a green waiting pill: "Waiting to sync" (a record is queued), "Missed · waiting to sync" (a missed record is queued) or "Moved · waiting to sync" (only a move is queued);
6. photograph count pill (camera glyph and number) — only when the card does not make room for thumbnails.

Frame: a done session has a 2-point green frame; a missed one a 2-point red frame at 70 %; a session still to do has none. Card background: the surface colour, corner radius 14.

### 5.6 The rest card

A rest-grey badge (rest glyph is a moon, `icon-rest`, since 1.2; before that it was the check), the text in secondary colour (two lines at most).

---

## 6. Sessions (the list)

Source: `PlanTab.swift`. Page colour: Plan blue. No navigation bar.

### 6.1 Layout

> **2.50:** the filters are Upcoming, Done and More ▾ (Missed, All); the plan bar is gone. See 2.50.3. On iPad and Mac this list is Plan on List.

* Large title "Sessions" (identifier `sessions-title`).
* A **pinned header** that stays while the list scrolls: four filter buttons and the plan bar.
* The list, grouped by day.

### 6.2 The four filters

Buttons left to right: **Upcoming**, **Done**, **Missed**, **All**. Each is a rounded card at least 50 points tall with the word (caption) over the **count** (title3, bold digits). The open one is blue at 16 % with blue text; others grey on the surface. Identifiers `sessions-filter-upcoming|done|missed|all`. The default is Upcoming. The count is the length of the list the word opens, counted from the same list (uncapped).

Lists:

| Filter | Contents | Order |
|---|---|---|
| Upcoming | (since 2.48.1: starts TODAY — sessions before today that were never recorded are listed under Missed, newest first, his principle "a missed session is gone for ever"; the text that follows describes the rule up to 2.48) first, every training session before today that was never recorded (`outstanding`); then every visible row on or after today still to do (not done, not missed). **Capped to the first 120 rows shown**; the count is not capped. | oldest day first |
| Done | every session that is done, **plus all extras** | newest day first |
| Missed | every session marked missed | newest day first |
| All | every visible row of the plan, **plus all extras** | oldest day first |

Empty texts: Upcoming "Nothing left in the plan."; Done "Nothing recorded yet."; Missed "Nothing missed."; All "The plan is empty."

Rows are grouped under a day heading (long date, capital letters). Extras come after the sessions of the same day; a day with only an extra makes its own group. Days are sorted in the list's own direction.

### 6.3 The plan bar

> **2.50: removed from Sessions** (the season bars on Progress stay).

One 10-point capsule under the four counts, from the same three lists: solid blue for done, hatched blue for missed, light blue (34 %) for upcoming, widths in proportion to their counts with 1.5-point gaps; invisible if all three are zero. Identifier `sessions-bar`, label "The plan so far", value "N done, N missed, N to do".

### 6.4 Rows

* **Session row**: the session card, a link to the session detail, identifier `sessions-session-<dayKey>-<disciplineId>`. Up to three photograph micro-thumbnails sit in the bottom-right corner. If the session is done and `canLog`, a round grey **pen** button sits beside the thumbnails (identifier `sessions-adjust-<day>-<sport>`); it opens the log form (7.4) as a sheet for correcting a typo. The pen is drawn over the card, not inside it.
* **Extra row** (Done and All only): the extra card; tap opens the extra's detail (8.5). With `canLog` a round pen (identifier `sessions-extra-adjust-<day>-<activity>`) opens the extra form in correction mode (8.1). Row identifier `sessions-extra-<day>-<activity>`.

---

## 7. Session detail, log form, move and swap

### 7.1 Session detail (`SessionView.swift`)

> **2.50:** the action row is Done · Log details · Missed · More; Move, Change, Repeat, favourite, Send (no longer in the top bar), the pool/drill/swim/block/no-gym/Workout Companion/Coach entries, Not well and Not done after all are in More; one Why line; the watch line reads `Pulse: …`. See 2.50.3.

Reached by tapping a session card; navigation bar inline; a share glyph at top-right (accessibility label "Send it to somebody"). If the session no longer exists: "This session is no longer in the plan."

Order, top to bottom:

1. **Header**: sport badge (56 points); sport name in capitals; long date; the green tick if done.
2. **Title** (title2, bold; identifier `session-title`).
3. **Pills**, wrapping: planned length; planned distance with the sheet's distance unit; the intensity — **if the workbook has a zones sheet the intensity is a tappable pill** (sport-coloured with a `›`, identifier `zone-pill`) that opens the zone sheet (section 9.8); otherwise a plain pill; the phase name.
4. **Section cards**: one card per section (upper-case label, then the text).
5. If a record is waiting: "Logged on this phone · waiting to sync" (or "…missed · waiting to sync", "…moved · waiting to sync"), green headline.
6. **Action row** (only if `canLog` and the session is not a rest row):
   * **Done session** (record or sheet): a small row with, left, **Fill from Garmin** (heart glyph; identifier `session-fill-from-garmin`; shown only if Health has a matching workout for that day and the numbers are not already in, see 7.6) and, at the right, a grey pen button only if the session has no figures yet (otherwise the pen is beside the "What you did" heading). No Done / Missed / Move any more.
   * **Not done**: one row, all the same small size, scaled to 85 % if needed:
     1. **Done · <planned length>** — filled green, with a check glyph, only if the planned length > 0 (identifier `session-done-as-planned`). One tap writes the planned length in minutes and the done marker (3.6).
     2. **Log details** (or **Log it after all** if the session is marked missed); a heart glyph is added if Health has matching workouts (identifier `session-log-details`). Opens the log form.
     3. **Missed** — red; hidden if already missed (identifier `session-missed`). Opens an alert "Mark this session as missed?" with a text field "Why? (optional)", buttons **Mark missed** (destructive) and **Cancel**, and the message "Only the missed marker and your note are written. Nothing else in the row changes, and you can still log it later if you did it after all."
     4. **Move** — blue (identifier `session-move`). Opens the move sheet (7.5).
7. **"How hard was it?"** (1.2, `HowHardCard`, where the Done button was): shown while the session is done, `canLog`, not a rest row, the workbook has an Effort column and the sheet's Effort for the session is still empty. See "New in 1.2".
8. **"Marked missed"** in red, if missed.
9. **What you did**: heading "WHAT YOU DID" (with the pen button beside it when `canLog` and done) and a two-column grid of figure cards **taken from the sheet only** (not from the waiting log), in this order, each only if the sheet holds it: Duration (`formatDuration` if numeric, else the text); Distance (text plus the distance unit); **Speed** (bike) / **Pace /100 m** (swim) / **Pace /km** (anything else) from the pace column; Heart rate (bpm); Max heart rate (bpm); Effort ("n / 10"). Average speed, power, cadence, elevation and calories are never shown here.
10. **Notes**: the sheet's notes text in a card, in full.
11. **Photograph strip** (7.7); since 2.57 with Add photo and Change order, above the notes block and the Garmin part.

Toolbar share glyph: a confirmation dialog "Send it to somebody" with **Send what you did** (only if done) and **Send the whole session**; both open the system share sheet with the text and the session's photographs (section 9.12).

On appearing, if Health is in use (or faked), the app loads the day's Health workouts and keeps those whose sport matches: session sport `other` or `brick` takes all; otherwise equal sport; a run also accepts a Health walk.

### 7.2 "What you did" figures — unit rule

`Distance` prints the sheet's text and the sheet's distance unit (`km` or `m`). The duration prints as `Xh MMm` / `Xm SSs` / `Xm` / `Xs` (`formatDuration`: ≥ 1 h gives `1h 05m`; ≥ 1 min gives `35m`, with seconds `35m 20s`; below a minute `42s`).

### 7.3 The Done button and what it writes

`Done · 35m` writes **only** `actualDuration` (planned minutes, half up), the done marker and "Logged on". Nothing else is invented.

### 7.4 The log form (`LogFormView.swift`, `LogForm.swift`)

A sheet with a navigation title "How did it go?" for a new log, or "Adjust logged data" when the session is already recorded in the sheet or waiting. **Cancel** at top-left. The big green **Save** button is at the bottom (never grey).

Top to bottom:

1. Header line: `<SPORT> · <short date>`, and the title (grey, 2 lines).
2. **Health block** (section 7.6).
3. **Field boxes**: the primary set (the sport's own order), or all of them after "Show N more field(s)".
4. **Photo strip with the Add photo menu** (7.7).
5. If not showing all fields and some are hidden: a button "Show N more field(s)".

**Which boxes** (`LogForm.fields`): a field is offered only if the workbook has a column for it. Preferred order per sport:

| Sport | Primary order |
|---|---|
| swim | duration, distance, pace, avg HR, max HR, effort, calories, notes |
| bike | duration, distance, pace, speed, power, avg HR, max HR, cadence, elevation, effort, calories, notes |
| run | duration, distance, pace, avg HR, max HR, cadence, elevation, effort, calories, notes |
| strength | duration, effort, avg HR, calories, notes |
| mobility | duration, effort, notes |
| other | duration, distance, avg HR, max HR, effort, calories, notes |
| brick | duration, distance, pace, speed, power, avg HR, max HR, effort, calories, notes |
| race | duration, distance, pace, avg HR, max HR, effort, calories, notes |
| rest | none |

"All" = primary plus every other result column the sheet has; notes always last. The done marker and "Logged on" are never boxes. If any extra (non-primary) box already holds a value when the form opens, the form shows all fields. Showing all is remembered (`log.showAllFields`).

**Boxes**:

| Field | Label | Unit shown | Placeholder | Keyboard |
|---|---|---|---|---|
| duration | Duration | — | "e.g. 45" plus hint "Just a number means minutes — 45 is 45 minutes, 90 is an hour and a half. Or write it out: 1:15, 1h20, 90min." | text |
| distance | Distance | a km/m switch (default m for swim, km otherwise) | "e.g. 2400" (swim) / "e.g. 12.4" | decimal |
| pace | bike: "Average speed" km/h "e.g. 32.5" (decimal); swim: "Pace" per 100m "e.g. 1:45" (text); others "Pace" min/km "e.g. 4:52" (text) | | | |
| avg / max HR, cadence | Average heart rate / Max heart rate / Cadence | bpm, bpm, rpm / spm | — | digits |
| speed | Speed | km/h | — | decimal |
| power | Power | watt | — | decimal |
| elevation | Elevation gain | m | — | decimal |
| calories | Calories | kcal | — | decimal |
| effort | Perceived effort (RPE) | 1-10 | "1 easy — 10 all out" | digits |
| notes | Notes | — | "How it felt, conditions, anything worth remembering" | multiline, 3–6 lines |

**Effort box** shows a one-line description under/beside it (`rpeScale`; half steps are read down: 6.5 reads as 6):

1 Barely moving. You could keep this up all day. · 2 Very easy. Warming up, or coming back down. · 3 Easy. Talking takes no effort at all. · 4 Steady. Still talking in whole sentences. · 5 Moderate. The sentences are getting shorter. · 6 Firm. A few words at a time. · 7 Hard. Single words, and you are watching the clock. · 8 Very hard. Talking is out. · 9 Nearly everything. You are counting down to the end. · 10 Everything. You could not hold this for long.

**What a box opens with** (`recordedValue`): the waiting entry's value if one is queued (the last queued record for this session); a waiting missed entry opens empty; else what the sheet holds, shown in the unit the box asks for: a duration as minutes rounded to 2 decimals; a distance in the box's unit (metres for swim) rounded to 3 decimals; everything else as the cell text. The distance unit switch opens on the waiting entry's unit if there is one.

**Changed boxes**: a box with a different value from the one it opened with gets a 2-point green outline. `changedOnly` returns only boxes whose text differs from what they opened with (an emptied box is a change). Saving writes **only** those.

**Save button** label: "Save" with no change (or "Done" if a photograph was added), "Save 1 change", "Save N changes". Pressing it:

* with no change and no photo added: shows in red "Nothing has changed yet — fill in the time you did, or a number you want to correct." (identifier `log-problem`) and stays;
* with no change but a photo added: closes;
* else: remembers a Health use if a Health workout filled the form (`HealthMark.remember`), builds a `LogEntry` from the changed boxes (trimmed; the distance unit is attached if there is a distance), calls `store.log`, closes.

Identifiers: `log-save`, `field-<id>` for text boxes.

### 7.5 Move and swap (`MoveView.swift`)

Sheet "Move", **Cancel** top-left. Top to bottom:

1. The session card.
2. Heading "MOVE IT TO" with a small bordered **+1 day** button beside it (hidden when tomorrow is the session's own day; identifier `move-tomorrow`, label "Move to tomorrow"). It moves the session to **tomorrow counted from today** (not from the session's own day) and closes.
3. A date picker (UTC, date only, opens on the session's day) and a full-width green **Move the session** button, half and half on one line. Pressing it with the same day does nothing.
4. A caption: "Pick a different day first." while the date is unchanged, else "+1 moves it straight to tomorrow. Only the date is rewritten either way: the session keeps its place in every weekly total, because your sheet counts by week number and sport, never by date."
5. If there are candidates: heading "OR SWAP IT WITH", the caption "Exchanges the two days — for when you did one session in the other’s place. Only sessions still to do are offered.", then up to 12 candidate rows (sport badge, title, "<short date> · same day | in N day(s) | N day(s) ago").
6. Tapping a candidate opens a confirmation dialog titled "<Sport A> → <short day of B>\n<Sport B> → <short day of A>" with **Swap these two** and **Cancel**.

**Swap candidates** (`Sync.swapCandidates`): from the displayed plan: not the same session, not a rest row, not done (sheet or waiting); within **10 days** either side; sorted by absolute gap, then **the one still ahead first** on a tie, then plan order; first 12.

### 7.6 Apple Health suggestions in the forms

* If Health has workouts for the day, a block "FROM APPLE HEALTH" lists each: `<type> · <start time>` and `<duration> · <distance> · <avg bpm> · <source>`, with a small green **Use** button (identifier `health-use-<sport>`). The note: "Everything Health has for this day, the matching sport first. Use fills time, distance and heart rate; the pace is yours to type. Nothing is saved until you press Save."
* The sport's own workouts come first, then all the others; nothing is hidden. Matching: see 7.1.
* **Use** fills: duration in whole minutes (rounded); distance (metres for a swim and the unit switch is set to m; kilometres rounded to 2 decimals otherwise, only if > 0); average heart rate rounded. **It never fills pace or speed.** It never saves anything.
* If Health is in use and returns nothing: "Nothing in Apple Health for this day and sport." (identifier `health-empty`).
* If Health is off: "Apple Health is switched off, so nothing is offered here." with a **Use it** button, or "Apple Health is not connected, so nothing is offered here." with **Connect** (identifier `health-turn-on`). Hidden if Health is not available or was denied.
* **Is the Garmin data already in?** (`garminIn`, decides whether the session offers **Fill from Garmin**): true if this phone remembers using Health for this session (`HealthMark.used`, key = session key + day), or if the recorded duration is within 1 minute of a matching Health workout **and**, where the watch measured a distance (> 0 m), the recorded distance is within `max(0.02 km, 2 %)` of it (a recorded distance that is missing fails the test).

### 7.7 Photograph strip and viewer (`PhotoViews.swift`)

* Heading "PHOTOS" (or "PHOTOS · N") only when there are pictures or adding is allowed. A 3-column grid of 96-point thumbnails.
* **Add photo** (identifier `photo-add`; on a session's and an extra's page since 2.57, and inside the forms): a menu with **Take a photo** (only if a camera exists) and **Choose from my photos** (library picker, up to 12 at a time). (Until 2.57 on this device only; since 2.58 on all his devices, see New in 2.58.)
* A photograph is kept the moment it is added; the forms' Save button then reads **Done**.
* Tapping a thumbnail opens the **viewer**: full screen, black, swipe between the owner's pictures, **Close** at top-left, a share glyph and a red **Remove** at top-right (Delete before 2.51.1). Remove asks "Remove this photo? It is the only copy." with **Remove** and **Keep it**.
* Picture handling: longest edge 1600 points, JPEG at quality 0.72, honouring the EXIF orientation; if shrinking would not make the file smaller, the original bytes are kept. The camera path hands over JPEG at 0.95 first. File id: `p` + milliseconds in base 36 + a random base-36 number.

---

## 8. Extra workouts

Sources: `ExtraViews.swift`, `PhotoViews.swift` (detail), `Extras.swift`, `Store.swift`.

### 8.1 The extra form

Sheet. Title "Extra workout" for a new one, "Adjust logged data" when correcting. **Cancel** top-left. The green button at the bottom reads **Save** (new; "Save it" until 2.4), or "Save" / "Done" / "Save N change(s)" when correcting.

Top to bottom:

1. The date (no heading since 2.67; spoken "When"): a date picker (UTC, date only), opening on the given day (today when added from Today).
2. Apple Health block (as 7.6), with the note "Fills time, distance and heart rate. Nothing is saved until you press Save." The workouts of the chosen day load again when the day changes; the Health sport of this activity comes first. A new extra also takes the Health workout's kind when Health knows it (swim, bike, run, strength, rowing, mobility, walk, hike; since 2.66 any other sport becomes Something else); a saved extra keeps its own kind.
3. **What kind of thing** (since 2.66 an icon and a small arrow, no words; row one with 4 and 5): a menu of `Extras.offered` (from iOS 27 each with its icon, `MenuWords`). Changing it resets "Counts as training" to the new activity's default. Default activity: **Run** (Walk until 2.65). Not offered: Breathing, Walk, Ski; a saved extra of such a kind, or a walk taken over with Use, keeps it and shows it in the list.
4. **What it was** (text; on row one).
5. **Duration** (row one, 96 points wide, growing with the text size; read as before: a number is minutes, or 1:15, 1h20, 90min).
6. Row two, only for activities that are not "restorative": **Distance (km)**, **Average heart rate (bpm)**, **Effort (1–10)** (a list since 2.70, typed until 2.69).
7. **Counts** ("Counts as training?" until 2.66) — since 2.65 two icons at the right of the question, 44 × 28 points each: a tick (yes), then a cross (no); the chosen one is filled green. Default: yes for activities of kind *training*, no for the others; the user's choice stays.
8. When correcting: the photo strip with Add photo.
9. **Notes** (3–6 lines).

**Activities** (`Extras.defaultActivities`):

| Id | Label | Kind | Colour id |
|---|---|---|---|
| swim | Swim | training | swim |
| bike | Bike | training | bike |
| run | Run | training | run |
| strength | Strength | training | strength |
| rowing | Rowing | training | rowing |
| mobility | Mobility | restorative | mobility |
| yoga | Yoga | restorative | mobility |
| meditation | Meditation | restorative | rest |
| breathing | Breathing | restorative | rest |
| walk | Walk | everyday | rest |
| hike | Hike | everyday | rest |
| ski | Ski | everyday | rest |
| other | Something else | everyday | rest |

An unknown id resolves to "Something else". `wantsMetrics` = kind is not restorative.

**Saving a new extra**: needs a duration or a text of what it was or notes, else the red message "Give it at least a duration — "35", or 1:15 — or a word about what it was." (identifier `extra-problem`; the button is never grey). The entry stores: day, activity, what (trimmed), minutes (duration parsed to seconds then **rounded to whole minutes**), distance, average heart rate, effort (numbers with a decimal comma allowed), the counts flag, notes (trimmed), and a new **ref** (`x` + milliseconds in base 36 + 4 random base-36 characters).

**Changed boxes when correcting** are compared as the sheet would hold them, so typing `1:15` over `75` is not a change and `4,2` over `4.2` is not a change. A changed box is edged green. Saving with no change shows "Nothing has changed yet — alter a box and Save writes just that." (or closes if a photo was added).

Identifiers: `extra-activity`, `extra-activity-<id>`, `extra-field-<id>`, `extra-counts-yes`, `extra-counts-no`, `extra-save`.

### 8.2 Extra cards

* A badge in the activity's colour with its own hand-drawn glyph; the line "EXTRA · <LABEL>"; the title (what it was, else the label; two lines); pills: duration, a "counts" mark pill (for training), "Waiting to sync".
* A **dotted** outline in the activity colour; a **washed** green tick (60 %) always at the right; on its own screen a round pen under the tick.

### 8.3 Settings → Extra workouts list

Navigation title "Extra workouts". Newest first, grouped by day. Tap opens the detail. A toolbar **Add** (only if `canLog`) opens the form for today. Empty text: "Nothing outside the plan yet."

### 8.4 Extra written to the sheet

Section 9.4.

### 8.5 Extra detail

A sheet "Extra workout" with **Close**. The extra card (with the pen when `canLog`), and the photograph strip (since 2.57 with Add photo and Change order). The pen opens the correction form; after a correction is saved the detail screen closes itself once the form has closed, so the list behind shows the new reading.

---

## 9. Rules

### 9.1 Weeks and days (`Week.swift`)

* Day keys are `YYYY-MM-DD`; all date arithmetic is in UTC, so a workbook opened in any time zone never slides a session to the day before.
* **Week start**: Monday. `weekStart(key) = key − ((weekday + 5) mod 7)` days with Sunday = 1.
* `week(of:today:)` returns seven `PlanDay`s, Monday to Sunday; each holds all rows of the day, the training rows, `isRest` (has rows and all are rest rows), planned seconds (training rows' planned seconds), the day's extras, `isToday`, `isPast`.
* `outstanding(before: today)` = rows with a day before today, not rest, not logged (uses the **whole plan**, including hidden rest rows, which are rest anyway).
* `upcoming(from:limit:)` exists (default 20) but the screens use the lists in section 6.
* `phase(on: today)` = the phase of the last row on or before today that has a phase; if none, the first phase in the plan; else empty.
* **A day is "done"** only per session: a session is `done` if logged (sheet or waiting) and not missed; `missed` if missed; else `todo` (`Workout.state`).

### 9.2 The waiting log laid over the plan (`Sync.swift` — `overlay`, `entries(for:)`)

* The queue's **session entries** (not extras) belonging to a session are those whose `workoutKey` equals the session key; if there are none, those with the same day, discipline and sheet.
* For each session: `logged` starts as the sheet's logged state and `pending`/`pendingMove` are cleared.
* The **last queued move** (an entry with `moveTo`) sets a new date and day key on the displayed session and `pendingMove`.
* The **last queued record** (an entry without `moveTo`) sets `pending`, `logged = true` and `missed` = that entry's flag.
* The result is sorted by date then row. **A move never hides that a session is done.**
* Nothing here writes anything.

### 9.3 Sync: the queue, conflicts and checks (`Sync.swift`, `Dropbox.swift`)

Rules, each one there because something went wrong:

1. Nothing reaches the workbook until it is queued; nothing leaves the queue until Dropbox has accepted the upload.
2. Every sync **downloads the copy in Dropbox right now**, never an older copy.
3. A queued entry names a row, and a row is not a stable identity; the session is re-found before writing (below).
4. One entry that cannot be written is recorded and kept; it never blocks the entries behind it.
5. The bytes about to be uploaded are opened and read again; a workbook that does not read back, has no sheets, or **has fewer sessions than before**, is **never uploaded**.
6. The upload carries the revision that was downloaded. If the file changed, Dropbox refuses with a conflict and **the sync starts once more** from the newer copy with the same queue. If the second try conflicts too, the conflict is given up (error "The plan kept changing in Dropbox while sending…", 3.9). Only one retry is allowed.

`Sync.apply(queue, to: data)`:

1. Reads the workbook, builds the mapping and plan ("The layout of this workbook could not be worked out." if none).
2. For each entry in queue order, in a `do/catch` that records failures:
   * **Extra entry with `editing`** (a correction): finds the Extras sheet (it is **not** created here) and the row (9.4); "The <label> you adjusted is no longer on the Extras sheet — its row may have been removed or rewritten in Excel. Nothing was written; the correction is still waiting." if either is gone. Builds edits for the changed columns only; none gives *dropped*.
   * **New extra**: ensure the Extras sheet exists (creating it, 9.4); if the same ref is already recorded it counts as written without writing again; else build and write the row. "This entry had nothing that could be written to the Extras sheet." if empty.
   * **Session entry**: find the workout (below) or fail with "The session this was logged against ("<title, 40 characters>") is no longer in the workbook, or has been changed into a different one. Nothing was written; log it again against the row you want."
   * For a move without weekday names, the weekday names are learned from the sheet.
   * A record (not a move) without `completedAt` gets **the time of the sync** as "Logged on" (`now`), including a missed one. **The app never sets `completedAt` from the logging time**, so "Logged on" is the day the entry was *sent*, not the day it was logged on the phone (see section 15).
   * Build the edits (9.5); none gives *dropped* (the entry is removed from the queue without a write).
3. If nothing was written, no bytes are produced. Else the workbook is saved (`save`) and `verify`d (rule 5).

**Finding the session** (`findWorkout`): consider the plan rows on the entry's sheet (all sheets if the entry has none).

* **First choice:** the row with the entry's key, **if it is still the same session** — discipline equal (when known), and either the day equals the entry's day or the titles agree.
* **Titles agree** (normalise: lower case, whitespace collapsed, trimmed): both non-empty and equal, or one is a prefix of the other, or their first 20 UTF-16 characters are equal.
* Otherwise the candidates are the rows that are still the same session **and within 7 days** of the entry's day. None: no session. One: it. More: prefer rows whose title agrees (else all), then prefer rows **not yet logged in the sheet**, then the one whose **row number is nearest** to the entry's row.
* A session changed in all three ways (discipline, day and wording) is a different session and nothing is written.

**Dropbox transport** (`Dropbox.swift`):

* OAuth 2 with **PKCE**: a 64-byte random verifier (first 128 characters of its base64url), SHA-256 challenge, a random 16-byte `state`. Sign-in opens an `ASWebAuthenticationSession` (shares Safari's cookies) at Dropbox's authorize URL with `token_access_type=offline`. The redirect goes to a page on the web app's GitHub Pages site (`native-auth.html`), which hands the code to `amsworkoutsync://oauth`. The `state` must match ("the answer did not belong to this sign-in"). The code is exchanged for a refresh token (Keychain) and a short-lived access token (default 14 400 s, renewed 60 s early). The app key is public by design (no secret); it is in `Dropbox.swift`.
* The account shown in Settings is the e-mail (else the display name) from `users/get_current_account`.
* **List** (`files/list_folder`, limit 500, follows `has_more`): only folders and `.xlsx` files; folders first, then by lower-case name.
* **Download** (`content/files/download`, 45 s timeout): returns bytes, `rev` and name from the `Dropbox-API-Result` header.
* **Upload** (`content/files/upload`, 90 s timeout): `mode: update` at the downloaded `rev`, `autorename: false`, `mute: true`. HTTP 409 whose body contains "conflict" becomes `RemoteError.conflict`; any other non-200 is an error "Dropbox answered <code>. <first 160 characters>".
* Header arguments are JSON with every non-ASCII character written as `\uXXXX`.
* The path stored is the **displayed** path (not lower-case), because an upload re-cases the file name to the path sent.
* Error texts: "Not connected to Dropbox."; "Sign-in was cancelled."; "Dropbox refused the connection: <why>"; "The workbook changed in Dropbox since it was read."; "Dropbox sent an answer the app could not read."

**Queue storage**: a `QueuedEntry` holds an id, the session key, sheet, row, day, discipline id, title, a `LogEntry`, an optional extra, `createdAt`, `attempts` and `lastError`. **Every decoder is tolerant**: a missing key defaults rather than throwing, so a queue written by an older app still reads. A queue file that does not decode as a whole is read entry by entry; the bad ones are lost singly, the original is kept as `queue-unreadable.json`, and a message says how many were recovered ("The waiting log on this phone could not be read. Nothing has been thrown away — it is kept as queue-unreadable.json." or "Part of the waiting log could not be read; N of it was recovered. The original is kept as queue-unreadable.json.").

### 9.4 Writing extras (`Extras.swift`)

* **Appended** at the **first row with nothing in it**, starting at row 2 (`nextRow`).
* Cells written: Date (text `YYYY-MM-DD`), Day (the sheet's own weekday spelling learned from the plan, else `Sun…Sat`), Activity (label), What it was, Duration (minutes), Distance, Avg HR, Effort (numbers only if present), Counts as training (`Yes`/`No`), Notes, Ref. Empty text is not written.
* **Heading repair**: a sheet written before refs existed has ten headings; the heading `Ref` is added in the same write.
* **Creating the sheet** (`createSheet`): four parts must agree — the sheet XML (frozen first row, headings as inline strings), an override in `[Content_Types].xml`, a relationship in `workbook.xml.rels`, a `<sheet>` entry in `workbook.xml`. The first free `sheetN.xml`, `rIdN` and `sheetId` are used.
* **Replay protection** (`alreadyRecorded`): with a ref, the same ref anywhere in the Ref column means written already; without a ref (entries from before refs), same day, same activity and same duration.
* **Corrections** (`editing` set): the row is found by **ref first**; if the ref is not found, rows **without a ref** are matched by day, activity label and duration. Only the columns named in `fields` are written; an emptied box empties the cell (an extra is the app's own row). A date change also rewrites the weekday cell. A row without a ref gains one in the same write, and the heading too.
* Store rules for a correction (`editExtra`): an extra still waiting becomes what it now says (no correction is queued behind it); a second correction to the same row replaces the first and merges the changed fields; photographs follow an extra when its day, activity or length (which together identify it) change.
* An extra's identity for photos and for anything that points at it: `extra:<date>:<normalised label>:<minutes>`.

### 9.5 Writing a logged session (`Edits.swift`, `Writer.swift`)

**What is written** (`Plan.buildEdits`), after parsing the entry's text the way JavaScript does (decimal comma changes the first comma only; `parseFloat` reads a leading number and ignores the rest; `Math.round` rounds halves up):

| Entry | Cells written |
|---|---|
| **Move** (`moveTo`) | only the **date** (as a serial into a date-styled cell, else as text `YYYY-MM-DD`) and, if the sheet has a weekday column and its spelling is known, the weekday text. Nothing else. |
| **Missed** | the done column gets the sheet's missed value; notes (trimmed) if any; "Logged on" if the column exists. Nothing else. |
| **Record** | duration (parsed, converted to the sheet's unit); distance (converted from the entered unit to the sheet's unit: km↔m ×1000 or ÷1000); average HR, max HR, speed, power, cadence, elevation, calories, RPE (numbers); pace — as a time fraction of a day if the pace column is time-formatted, else as text with a decimal comma turned into a dot; notes; the done marker (the entry's label, else the sheet's done value, else `Yes`); "Logged on". Only cells for columns the sheet has. Empty text is never written. |

* **Distance unit if not given:** metres for swim, kilometres for everything else.
* **Duration parsing** (`parseDuration`): `45` = 45 minutes; `45min`; `1:15` = 1 h 15; `1:15:30`; `1h20`; `1,5h`; `90 min`; units h, hr, hrs, hour, hours, std, stunde, stunden (hours), m, min, mins, minute, minuten and a bare number (minutes), s, sec, secs, sek, sekunden (seconds). Result rounded to a whole second; not a duration gives nothing.
* **Pace parsing** (time-formatted column): `4:52` or `4:52 /km` gives seconds; else a decimal number is minutes, rounded.
* **`protectPlanColumns`**: the last gate. Any edit aimed at a column that holds a **plan** field (anything not a result field, except date and weekday) is dropped unless the edit is for that very field. A result can never land on the plan's own text.
* **`Writer.writeCells`** changes only the cells named. Each cell is rebuilt; every other row, cell and part is copied as the exact text or bytes it was.
  * Cell style: the existing cell's style, else the edit's, else none.
  * Number: `<v>` with JavaScript number text. Text: an inline string with `xml:space="preserve"`. Blank: an empty styled cell. Date: a bare serial only into a cell that already has a date style; otherwise `YYYY-MM-DD` text.
  * Text is XML-escaped (five entities) and **control characters are dropped**.
  * Rows are spliced in order; a new row is created if missing; the `spans` attribute is recalculated; the sheet's `<dimension>` is widened if needed; all slicing is in UTF-16 units like JavaScript so an emoji cannot shift a cut.
  * A cell that had a formula and is overwritten marks the formula as dropped; at save time `xl/calcChain.xml` is then **removed** (it would be stale).
  * At save, if anything was edited, `fullCalcOnLoad="1"` is put on `<calcPr>` (added if missing), so Excel recalculates when the file is opened.
  * The result is checked by the sync (rule 5) before it is uploaded.
* Writing to a sheet whose name is missing: "No sheet named …".

### 9.6 Statistics (`Stats.swift`)

All figures come from the plan's session rows each time Progress is opened. The Progress sheet's formulas are never read.

**Past sessions** = non-rest rows with a day **before today** (today is neither due nor behind). Outcome: `missed` if missed, else `done` if logged (sheet or waiting), else `unlogged`.

* **So far / kept**: counted = all past; done, missed, unlogged; answered = done + missed.
* **Streaks**: oldest first; a done session adds one to the run; anything else breaks it. `current` = the done sessions in a row at the very end; `longest` = the longest run.
* **By sport**: per discipline in training order (swim, bike, run, strength, mobility, then others): planned count, done, missed, unlogged, planned seconds, done seconds (planned length of done sessions), `rate = done / planned`. The **worst** sport is the lowest rate (first in training order on a tie).
* **Moved rather than lost**: past, non-rest, not missed sessions that have a move record (sport still matching, `from` and `to` both set and different). `keptByMoving = moved / (moved + missed)`.

**Actuals of a logged session** (`actualsOf`): minutes, kilometres, average heart rate, RPE — from the waiting entry if one is queued (not missed), else from the sheet. A queued distance in metres is divided by 1000; when the entry says nothing and the sheet's unit is metres, also divided by 1000. Sheet durations convert through the sheet's duration unit.

**Is it working** (`trends`), for swim, bike and run only:

* *Usable* row: minutes > 0, kilometres > 0, average HR between 60 and 220 inclusive.
* *Easy* usable rows: RPE greater than 0 and at most 5. If there are **at least 8 easy** rows, only easy rows are used (`easyOnly`); otherwise all usable rows.
* Fewer than **8** rows (4 per half × 2): "not enough" (`have` of `need`).
* Rows are sorted by day (ties keep order) and **split by count**: the first half (`count / 2`) is "then", the last half "now" (an odd middle row is left out). Each half: mean speed (km per hour, per session), mean HR, sessions, first and last day; pace seconds; **per-beat** = speed ÷ HR.
* `change = (now.perBeat − then.perBeat) / then.perBeat`. Verdict: **better** if ≥ +3 %, **down** if ≤ −3 %, else **level**.
* Speed change and HR change are also kept.

**Twelve weeks and where the hours went** (`load`): over 12 **completed** weeks — Mondays from the last finished week back 12 weeks (`completedWeekStarts`: the week that has just ended is the last; this week is left out, "a week still being lived shows every session not yet done as time missed"). Rows before the first week's Monday or on or after this week's Monday are ignored. Each non-rest session contributes planned seconds and **actual** seconds (actual minutes × 60 if the session was done, else 0). A week's session count is the number of sessions with actual > 0. Sport totals are sorted by actual hours (then planned, then first met). Shares: actual / total actual and planned / total planned.

**The road** (`road`, from the visible plan, non-rest rows for counts):

* **Race**: the first `race` row on or after today, else the last race row in the plan; the race day is its day, else the plan's last day. Title: the race row's title, or "Race day", or "The last day of the plan" if the plan has no race.
* **Phases**: walk the visible rows in order; consecutive rows with the same trimmed phase name are one phase (`from` first day, `to` last day). Per phase: sessions (non-rest rows) and done (logged and not missed).
* **Counts**: `sessions` (non-rest rows), `done` (logged and not missed), `behind` (past and not logged), `toCome` (days after today); `plannedAll`, `plannedSoFar` (past sessions' planned time), `doneSeconds` (actual seconds, else planned for sessions done without a time).
* `daysToGo = days(today → raceDay)`; `weeksToGo = ceil(daysToGo / 7)`; `through = days gone / total days` (clamped 0…1; `started` = today ≥ first day).
* **Phase blocks** (`phaseBlocks`): the bar is the road from the first day to the race day, both included. A phase starting after the race day gets no block; one that straddles it is cut at the race; each width = days ÷ total days, never more than what is left of 1 (overlapping phases cannot overflow the bar).

### 9.7 The Training calendar (`TrainingCalendar.swift`)

* **Opt-in** from Settings → Calendar. Needs **full** calendar access (write-only cannot see, so cannot update, the events the app made itself).
* Events live in a calendar called **Training** (green, iCloud source if present, else the default source, else local). A Training calendar already there from an earlier install is adopted, not doubled; his own events in it are left alone (2.64).
* **What is wanted**: every row from today to the end of the plan, by day in plan order.
  * A **rest row**: an all-day event "Rest day" with the row's title as notes.
  * A session: the heading is the sport and its length only — `Run 35`, `Swim 40` (minutes as a bare number under an hour), `Bike 2h30min`, `Run 1h`, `Run 1h10min` (from an hour: `<h>h` plus `<m>min` if not zero). A session with no planned length is headed by the sport only and is **all-day**.
  * **Notes**: lines, de-duplicated case-insensitively: the title; "Intensity: <text>"; "Purpose: <description>"; each section as "<label>: <text>" (a section equal to the purpose is skipped).
  * **Times**: "At a time" mode puts the first session at the chosen hour (default 06:00, `calendar.start` minutes) and each next session of the same day starts when the previous one ends; a session without a length is all-day and does not move the clock. **All day** mode makes every session an all-day event. Times are **floating** (no time zone: 06:00 stays 06:00 wherever the phone is). All-day events end at 23:59:59.
* **Keeping in step**: the app remembers which event is which session (key, event id, and an FNV-1a 64-bit hash of title, notes, day, start and length). An unchanged session is not rewritten. A moved session moves its event; a removed session removes its event if its day is today or later; days **behind today are left as they were** (the record). A saved event that has disappeared is rewritten fresh. If anything fails the app starts again from nothing remembered.
* **Strays**: from today's midnight onwards an event the app made earlier and no longer knows is removed. Since 2.64 only events with the app's own heading (`CalendarTitles264`: "Rest day", "<sport> 35", "<sport> 2h30min", or a sport alone with notes); any other event is his and is never touched (one of his own with exactly such a heading is taken for the app's). The search window is 2 years back to 3 years ahead.
* The app updates the calendar after every read of the plan and every change of the waiting log. Syncs queue: while one runs, the latest request is kept and run next.
* **Take them out** (`disable`) removes the Training calendar and forgets the events; with an event of his own in it, only the app's events go and the calendar stays (2.64; looked for ten years either way).
* Needs "Settings → Apps → <app> → Calendars → Full Access" if denied.

### 9.8 Zones (`Zones.swift`, `ZonesView.swift`)

The sheet whose name contains "zone" (any case; first match) is read **by shape**, not by fixed addresses; Excel's last answers are read, nothing is recalculated.

1. **Results table**: the first row with a cell reading "Test block" (any case). Its column is the label column; the headings to the right that contain `lthr`, `ftp`, `css`, `weight` are the value columns; a heading containing `date` is the dates column.
2. Below it: the row whose label cell starts with `CURRENT` carries the numbers in use; the last row before it whose label starts with `test` and has a number in any value column is the **latest test**.
3. **Current**: the CURRENT row's values; if all are empty (the CURRENT cell is a formula whose answer is missing), the latest test's own cells are used.
4. **Latest test text**: the test row's label, plus ", " and its dates.
5. **Zone tables**: after the CURRENT row, the first row whose label cell contains "ZONE" is the heading row; each non-empty heading on it is a table: its rows run down the heading's column until a blank, the value is the next column. A table's **kind** is swim if the title contains SWIM, bike if it contains POWER or BIKE, else heart.
6. **Note**: the first row at or after the tables' end whose label starts with "note".
7. **Abbreviations**: after the row reading exactly "ABBREVIATIONS", pairs of label and value until either is empty.
8. Without a results table or without any zone table, there are no zones (`nil`).
* **LTHR** = the current row's value for the heading containing "LTHR", read as a number; ignored if below 60 or above 230.
* **`waitingForExcel`**: there are tables but every value in them is empty (Excel's answers are missing, not "nothing entered").
* **Zone number** of a label: `Z` followed by one digit 1–9 and not another digit ("Z2 — Aerobic" gives 2).
* **Zones named by an intensity text**: `Z` + one digit not followed by a digit and not preceded by a letter; two or more found give the whole range between the lowest and highest ("Z4–Z5" gives 4 and 5; "Z2 + strides" gives 2; "RPE 6" nothing).
* **What a pill shows** (`explain`): heart-rate tables always (rows of the named zones); bike power only for a bike or brick; swim table (whole, all rows) only for a swim; rows with an empty value are left out; empty tables are left out.

**Screens**

* **Zone sheet** (tap an intensity pill; medium and large detents; **Done** at top-right): large intensity text (identifier `zone-sheet-title`); "For you, from <latest test>"; the table cards (rows identifier `zone-row`); if the intensity says RPE and the sheet has an RPE abbreviation, an "RPE" card with its words; for a bike or brick with zones named but no power table: "No bike FTP is entered in the sheet yet, so there are no power zones — heart rate only."; the "waiting for Excel" card, or "Nothing in your zones sheet matches <intensity>." if nothing matched; a small bordered **All your zones ›** link. Without a zones sheet: "Your workbook has no Test Results & Zones sheet, so the app cannot say what this means."
* **Your zones** (Settings → Your zones; navigation title "Your zones"): "IN USE" grid of the current values (title2 digits, grey label) or "No test result is entered in the sheet yet."; "From <latest test>"; the waiting-for-Excel card ("Your zone tables are empty — The sheet works the zones out with formulas, and the numbers Excel had worked out are not in the file any more — another program saved it without them. Your test results themselves are still there. Open the plan in Excel on the Mac once and save it, and the tables fill in again.", identifier `zones-waiting-for-excel`); every table card (an empty value reads "—" while waiting for Excel, else "not entered yet"); the note; "THE WORDS" (abbreviation cards); "Read from the sheet <name> in your workbook. The app never works a zone out itself." Without a sheet: "Your workbook has no Test Results & Zones sheet, or it could not be read. The zones come from that sheet; the app never works them out itself."

### 9.9 Session cost, fitness, fatigue, freshness (`Effort.swift`)

**Cost of a session** = `hours × intensity² × 100`, so one hour at threshold is 100. The intensity comes from the first source that exists:

1. **Heart rate**: `avgHR / LTHR`, only if avgHR > 30 and LTHR > 60; clamped to **0.40 … 1.15**. Source `heartRate`.
2. **Effort** (RPE 1–10): `0.45 + RPE × 0.065`, clamped 0.40 … 1.15 (RPE outside 1…10 is not used). Source `effort`.
3. **Planned zone**, from the plan's intensity text: Z1 0.60, Z2 0.70, Z3 0.82, Z4 0.92, Z5 1.05; a range is the **mean** of the zones found (digits 1–5 following a `Z`). Source `planned`.
4. Otherwise no cost (source `none`).

No minutes (≤ 0) gives no cost. Heart rate reads low in water, so a swim's cost is modest (the app says so).

**Daily cost** (`dailyCost`): for every plan session that is logged, not missed and not rest: actual minutes if > 0, else the planned minutes; plus every **extra that counts as training** (its minutes, average HR and effort; no planned zone). Costs on one day add up.

**Fitness and fatigue** (`form`): from the first day to today, **every day, rest days included**:

```
fitness += (cost − fitness) / 42
fatigue += (cost − fatigue) / 7
freshness = fitness − fatigue
```

Both start at 0 on the first day. The first day is the earlier of the plan's first day and the first day with a cost. Nothing is drawn if the sheet has **no LTHR** (no threshold) or no costs.

**Standing word** from the freshness: below −25 "Deep in it"; −25 up to −10 "Building"; −10 up to 5 "Holding"; 5 up to 20 "Fresh"; 20 and above "Very fresh". The word is shown in lower case beside the freshness figure.

### 9.10 Morning numbers (`Fortnight.swift`, `Sleep.swift`, `Health.swift`)

**Resting heart rate and HRV** (read from Health for the last 16 days):

* Each calendar day is **one value, the last reading written for that day** (a day Health holds twice counts once; Garmin may rewrite a day as it goes on).
* The newest day is shown only if it is **today or yesterday**.
* The **normal** = the average of the earlier days in the 14 days before the newest day (day of newest − 14 up to the day before it), one value per day, and **there is no normal at all until 4 days are there** (`daysNeeded = 4`).
* The result also tells how many earlier days stand behind the normal.
* HRV is the SDNN in milliseconds; resting heart rate in beats per minute.

**Sleep** (`Sleep.asleepSeconds`): pieces from Health with the values core, deep, REM or "asleep" (awake and in-bed are not sleep), read from **18:00 yesterday** (start of today − 6 hours) to now. Each **source's** pieces are laid on one timeline and an overlap counts once; a gap (lying awake) stays a gap. Two sources are two opinions of the same night, never two nights: **the source that saw the most sleep is taken whole**. Nothing recorded gives no sleep value. Shown as hours and minutes.

**Health reading** (`HealthImport`): it asks for workouts, heart rate, walking/running, cycling and swimming distance, resting heart rate, HRV and sleep. Read only; never writes. `enabled` (user switch, default on) can be turned off in Settings; iOS gives no way for an app to give its own permission back.

* *In use* = permission asked (UserDefaults `health.asked`) and enabled.
* iOS never tells whether reading was granted; a refused read looks like an empty day. The app asks again when it has learned to want something new (it asks iOS whether it would put the question).
* **Workouts of a day** (`workouts(on:)`): every workout that **started** on that calendar day in the phone's own time zone, newest first, at most 50. For each: average heart rate over its time span; distance from walking/running, else cycling, else swimming statistics; sport mapping — swimming → swim; cycling or hand cycling → bike; running or track and field → run; traditional or functional strength, core, cross training → strength; rowing → rowing; yoga, flexibility, cooldown, pilates → mobility; walking, hiking → walk; anything else → other. The display name: Swim, Ride, Run, Walk, Hike, Yoga, Rowing, Strength, Core, Cross training, or "Workout".
* **Form values** of a workout: duration = minutes rounded; distance (metres whole for swim, else kilometres to 2 decimals) only if > 0; average HR rounded. **No pace or speed ever.**
* **Summary line**: `formatDuration`, distance (`1.3 km` style above 1000 m, else `N m`), `N bpm`.
* **Probe** (Settings): asks Health for the last 7 days and for anything at all (limit 5) and reports counts, any error and what iOS says about the permission.

### 9.11 Photograph matching (`PhotoMatch.swift`, `Photos.swift`)

* A photograph remembers the key of the row it was taken against, its day and its sport. A row number is not a name (a line inserted in Excel shifts every row), so:
  * If either the photo's key or the owner's key starts with `extra:`, the match is **exact** (the keys must be equal).
  * Otherwise the **sport must agree** (a row that became another kind of session is a different session);
  * then equal keys match; else a non-empty equal **day** matches.
* Two sessions of one sport on one day would share pictures; this is accepted as a smaller harm than pictures that cannot be found.
* **Orphans** are pictures that match no session or extra; they are counted in Settings, kept, and included in the export.
* **Export** is a stored (uncompressed) zip of every picture with the name `<day or undated>_<sport or session>_<title: diacritics removed, other characters become spaces, collapsed, first 40 characters, spaces to dashes>.jpg`; duplicates get `-2`, `-3`.
* **Import** (Settings → Photos → Bring in a zip): takes `.jpg`, `.jpeg`, `.png` files named `YYYY-MM-DD_sport_Title`; matches a session on that day with that sport (title words first: the first 12 characters of the file's title words against the session title prefix; else the first session of that day and sport), or an extra of that day (sport equal or the file says "session"); otherwise keeps it as an **orphan** (counted as imported and as unplaced).

### 9.12 Sharing a session (`ShareText.swift`)

Two plain-text messages; heart rate and effort are **never** in either; the session's photographs go along.

**The whole session** ("brief"):

```
<long date> — <Sport>, <planned length>        (", length" only if planned)
<title>                                          (if any)

  • Intensity: <text>                            (if any)
  • Purpose: <description>                       (if any)
  • <section label>: <text>                      (each section, except one equal to the purpose)

Done — <actual length>   |   Done.   |   Marked missed.     (after a blank line; nothing if still to do)
```

**What you did** (one sentence for the person at home):

* on today: `Just finished today’s <sport> — <figures>.`
* on another day: `<long date>’s <sport> is done — <figures>.`
* then the title on a second line (if any).
* `figures` = the actual time, then the distance with the sheet's distance unit, comma separated.
* The actual time uses the waiting log first, then the sheet.

### 9.13 Number formats

* `formatDuration(seconds)`: `1h 05m` for ≥ 1 hour (minutes zero-padded), `35m` for whole minutes, `35m 20s` with seconds, `42s` under a minute.
* Progress hours: `hoursShort`: under 60 s `0`; under an hour `Nm`; else `Xh Ym` or `Xh`.
* Pace text in "Is it working": bike `32.5 km/h`; others `m:ss /km`; swim `m:ss /100m` (per kilometre ÷ 10); a rounding to 60 s carries into the minute.

---

## 10. Progress

> **2.50:** At a glance is the top of Progress (hours chart first), empty parts are left out with one closing line, and Progress's twelve-week Where the hours went is gone. See 2.50.2.

Source: `ProgressView.swift`. Page colour: Progress violet. Large title "Progress" (identifier `progress-title`). No navigation bar. Cards in this order:

1. **Road card** (always, if there is a plan).
2. If no past session exists: "Nothing has happened yet — Once sessions are behind you, this is where the patterns in them show up." Otherwise, in order:
   1. **Is it working?** (TrendsCard)
   2. **Fitness and freshness** (FormCard)
   3. **Load** (LoadCard, 1.2; id `load`; only when a plan is loaded)
   4. **Twelve weeks** (WeeksCard)
   5. **Where the hours went** (MixCard)
   6. A note "Too early to read much into this." when fewer than 12 sessions have gone by ("N session(s) has/have gone by. The figures below are real, but a fortnight of training is a fortnight — the patterns need more road behind them.")
   7. **So far**
   8. **Consistency**
   9. **Which sport runs behind**
   10. **Missed, or moved**
3. A closing grey caption: "Worked out from the sessions in your workbook each time this screen is opened. Nothing here is stored in the plan, and nothing here writes to it — the totals and the chart on your Progress sheet remain the ones Excel keeps."

### 10.1 Road card

* Top row: the **clock**, big rounded digits in violet and a grey unit: `—` "the race has been" if the race day is past; `Today` "race day" (or "the last day" if the plan has no race); from 1 to 21 days: `N` "day(s) to go"; more: `N` "weeks to go" (weeks rounded up). At the right a round **flag** button (identifier `race-what`, label "What the race is") that toggles the race's own words and the phase list.
* If the flag is open: the race title (identifier `race-title`).
* The race day in long form with the year.
* If there are phases: the **phase bar** (18 points tall): each phase as wide as its days (9.6), in the phase colour (section 11.4) at full strength if it is now, 75 % if past, 55 % if future; the number of sessions in the phase, small, inside the block, placed in the roomier side of today's line, and **omitted if less than 17 points of room**; a thin surface-coloured gap at the end of each block. **Today's line**: 2 points wide, 22 points tall, in the text colour, shown if the plan has started and today is not past the race. Under the bar: "You are in <phase>" and "N of its M sessions done" (identifier `phase-now-done`).
* If the flag is open: an explanation ("Each block is a phase, as wide as it is long, and the figure after its weeks is how many sessions it holds. The line is today. The bar ends at the race, so anything after it has no block.") and one row per phase: colour chip, name, "N week(s) · M" (weeks = max(1, days ÷ 7)) or "after the race" (identifier `phase-row`).
* Three figures in a row: "N done of M"; "<banked> banked of <due> due"; "<all> the whole build" (times as `formatDuration`, `0m` under a minute).
* If any: red "N session(s) behind you was/were never recorded."

### 10.2 Is it working?

Rules in 9.6. If **no** sport has enough sessions: a card with "Not enough logged yet to answer this honestly. It needs 8 sessions of one sport carrying a distance, a time and an average heart rate — there are none yet / there is one so far / there are N so far." (for the sport with most). Otherwise per sport that has enough: the sport name (Swims, Rides, Runs); "then" figure (pace or speed, "at N bpm") → arrow ("↑" green better, "↓" red down, "→" grey level) → "now" figure; "+N% · <verdict>" (verdict texts: "Better — you are covering more ground for the same heartbeats.", "Down a little. Heat, fatigue, hills and a hard block all do this; one stretch is not a verdict.", "Holding steady."); "N logged easy sessions|sessions of every kind, the first X against the last Y." Below: "Not enough yet for swims (3 of 8)." for sports with some but not enough, and a standing footnote.

### 10.3 Fitness and freshness

Shown only when there are **at least 14 days** of the curve (an LTHR exists). Three figures: fitness; "fatigue of the last week"; freshness (signed, with the standing word as its label). A **chart** (150 points tall, identifier `form-chart`) of the last **84 days**: fitness as a violet line with a light area; fatigue as a red dashed line; four evenly spaced date labels ending on today; a key "fitness" / "fatigue". Footnote: "Under zero means you are carrying fatigue, which is where the work gets done; over zero is rested. Worked out from your heart rate where you recorded it, your effort where you did not, and the zone the plan asked for failing both. Heart rate reads low in water, so a swim costs modestly."

### 10.4 Twelve weeks

Only weeks with something in them (planned or actual > 0) are drawn; **hidden if fewer than 3 such weeks**. A bar chart: bars = hours done (the newest week solid violet, others 55 %), a short line (in the text colour) across each bar where the plan asked to reach (the planned hours). X labels: about five (every `ceil(n / 5)`-th counting back from the last, so the newest is always named); Y axis in hours. Lede: "<done> of <planned> asked for over the last twelve finished weeks — N%." or "Nothing planned in the last twelve finished weeks." Footnote explains that this week is not counted.

### 10.5 Where the hours went

Hidden if fewer than 2 sports have hours or plan. A stacked bar of actual shares (sport colours), then a row per sport: colour dot, name, hours, actual %, "plan N%" with a signed point difference in red if the difference is **5 points or more**. Caption: "The balance is within five points of what the plan asked for on every sport." or "<Sports> sit(s) five points or more from the share the plan asked for. That is worth knowing rather than worth worrying about: a block often leans on purpose."

### 10.6 So far, Consistency, Which sport runs behind, Missed or moved

* **So far**: since 2.5 "Of the M sessions due up to yesterday, N were done" (before: "N of M sessions behind you were completed") and ", and K were never answered either way" if any; three figures: done (before 2.5: completed), missed, unanswered; a footnote if any are unanswered ("An unanswered session counts against you here, because a plan you did not reply to is not a plan you kept. Log or dismiss them and this settles down.").
* **Consistency**: lede "N in a row right now." or "The run ended at the last session. Longest so far is N."; figures: "in a row now" and "most in a row" (before 2.5: "current run", "longest run", which read like the sport Run), "of those answered" (done ÷ (done + missed), `—` if none).
* **Which sport runs behind**: lede "<Sport> is furthest behind, at N% of its sessions kept." only if the worst sport has **at least 3 planned**, rate below 99.9 % and there are at least two sports; else "Nothing is being dropped more than anything else." Per sport: colour dot, name, a bar, percent, "done/planned".
* **Missed, or moved**: lede "N session(s) was/were moved rather than lost, against M missed outright." or "M session(s) missed, and none rescheduled." or "Nothing missed and nothing moved."; two figures; footnote "Moving a session rewrites its date in the workbook, so the sheet keeps no record that it ever moved. This app remembers its own moves since <date>, on this phone only. Anything rescheduled in Excel or in the web app is invisible here."

---

## 11. Colours and marks

Sources: `Theme.swift`, `Components.swift`. Every colour is `sRGB`; a pair is *day / night* (the screen follows the system appearance).

### 11.1 The ground and text

| Name | Day | Night | Stands for |
|---|---|---|---|
| `bg` | `#F6F8F8` | `#0A1F1F` | page ground (dark teal at night) |
| `surface` | `#FFFFFF` | `#1A3535` | cards |
| `surface2` | `#EEF3F3` | `#21403F` | pills, quiet fills |
| `text` | `#16302F` | `#FFFFFF` | main text |
| `secondary` | `#5C7373` | `#A0B8B8` | captions, labels |
| `border` | `#DCE6E6` | `#2A5555` | hairlines, unframed cards |
| `danger` | `#C81E1E` | `#FF6B6B` | missed, red buttons, warnings, "taken away", worse trend |
| `tomorrow` | `#E8F1FB` | `#122B3D` | the pale blue ground under TOMORROW on Today |

### 11.2 The four page colours

| Name | Day | Night | Page | Also means |
|---|---|---|---|---|
| `today` | `#00875A` | `#00C97B` | Today | **done** (green tick and frame), the main action (Save, Done, Log), "waiting to sync", a box you changed, a good morning delta |
| `plan` | `#1266C8` | `#3B9EFF` | Sessions | Move; the plan bar |
| `progress` | `#7C3AED` | `#C084FC` | Progress | fitness line, week bars, the clock |
| `settings` | `#5A6B7B` | `#94A3B8` | Settings | |
| `extraHour` | `#DE9B26` | `#F0B855` | — | the amber block on the hour in the extra-time blocks |

### 11.3 Sport colours (`sportHex`; the same by day and night)

| Id | Hex |
|---|---|
| swim | `#4F87F8` |
| bike, brick | `#FFD60A` |
| run | `#85CE6C` |
| strength | `#FF8C1A` |
| rowing | `#0D9488` |
| mobility | `#8650FE` |
| race | `#EF4444` |
| rest (and breathing, meditation, walk, hike, ski, Something else) | `#64748B` |
| any other id | `#22D3EE` |

**Sport ink** (a colour that carries words): by day the sport colour multiplied by 0.55 (darker, so the bike's yellow reads on white); at night the sport colour itself, except rest which is `#A3B1C2` (the slate is too dim on dark cards at 2.8 : 1).

**Sport icon** (`Theme.icon`): swim, bike, run, strength, mobility have their own glyph; brick uses the bike glyph; rest uses a moon (`icon-rest`, since 1.2; the check means done and nothing else); everything else `icon-other`. Glyphs are hand-drawn template images in the asset catalog (`icon-*`), tinted by the view: back, bike, breathing, camera, check, clock, cloud, counts, heart, hike, meditation, mic, mobility, other, pen, plan, plus, progress, race, rest, rowing, run, settings, share, ski, strength, stretch, swim, sync, today, walk, yoga.

### 11.4 Phase colours

A fixed ramp of eight stops, from cool to warm: `#4F87F8`, `#18A5B8`, `#14A37A`, `#85CE6C`, `#D8B931`, `#FF8C1A`, `#F0603C`, `#EF4444`. The i-th of n phases takes the colour at `i / (n − 1)` along the ramp (blended in sRGB between neighbours); with one phase the first stop. In the bar: now = 100 %, past = 75 %, future = 55 % opacity.

### 11.5 Marks (what each shape means)

> **2.50:** the week hairline and its notch, the per cent and the striped plan bar on Sessions are gone; new: chevron + word = unfolds, More = a menu of words, ▾ = a menu opens, green tick / orange ! on Your plan is safe, the six page marks on the tabs. See 2.50.8.

| Mark | Where | Meaning |
|---|---|---|
| **Solid block** (sport colour) | week strip, key | recorded (done) |
| **Light block** (sport colour at 34 %) | week strip | still to do |
| **Hatched block** (diagonal lines every 4 points, 1.4 wide, at 80 %) | week strip, Sessions bar | marked missed |
| **Dotted block** (activity colour at 22 % with a dashed outline, dash 2/2) | week strip, extra cards (dashes 4/3, 1.5 wide) | an extra, outside the plan |
| **Flat grey line** (3 points tall) | week strip | rest day |
| **Moon** (`icon-rest`, grey-blue) | rest card, rest rows | rest day (1.2; was a check) |
| **Dotted purple bar** (Progress violet at 22 % with a dashed outline, dash 2/2, stacked above the solid one) | Load card | load from outside the plan (hikes, gym, anything not in the plan) |
| **Solid purple bar** | Load card | load from sessions in the plan |
| **Five faces** (bad, tired, OK, good, great) | Today, morning question | how he felt this morning |
| **Row of numbers 1 to 10** | session page, extra page, Load card | how hard it was |
| **Grey 2-point stub** | Load card (empty week), Mornings (no answer) | nothing recorded |
| **Green circle with a white check** (26 points) | session and extra cards, detail header | done — and nothing else since 1.2 |
| **Paler green tick** (60 %) | extra cards, extra bars | an extra is done, but it is not part of the plan |
| **Tiny tick** (7 or 10 points, with a ring in the card colour) | done bars on the week strip | done |
| **Green 2-point frame** | session card | done |
| **Red 2-point frame at 70 %** | session card | missed |
| **Plain card** | session card | still to do |
| **Red framed card** | Today | logging has waited a day |
| **Green pill "Waiting to sync"** | card, session | recorded on the phone, not yet in Dropbox |
| **Red pill "Missed"** | card | missed |
| **"counts" mark pill** | extra card | this extra counts as training |
| **Camera pill with a number** | card | the number of photographs |
| **Micro-thumbnails** (30 × 30) | card corner | the first three photographs |
| **Round grey pen** (30 points) | list rows, session, extras | adjust logged data |
| **Small blocks, green, every 4th amber** | week card | extra time that counts as training: a block per quarter hour, amber on the hour |
| **Green hairline with a grey notch** | week card | week's done time; notch = where the week should stand after today |
| **Sport-coloured pill with `›`** | session detail | intensity: tap to see what it means for you |
| **Plan bar (blue)** | Sessions | solid done, hatched missed, light to do |
| **Green outline on a box** | forms | the box was changed |
| **Green arrow ↑ / red ↓ / grey →** | Is it working | better / down / level |
| **Green / red / grey bracket** | morning line | good way / bad way / about as usual |
| **Orange "TEST COPY"** | Today | the file's name contains "test" |
| **Red small button** (Disconnect, Discard, Stop, Take them out) | Settings | takes something away |
| **Flag button** | Progress | what the race is |
| **Heart glyph** | Log details, Fill from Garmin, Health notes | numbers from Apple Health are available |

Pills: footnote semi-bold text in a capsule of the surface2 colour (`Pill`); `MarkPill` is the same with a glyph. Cards: radius 14. Buttons in Settings: caption bold, bordered, mini; a filled one only for the one or two that start something.

---

## 12. Settings, the guide, What's new

Sources: `SettingsView.swift`, `DropboxViews.swift`, `Guide.swift`, `PhotoViews.swift`.

### 12.1 Settings, top to bottom

> **2.50:** Settings starts with Away, My week shape, Reminders, Connections and Your plan is safe; Apple Health, Garmin, Claude, Calendar and Dropbox are only in Connections (each row opens its page); the five storage rows are on Where your plan is kept. See 2.50.4. The list below is the 1.x Settings.

Large title "Settings" (identifier `settings-title`).

1. **YOUR PLAN**
   * *Dropbox connected*: a row with the file name (or "No plan chosen yet") and a line (see below) and a **Change** button when a plan is chosen. If no plan is chosen: a filled **Choose your plan in Dropbox** button. Otherwise, under it, a quiet grey "Read it again now" (identifier `settings-read-again`; it calls refresh).
   * The row's line: "Pick the workbook the app should log into" if none chosen; else "TEST COPY · " (if the name contains "test") plus the read line: "Read just now", "Read <n minutes ago>", or "Copy on this phone, read …", or "Not read yet".
   * *Not connected*: a row "Not connected to Dropbox — Connect, and the app reads your plan from Dropbox and writes your logging into it."; a filled **Connect Dropbox** button ("Connecting…" while signing in; after sign-in the Dropbox browser opens); a grey **Or open a copy from Files, read only** button; if a Files copy was chosen, a row with its name and "Read only · <read line>".
   * Any problem text (the sign-in problem or the Store's last problem) in red.
2. **WAITING TO SYNC** (only when connected): "Nothing waiting — Everything logged on this phone is in Dropbox" (or "Sending…"); else one row per queued entry with the title (an extra shows "<Activity> · extra" or "<Activity> · extra, adjusted"), the line "<short date> · <last error or "waiting">", and a red **Discard** button; then **Send now** ("Sending…" while sending).
3. A grey one-line summary of what the app made of the sheet: `<sheets> · <N> sessions · <duration unit> and <distance unit> · done is written <done value>`.
4. **YOUR ZONES**: a row (chevron) whose title is the current numbers (e.g. "LTHR 148 bpm · CSS 120 sec/100 m": each current value with its label's own name and unit in brackets) or "No zones sheet in this workbook" / "No test entered yet", and a line "From <latest test>. Tap a session’s Z2 or Z4–Z5 for what it means for you." Opens Your zones.
5. **COLOURS AND SHAPES**: the week key (11.5 in the week key form) and "Also one tap away: tap the This week card on Today."
6. **EXTRA WORKOUTS**: a row "N recorded — Walks, yoga, breathing — everything outside the plan, newest first" (chevron) opening the list (8.3).
7. **PHOTOS**: "N photo(s) · X.X MB — On this phone only, and in the iPhone's own backup. Not in the workbook, not in Dropbox." plus "N belong to a session that has since changed — still here, still exported." for orphans (identifier `photos-count`); small buttons **Save all** (writes `workout-photos-<today>.zip` to a temporary file and opens the share sheet; disabled with no pictures), **Bring in a zip**, and a red **Remove all** (identifier `photos-delete-all`; confirmation "Remove every photo? They are the only copies." with "Remove all N" and "Keep them"; the word was Delete before 2.51.1); a result note ("N photo(s) brought in, K without a matching session (kept, counted, exported)." or "That zip could not be read: …"); an explanation line.
8. **APPLE HEALTH** (12.2).
9. **CALENDAR** (12.3).
10. **DROPBOX**: connected: the account (e-mail) or "Connected", the line "The app can read and write only the files you point it at." (plus, if entries are waiting, a warning that disconnecting keeps them on the phone but nothing goes to Dropbox until you connect and choose the plan again), and a red **Disconnect** (deletes the refresh token and the chosen path). Not connected: "Not connected — Use Connect Dropbox above."
11. **THIS APP**: **How this works** (chevron, "The week strip, logging, syncing and what keeps your plan safe") and **What’s new** (chevron, "AMS Workout Sync <version> (<build>)"; identifier `settings-whats-new`).

The **version number** is shown in this row (version and build from the bundle). Settings sections have ids `zones`, `photos`, `calendar` for scrolling.

The Dropbox browser (sheet): a navigation stack titled "Dropbox" listing folders (tap goes in) and `.xlsx` workbooks (plan glyph; tap chooses it and closes the sheet); "No folders or workbooks here." when empty; errors in red; a spinner while loading.

### 12.2 Apple Health section

> **2.50:** now its own page, Settings › Connections › Apple Health (same contents).

| State | Row | Buttons |
|---|---|---|
| unavailable | "Not available on this device — Apple Health is iPhone only." | |
| asked and enabled | "In use — The log form offers the day’s workouts from Health to fill the boxes. Health is only read, never written." | red **Stop**; a caption "Stop means the app never asks Health for anything again. To also take the permission away, open the Health app → your picture → Apps → Workout Sync."; **Open the Health app** |
| asked but not enabled | "Not in use — The app does not read Health. The permission may still be granted in the Health app." | **Use again** |
| denied | "Could not ask — iOS did not let the app ask for access. Open the Health app → your picture → Apps → Workout Sync." | |
| unknown | "Not connected — Let the app read your workouts, heart rate and distances, and the log form can fill itself from what your Garmin sent to Health. Optional." | **Connect** (asks, then enables) |

When in use, a disclosure **What Health hands over** (identifier `health-what`, a chevron that rotates; "showing"/"hidden") opens: "WHAT APPLE HEALTH HAS TODAY" and "…HAD YESTERDAY" (each workout line `<type> · <summary> · <source>`, or "Nothing."; identifiers `health-today-row/none`, `health-yesterday-row/none`); "WHAT APPLE HEALTH HAS FOR THE NIGHT": Sleep ("N.N hours" or "none since 6 pm yesterday"), Resting heart rate ("48 bpm · normal 50 over 13 days" or "· no normal yet (N of 4 days)"), HRV ("64 ms …"); a hint if all three are empty (Garmin Connect shares sleep once switched on; HRV may not be shared); the probe lines (identifier `health-probe`; red "Health said: …" with `health-error`); and, if both days are empty, a hint to switch the rows on in Health. Buttons: **Read Health again** (`health-today-again`) and, only if both days are empty, **Ask iOS for access** (`health-ask-ios`). It loads again when today changes.

### 12.3 Calendar section

> **2.50:** now its own page, Settings › Connections › Calendar (same contents).

* On and allowed: a row "N sessions and rest days in your Training calendar" with "Updating…" / "Not written yet" / "Updated just now · from today to the end of the plan" / "Updated <relative> · from today to the end of the plan" and a red **Take them out**; a segmented control **At a time | All day** (identifier `calendar-kind`); in "At a time" a time picker "The day’s first session starts at"; an explanation text (two variants).
* Denied: "Not allowed — iOS is not letting the app write to your calendar. Settings → Apps → Workout Sync → Calendars → Full Access." and **Open Settings**.
* Not asked / off: "Not in your calendar — Put every session from today onwards into a Training calendar at 06:00, each as long as it is planned, and keep them right when sessions move." with a green **Put them in**.
* Any calendar problem in red.

### 12.4 How this works

> **2.50:** two layers — The basics (six parts) and Everything else (42 parts, folded); see 2.50.6. Since 2.22 the parts are pictures and short lines (GuideContent.swift).

A scrolling page of cards, one per part, in this order: What this app is; Today; Logging a session; The Sessions tab; Missed, Move, Swap; Extra workouts; How syncing keeps your plan safe; Photographs; Before you train; Progress; Your zones; In your calendar; Sending a session; Speaking instead of typing. Each card has a headline and one or more paragraphs. **Since 2.8 the parts also include (in page order) Notes that travel beside the plan; Reminders; Notes beside a log; The pool card; From your watch on a done session; Favourite sessions and repeating; Search and print; Keys, Spotlight and Siri; Away; Your race page; Shoes and bikes (see D.16).** **Since 2.1 there is also the part "On a session's page" (after "Logging a session"). Since 1.2 there is also "Signs in this app", and since 2.0 two more parts, "Where the plan lives" (after "What this app is") and "Changing the plan" (after "Missed, Move, Swap"); "How syncing keeps your plan safe" became "How your plan is kept safe" and every part says what is true before and after the switch.**

### 12.5 What's new

A scrolling page of cards, newest first, each with the version and build, the date, a green headline and bullet paragraphs. Entries run from "0.1 (1) Read only" to "2.8 (84) Forty-one things you picked: Body in more depth, reminders, away mode, a race page, notes beside a log, Garmin on a done session, and Claude on your week". Every release adds an entry at the top.

### 12.6 The name in the app's texts (done in 1.2)

Done in 1.2 (73): `project.yml` (`CFBundleDisplayName` `Triathlon`, `CFBundleName` `AMS Triathlon Training`, the Health read and update texts), the What's new row in Settings ("AMS Triathlon Training <version>"), the Health and calendar help lines ("Apps → Triathlon"), the Health help in the log form, the guide and the README. The version test (`testOpensOnTodayAndSettingsShowsTheVersion`) matches `AMS Triathlon Training \d+\.\d+ \(\d+\)`.

Left on purpose: the bundle id, the URL scheme `amsworkoutsync`, the target, scheme, folder and Swift package names, the UI test file name `WorkoutSyncUITests.swift`, and the old name in What's new entries up to 1.1 and in the guide's one sentence that says the app used to be called Workout Sync.

---

## 13. Colours of state, in one table

| State | Session card | Week bar | Sessions bar |
|---|---|---|---|
| Still to do | plain, grey border not drawn | sport colour at 34 % | light blue |
| Done | green frame and tick | solid sport colour with tick | solid blue |
| Missed | red frame at 70 %, red "Missed" pill | hatched | hatched blue |
| Done, waiting to sync | green frame and tick, green "Waiting to sync" pill | as done | as done |
| Moved, waiting to sync | "Moved · waiting to sync" pill | on the new day | |

---

## 14. Tests, checks and tools

### 14.1 How tests run (`.github/workflows/tests.yml`)

Workflow **Tests** runs on every push, every pull request and by hand. Runner `macos-15`, 30-minute limit. The repository is public so GitHub's Mac runners are free. Steps:

1. Show Xcode and the available iPhone simulators.
2. Install XcodeGen and generate the project.
3. Pick an Xcode that has an iPhone simulator (keep the current one if it has; otherwise the newest installed that has one; fail with an error if none).
4. Pick the highest-numbered iPhone simulator on the runner.
5. **Model tests**: `swift test --package-path Core` (seconds, no simulator).
6. **Soak**: build the `soak` product and run it for 3 rounds against `UITests/Fixtures/plan.xlsx`.
7. **UI tests**: `xcodebuild test` on the simulator, unsigned (`CODE_SIGNING_ALLOWED=NO`), result bundle `TestResults.xcresult`.
8. On failure the result bundle is uploaded as an artifact `TestResults`.

A red run means the build is not fit to send to TestFlight. All fixtures are invented; the user's real plan is never used.

Local equivalent: `xcodebuild test -project AMSWorkoutSync.xcodeproj -scheme AMSWorkoutSync -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -derivedDataPath /tmp/amsws-dd CODE_SIGNING_ALLOWED=NO`.

### 14.2 Model tests (`Core/Tests/WorkoutCoreTests`, XCTest; fixture `Fixtures/plan.xlsx`)

| File | Covers |
|---|---|
| `BrokenWorkbookTests` | a workbook with nothing recognisable is refused quietly; a plan with no Extras sheet reads; zones survive a workbook without them; the same extra is never appended twice; an extra with a rubbish date is not placed on a wrong day |
| `EffortTests` | an hour at threshold is 100; hard vs easy hour; linear in time; fallback order and source named; no time is no cost; zone ranges at their middle; an absurd heart rate is held inside; rest lowers fatigue faster than fitness; curves cover every day; a backwards range is refused; the standing words; only done work costs; a day adds up; only extras that count are counted |
| `ExtrasWritingTests` | an extra is appended to the first free row; it reads back as itself; writing it twice does not double it; a correction writes only the boxes named |
| `FortnightTests` | this morning against the days before; a day held twice counts once; the last reading of a day stands; no normal until enough days; yesterday stands until today arrives; an old reading is not this morning; older than a fortnight is left out |
| `LoadTests` | five rules (1.2): load is minutes × how hard; the score falls back in order and says which; a Health workout already written down is not counted twice; weeks add up and a usual week is the four before this one; the morning question is answered once a day |
| `PhotoMatchTests` | the plain row match; a shifted row does not orphan; the sport must agree; another day's session is not it; a moved session keeps its pictures; an extra matches exactly; a photo with no day falls back on nothing |
| `ProgressTests` | a week adds up what is in it; each week keeps its days; days outside the window are left out; a sport with nothing is not listed; an empty plan says nothing; the weeks asked for; a phase after the race gets no block; a phase straddling the race is cut; blocks never exceed the bar; weekly figures stop at the week just gone; Monday leaves the new week out; a phase knows its session count and done count; phases add up to the road's totals |
| `ReadingTests` | durations as typed; things that are not durations; durations written back in the sheet's unit; numbers written as Excel would; the week starts on Monday (also across month and year); day counting across month ends; a non-day key is refused; only an altered box is written; emptying a box is a change; an extra knows whether it counts by its kind; an unknown activity keeps its row; every activity has its own mark; every pattern in the reader compiles; **`QueueTests`**: an entry from an older app still reads, an entry from a later app does not take the others with it, the queue round-trips through its file |
| `SleepTests` | one night is its own length; the same night twice counts once; phases inside a whole night count once; a waking stays out; two devices are not added; nothing recorded is nothing |
| `WriterSoakTests` | awkward values (Swedish letters, long note, decimals, zero, emptied cell, a cell twice) survive; many writes in one go; write then empty leaves nothing; the file is still a workbook after a series of writes |
| `WritingTests` | a cell written comes back out; the rest of the workbook is untouched; an emptied cell empties the cell; a workbook survives being saved twice; rubbish is refused rather than guessed at |

### 14.3 UI tests (`UITests/WorkoutSyncUITests.swift`)

Controls are found **by accessibility identifier, never by words**. Every test starts clean (`AMSWS_RESET`) on the fixed day **Wednesday 16 September 2026** (`AMSWS_TODAY`) with the invented workbook `UITests/Fixtures/plan.xlsx` (a plain fortnight plus an invented zones sheet) whose one session that day is a 35-minute run at Z2. Test names:

1. `testOpensOnTodayAndSettingsShowsTheVersion`
2. `testASessionsZoneOpensWhatItMeans`
3. `testTheRaceIsBehindTheFlag`
4. `testLoggingLeavesOnlyAdjust`
5. `testUseFromGarminLeavesThePaceAlone`
6. `testExtraFormOffersGarminFromHealth`
7. `testExtrasUnderDoneCarryTheTick`
8. `testTheSessionsFiltersStayWhileScrolling`
9. `testAnExtraDoneYesterdayCountsInThisWeek`
10. `testTheExtraFormNeverGoesDead`
11. `testTheFormSaysWhenAppleHealthIsOff`
12. `testTheFormOffersWorkoutsOfAnotherSport`
13. `testSettingsSaysWhatHealthHandsOver`
14. `testDeletingEveryPhotographAsksFirst`
15. `testPlusOneMovesTheSessionToTomorrow`
16. `testTheSessionsBarAgreesWithTheFourCounts`
17. `testTodayShowsLastNightsNumbers`
18. `testWithoutDropboxTodayOffersToConnectIt`
19. `testTheTwoQuestionsTakeOneTapEachAndLoadCounts` (1.2)

### 14.4 Mac command-line checks (`Core/Sources/*`)

| Product | What it does |
|---|---|
| `plan-dump` | prints every session of workbooks as JSON (for parity with the web app) |
| `write-dump` | applies logging scenarios to copies of workbooks (for parity) |
| `sync-check` | runs the whole sync engine against a file-backed fake Dropbox: a queue of four in one upload; a conflict retried; a second conflict refused; a reworded row followed; a row changed to another sport refused; one bad entry not blocking the rest; verify refusing bad bytes; the overlay and swap list; extras appended without doubling |
| `form-check` | checks the log form's shape against a workbook |
| `stats-dump` | prints the Progress figures as JSON |
| `zones-dump` | prints the zones read |
| `soak` | "weeks of use in seconds": rounds of four logged sessions, a missed mark, a move and two extras through the real sync engine, with a file saved in Excel before one upload so a conflict is survived; then every logged session's minutes, every missed mark, every move's date and unchanged words, every extra exactly once, and that every cell on every other sheet is as it was; ends "errors: none"; works on a copy |

### 14.5 Parity tools (`tools/`, see `tools/README.md`)

The native reader and writer are line-for-line ports of the web app's, and are proven against it:

* `parity.py` (reading, field by field), `write-parity.py` (writing: same parts, same order, same headers and CRC; unchanged parts the same compressed bytes; changed parts the same bytes once unpacked), `stats-parity.py` (Progress figures), `zones-parity.py` (an independent reader in openpyxl).
* `make-scenarios.py`, `make-edge-books.py` (eight workbooks that reach rare branches: no calcPr, formulas and calcChain in result columns, date-styled dates, the 1904 date system, h:mm:ss durations, one row per section, a stale dimension), `js-dump.js`, `js-write.js` (web app side).
* The icons come from the central AMS-Icons package since 2.4 (the `tri…` app marks; `make_assets.py` is gone); `render-icon.js` and `app-icon.svg` make the app icon; `ExportOptions.plist` is the App Store Connect export.
* These need the web app served on `http://localhost:7810/`, Playwright and Chrome. Every change to the writer or to `buildEdits` must be re-run through them before it ships.
* Build the mapping in any harness with `Plan.mapping(for:)`, never the bare `autoDetect`: otherwise the duration unit stays hours and a harness writes seconds into a minutes column.

### 14.6 DEBUG launch switches

Compiled **only in DEBUG** builds; none exists in a release build. Pass them as environment variables (`SIMCTL_CHILD_<NAME>=…` with `xcrun simctl launch`, or `launchEnvironment` in UI tests).

| Variable | Effect | Source |
|---|---|---|
| `AMSWS_TODAY` | Fixes "today" to a day key (`YYYY-MM-DD`) | `Store.swift` |
| `AMSWS_FILE` | Reads this local workbook instead of Dropbox/Files; refresh then does nothing | `Store.swift` |
| `AMSWS_RESET` | Clears the queue, the move log, the Health marks and Health settings at start; since 1.2 also deletes `diary.json` | `Store.swift`, `Health.swift`, `Diary.swift` |
| `AMSWS_SHOW_BUTTONS` | `canLog` is true without Dropbox | `Store.swift` |
| `AMSWS_FAKE_PATH` | Pretends a Dropbox path is chosen | `Store.swift` |
| `AMSWS_FAKE_CONNECTED` | Pretends Dropbox is connected (account shown as an example address) | `Dropbox.swift` |
| `AMSWS_FAKE_HEALTH` | Health is "asked and in use"; three invented workouts for any day (a ride, a walk, a pool swim); since 1.2 also four invented Health workouts for Load (a 147-minute hike 2 days back, a 40-minute strength 4 days back, a 195-minute hike 9 days back, and 12 minutes of breathing 1 day back, which is not load); invented morning numbers (sleep 7.4 h, resting 48 vs 50, HRV 64 vs 58, 13 days); a fake probe | `Health.swift` |
| `AMSWS_FAKE_PHOTOS` | With a session key as value: creates two invented pictures for it if the index is empty | `Photos.swift` |
| `AMSWS_FAKE_SPORT` | The sport those fake pictures carry (default run) | `Photos.swift` |
| `AMSWS_CALENDAR` | Switches the Training calendar on at launch (if iOS already granted access) | `TrainingCalendar.swift` |
| `AMSWS_TAB` | Opens on `today`, `plan`, `body`, `progress` or `settings` (`body` since 2.6) | `AMSWorkoutSyncApp.swift` |
| `AMSWS_LIST` | Opens Sessions on `Upcoming`, `Done`, `Missed` or `All` | `PlanTab.swift` |
| `AMSWS_SESSION` | Overlays a session screen for this session key | `AMSWorkoutSyncApp.swift` |
| `AMSWS_LOGFORM` | Opens the log form when a session screen appears | `SessionView.swift` |
| `AMSWS_MOVE` | Opens the Move sheet when a session screen appears | `SessionView.swift` |
| `AMSWS_ZONE` | Opens the zone sheet for the session's intensity | `SessionView.swift` |
| `AMSWS_SHARE` | Opens the "Send it to somebody" dialog | `SessionView.swift` |
| `AMSWS_ZONES` | Overlays the "Your zones" screen | `AMSWorkoutSyncApp.swift` |
| `AMSWS_EXTRAS` | Overlays the extras list | `AMSWorkoutSyncApp.swift` |
| `AMSWS_EXTRA_DETAIL` | Overlays the detail of today's first extra (else the first extra) | `AMSWorkoutSyncApp.swift` |
| `AMSWS_EXTRAFORM` | Opens the extra form on Today: `1` for today, or a day key for that day | `TodayView.swift` |
| `AMSWS_SCROLL` | Scrolls Settings to the section id `zones`, `photos` or `calendar`; with the value `load` scrolls Progress to the Load card (1.2) | `SettingsView.swift`, `ProgressView.swift` |
| `AMSWS_HOME` | 2.0: `app` with `AMSWS_FILE` takes that file in and makes the app the plan's home (no Dropbox needed) | `Store.swift` |
| `AMSWS_MOVEIN` | 2.0: opens the page "The plan moves in" | settings screens |
| `AMSWS_EDIT` | 2.0: opens "Change session" | session screens |
| `AMSWS_CHANGES` | 2.0: opens "Changes to the plan" | settings screens |
| `AMSWS_TEST` | 2.1: `1` opens the test list in Your zones; `new` opens the page "Enter a test result" | settings screens |
| `AMSWS_SAFETY` | 2.1: `1` opens "Safety copies" | settings screens |
| `AMSWS_RIDES` | 2.1: `1` opens "Thursday rides" | settings screens |
| `AMSWS_GARMIN` | 2.1: `1` opens a session with the Garmin card | session screens |
| `AMSWS_FEEL` | 1.2: `1` to `5` answers this morning's question with that face; `week` fills the thirteen days before today (pattern 3 4 4 2 3 5 4 3 · 4 2 3 4, one day left unanswered) so the Mornings bars have something to draw | `Diary.swift` |
| `AMSWS_SIDE` | 2.2: `today`, `plan`, `sessions`, `body` (2.6), `progress` or `settings` opens the wide look on that row | `WideRoot.swift` |
| `AMSWS_PLAN` | 2.2: `week`, `month` or `year` opens the Plan page on that view | `WideRoot.swift` |
| `AMSWS_DEVICE` | 2.2: `phone`, `ipad` or `mac` fakes the kind of device (screens and tests on any simulator) | `Device.swift` |
| `AMSWS_FAKE_CLOUD` | 2.2: a folder path used as the app's iCloud folder (`Sync/` is made inside it); iCloud is also switched on in a run that has `AMSWS_FILE` or `AMSWS_RESET`, which otherwise run without iCloud; the quiet look is every 3 seconds instead of 30 | `PlanCloud.swift` |
| `AMSWS_CLOUD_SEED` | 2.2: with `AMSWS_FAKE_CLOUD`, a workbook path; if the fake folder has no `plan.json`, the plan taken in from that workbook is written there, with an invented iPhone device file, as if an iPhone had put it there | `PlanCloud.swift` |
| `AMSWS_CLOUD_PAGE` | 2.2: `1` opens Settings → iCloud | `SettingsView.swift` |
| `AMSWS_WAITING` | 2.2: `off`, `working`, `none`, `excel`, `ready`, `update` or `problem` forces one state of the page an iPad or Mac shows before the plan has arrived | `WaitingForPlanView.swift` |
| `AMSWS_FAKE_GARMIN` | 2.2: invented Garmin numbers (read at 07:12, HRV 64, sleep 7 h 20, resting 47, Body Battery 71, stress 28) and "a key is saved", no network, no key | `GarminKey.swift`, `GarminReader.swift` |
| `AMSWS_GARMIN_PAGE` | 2.2: `1` opens Settings → Garmin | `AMSWorkoutSyncApp.swift` |
| `AMSWS_MORNING_PLATE` | 2.2: `1` opens the plate "Garmin, this morning" with invented numbers | `AMSWorkoutSyncApp.swift` |

For a calendar check: `xcrun simctl privacy <udid> grant calendar com.schabbauer.AMSWorkoutSync`, launch with `SIMCTL_CHILD_AMSWS_CALENDAR=1`, then read the simulator's calendar database (`tools/README.md`).

### 14.7 How a release is made

1. Change the code. Every build adds an entry at the top of `WhatsNewView.releases` in `Guide.swift`; when behaviour changes, the matching part of `GuideView.parts` is updated; this specification is updated.
2. Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` (App Store Connect refuses a build number it already has). Run `xcodegen generate`.
3. Run the model tests and, for the writer or `buildEdits`, the parity tools (14.5). Push; the **Tests** workflow must be green.
4. **TestFlight** — two ways, same result:
   * On the Mac: archive with `-allowProvisioningUpdates`, export with `tools/ExportOptions.plist` (`method app-store-connect`, `destination upload`, automatic signing), which uploads to App Store Connect; TestFlight internal group "Me".
   * On GitHub: workflow **TestFlight** (`.github/workflows/testflight.yml`), started by hand (`workflow_dispatch`). Runner `macos-26` (Apple refuses anything built with an SDK older than iOS 26), 60-minute limit. It needs three repository secrets (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, an App Store Connect API key) and stops at the first step if any is missing. Steps: write the key to the runner; use the newest Xcode; read the version and build from `project.yml`; install XcodeGen and generate; **archive** unsigned-for-distribution (ad hoc `-` identity, **keeping the entitlements file**: blanking it once shipped seven builds with no HealthKit entitlement); **check the archive carries the HealthKit entitlement** and fail if not; **export and upload** with `-allowProvisioningUpdates` and the API key; on failure keep the export and logs for 5 days. Ad hoc archiving avoids minting a new Apple Development certificate on every runner (an account has a certificate cap).
5. Apple takes a few minutes to process the build.
6. Workflow **Crash reports** (`crash-reports.yml`, by hand, input `how_many`, default 3) fetches the newest TestFlight crash reports for bundle id `com.schabbauer.AMSWorkoutSync` from App Store Connect with the same key (read only) and prints them and keeps them as an artifact `crash-reports`.
7. The code lives in its own GitHub repository; commit and push with every release.

---

## 15. Surprising or doubtful things found while writing this (as the code is today)

These are described so the next author can decide. Nothing here was changed.

1. **Refresh is skipped while anything is waiting** (while Excel is the home; since 2.0, once the plan lives in the app, `refresh()` returns at once and a stuck entry no longer blocks reading the plan, because there is nothing elsewhere to read). `Store.swift:273`: `refresh()` with a non-empty queue calls `syncNow()` and returns. If the sync cannot write an entry (for example "no longer in the workbook"), nothing is uploaded, no new copy is parsed, and the plan on screen is not refreshed from Dropbox until the entry is sent or discarded.
2. **"Logged on" is the sync time.** `Sync.swift:710–711` sets `completedAt = now` at sync; no screen sets `completedAt` (checked: no write to it in `App/Sources`). A session logged offline gets the date it was *sent*.
3. **Distance in a shared message.** `ShareText.swift` `doneFigures` prints a waiting distance with the **sheet's** unit even if the entry was typed in the other unit (a swim typed in metres on a kilometre sheet would read as metres labelled "km").
4. **Two speed-like boxes on a bike.** `LogForm.swift:664, 682`: the bike form offers "Average speed" (the *pace* column) and "Speed" (the speed column) in the same form; the session screen shows only the pace column, labelled "Speed".
5. ~~Guide has no "Signs in this app".~~ Closed in 1.2.
6. **Out-of-date comments.** `Store.swift:5–17` says the app "cannot write even by accident" and "nothing here ever opens the file for writing" (it writes through Dropbox); `Writer.swift` header says "Nothing in the app calls this yet"; `Mapping.swift` header says the Sheet setup screen is not part of the app (true, but the detection is final: there is no way to correct a wrong guess).
7. **Hard-coded app name in a row.** `SettingsView.swift` What's new row text "AMS Workout Sync <version>".
8. **Conflict detection by text.** `Dropbox.swift` treats HTTP 409 as a conflict when the body merely contains the word "conflict".
9. **Orphans can still match.** `Photos.swift` `importZip` stores an unplaced picture with an empty key but the day and sport from its name; `PhotoMatch` can then show it against a session of that day and sport (it would normally have been placed already).
10. **The Today empty state promises read-only** ("This app only reads it") while the Settings flow can connect Dropbox for writing; the text is only true for the Files path.

---

## New in 1.2 — the two questions and load

Release 1.2 (73), 24 November 2026. Sources: `Core/Sources/WorkoutCore/Load.swift`, `App/Sources/Diary.swift`, `FeelViews.swift`, `LoadViews.swift`, and the spots named below. All examples are invented.

### N.1 The name change

* **Changed.** The shown name is **AMS Triathlon Training**. Under the icon the home screen reads **Triathlon** (`CFBundleDisplayName` `Triathlon`; `CFBundleName` `AMS Triathlon Training`). The version is 1.2, build 73 (`project.yml`: `MARKETING_VERSION` 1.2, `CURRENT_PROJECT_VERSION` 73). The Health read and update texts and the Settings "What's new" row use the new name; the help lines say "Apps → Triathlon" (the name iOS lists the app under).
* **Not changed.** Bundle id `com.schabbauer.AMSWorkoutSync`, URL scheme `amsworkoutsync`, the Xcode target, scheme and folder names, the Swift package `WorkoutCore`, the repository. The data (workbook choice, waiting queue, move log, Health marks) carries on; nothing is set up again. The plan still lives in the Excel file.

### N.2 The morning question

* **Where.** On Today, directly under the morning line (`TodayView.swift`, `FeelCard`; list in 5.1 item 4). Heading "How do you feel?" (identifier `feel-question`).
* **The five answers**, each a drawn face with a word under it (`FaceMark`; the faces differ only in the mouth; "Tired" has closed eyes), stored as a number: **1 Bad, 2 Tired, 3 OK, 4 Good, 5 Great** (`Feel`). Identifiers `feel-1` … `feel-5`; the spoken label is the word.
* **Once a day.** The card shows only while today has no answer (`FeelLog.asks`). One tap answers and the card is gone until tomorrow. A day holds one answer; a second tap the same day replaces it, it never adds.
* **Changing it.** The answer is added to the morning line as `Feeling good` (`Feeling OK` for 3; spoken "Feeling good"). The line shows even when Health gave no numbers if an answer exists. A tap on the line (only when there is an answer) brings the card back with today's answer outlined; one tap replaces it and the card goes again.
* **Storage.** On this phone only, in `diary.json` in Application Support (see N.4 for the whole file). The workbook has no column for it and nothing is written to Excel or Dropbox. It is not in the waiting queue.
* **Nothing reacts to it.** No other screen, number or colour changes with the answer, no advice, no reminder. Its only other appearance is the Mornings bars on the Load card.

### N.3 "How hard was it?"

* **Where.** `HowHardCard`: heading "How hard was it?" (identifier `how-hard-question`) and a row of the numbers 1 to 10 (`EffortRow`, identifiers `effort-1` … `effort-10`, each labelled "n out of 10") with the words "1 very easy", "7 hard", "10 all out" under the row.
* **On a session's page** (`SessionView.swift`), in the place the Done button had, when all of these hold: `canLog`; the session is done; it is not a rest row; the workbook has an Effort column (mapping column `rpe`); and the sheet's Effort figure for it is 0 (empty). Until answered it simply waits there; no reminder.
* **On an extra's page** (`PhotoViews.swift`, `ExtraDetailView`): `canLog`, the extra's Effort is empty, it was not just answered, and the activity is not breathing or meditation. After the tap a line "Effort n / 10 saved" (identifier `extra-effort-saved`) replaces the card.
* **What one tap writes** (`Store.swift`). Only the plan's own Effort column, the same box the log form calls Effort. Nothing new is added to the workbook.
  * Session — `setEffort(workout, score)`: nothing happens unless `canLog` and the score is 1 to 10. It builds a log entry holding only the effort, **except** that if the session already has a waiting entry that is not a "missed" entry, that entry is taken and the effort is added to it. Reason: the screens show the last waiting entry, so a bare number would hide the length just logged. The entry goes through the normal queue (3.6): first on the phone, then sent.
  * Extra — `setEffort(extra:, score)`: an edit of the extra that names only the Effort field (`ExtraField.effort`); the other fields of the entry are copied from the extra unchanged, so only that box is written (9.4).
* **Health workouts** outside the plan have no row in the workbook: their number goes to the diary instead (N.4, "How hard?" rows).

### N.4 Load

**The formula** (`Load.points`): load = **minutes × how hard (1 to 10)**. A score outside 1 to 10, or no minutes, counts 0. Example: a 60-minute run at 5 counts 300; a 147-minute hike left at the guess of 3 counts 441; that week is 741.

**Where the score comes from** (`Load.score`), first that exists:
1. **His own answer**, 1 to 10 (the sheet's Effort for a session or an extra; the diary's answer for a Health workout).
2. **The plan's intensity text** (`Load.fromZone`; sessions only): Z1 2 · Z2 3 · Z3 5 · Z4 7 · Z5 9. A range is the middle of its zones ("Z4–Z5" is 8, "Z1-Z2" is 2.5). If the text has no zone but has "RPE" followed by numbers, those are already on the scale and averaged ("RPE 6–7" is 6.5). Only numbers 1 to 10 count.
3. **A guess of 3** (easy) when nothing else exists.
The card says which of the three it used only as a count (below).

**What counts** (`Load.items`; an item with no minutes is dropped):
* every **done plan session** — not missed, not a rest row; minutes are the sheet's figure, else the planned length;
* every **extra** except breathing and meditation, **whatever its "counts as training" switch says** (a hike is load either way); no plan score exists for it, so it is his answer or 3;
* every **Health workout not already recorded** (next), of **at least 10 minutes**, apart from breathing and meditation (Health's mindfulness and recovery types, marked "mind").

**The matching rule** (`Load.outside`), so nothing is counted twice:
1. From Health's list drop workouts shorter than 10 minutes and the "mind" ones.
2. Take what is recorded, in this order: the done plan sessions, then the extras (`Load.recorded`). For each, look among the Health workouts left **on the same day** for one of a related sport (`kinship`): 0 = the same sport (yoga and mobility are one family, hike and walk are one family; a recorded brick matches a bike or a run); 1 = near enough (a run with a walk, either way; a recorded race with a swim, bike or run). The best is the lowest kinship, then the smallest difference in minutes. It is taken out of the list. **Each recorded thing takes out at most one workout**, so a morning and an evening run are two.
3. A recorded thing that found no related sport and has minutes: take out the workout of that day whose length is within **5 minutes** of it (the closest), whatever its sport — an extra written under another name.
4. What is left is "outside the plan".

**Weeks and "usual week"** (`Load.weeks`, `Load.usual`): a week is Monday to Sunday; items add into the week of their day, in-plan and outside kept apart. Eight weeks are drawn (`Diary.weeks`), the last being the current one. The **usual week** is the average of the (up to) four finished weeks before the current one, leaving out weeks before the first day anything was recorded, so the first month is not averaged with zeros. With no finished week it shows "—".

**The Load card** (`LoadViews.swift`, on Progress after "Fitness and freshness"; title "Load"):
* **Three figures**, rounded, thousands separated: "this week so far" (identifier `load-this-week`), "last week", "usual week".
* **Eight bars**, one per week, the last labelled "now"; the others by the Monday (day and month at the first bar and each new month, the day alone between). Height scales to the tallest week (96 points, at least 5); an empty week is a 2-point grey line. **Solid** (Progress violet) = load from sessions in the plan; **dotted** (violet at 22 % with a dashed outline) = load outside the plan, stacked above the solid part. Identifier `load-bars`; its spoken label lists the eight totals.
* **Key** under the bars: "In the plan" (solid) and "Outside the plan (hikes, gym)" (dotted).
* **Explanation line**: "Load = minutes × how hard (1–10). A 60-minute run at 5 counts 300. Hikes and gym sessions come from Apple Health." and, if any counted activity in the eight weeks has no answer of his own: "N of M had no number from you: counted from the plan's zone, or as 3 (easy)."
* **"How hard?" rows**: Health workouts outside the plan from the **last 14 days** (today and the 13 days before) with no answer yet, newest first, **at most 3 shown**. Each row reads "<short date> · <name> · <length>" with a small **How hard?** button (identifier `load-how-hard`); it opens the number row (identifiers `load-effort-1` … `load-effort-10`); a tap stores the answer, the row goes and the week's load moves. A line "and N more from the last two weeks" follows when there are more than 3.
* **Mornings**: shown only if at least one of the last 14 mornings has an answer. Fourteen small bars, oldest first, height `answer × 4 + 2` points (taller = felt better); an unanswered morning is a 2-point grey stub. Caption "taller = felt better". Identifier `load-mornings`, spoken label lists the words.

**Where Health is read** (`Health.swift` `found(from:to:)`, `Diary.readHealth`): every time the app comes to the front (`AMSWorkoutSyncApp.swift`, with `readMorning`), if Health is in use, the workouts from the first Monday of the eight weeks to today are asked for (a workout's id, day, sport, name and length only — no heart rate, no distance). A failed read returns nothing and the last good list is kept.

**Storage — `diary.json`** (`Diary.swift`, Application Support; written atomically): the mornings (`feel`), his answers to Health workouts by the workout's own id (`answers`) and the last list Health handed over (`found`), so the card draws at once. Kept on this phone only. A DEBUG switch removes it (`AMSWS_RESET`). It holds no plan data.

### N.5 What 1.2 deliberately does not do

* No suggestions, no advice, no warning colours, no "too much" or "rest more". Load and mornings are shown, nothing is concluded.
* The plan is not changed by any of it; nothing is moved, added or removed.
* There is no Garmin key and no Garmin call in the app; Health is the only source for what the plan does not hold.
* There is no plan store: the plan stays in the Excel file in Dropbox.
* **Sleep is shown only** (the morning line) and never drives anything: not load, not the question, not any colour.
* Nothing new is written to the workbook; the only written figure is the Effort that already had a column.

### N.6 Signs added or changed

* **Moon** = rest day (rest card, rest rows). It replaced the check, which now means **done and nothing else**.
* **Dotted purple bar** = outside the plan (Load card). The same dotted look means an extra on Today's week strip.
* **Solid purple bar** = in the plan (Load card).
* **Five faces** = how he felt this morning; **row of numbers 1 to 10** = how hard it was.
* **"Feeling good"** on the morning line = today's answer; a tap changes it.

All are also in section 11.5 and in "How this works" ("Signs in this app").

### N.7 Tests and DEBUG switches added

* **Rule tests** (`LoadTests`, seconds): `testLoadIsMinutesTimesHowHard`, `testTheScoreFallsBackInOrderAndSaysWhich`, `testAHealthWorkoutAlreadyWrittenDownIsNotCountedTwice`, `testWeeksAddUpAndAUsualWeekIsTheFourBefore`, `testTheMorningQuestionIsAnsweredOnceADay`.
* **Screen test**: `testTheTwoQuestionsTakeOneTapEachAndLoadCounts` (UI test 19): the question is asked and gone after one tap, the morning line says "Feeling good"; a done session is followed by "How hard was it?" which goes after a tap on `effort-6`; Progress shows the Load card and a Health hike asks its own question, and giving it 9 changes the week's figure.
* **DEBUG switches**: `AMSWS_FEEL` (new), `AMSWS_SCROLL=load` (new value), `AMSWS_RESET` now also clears the diary, and `AMSWS_FAKE_HEALTH` now also gives four invented workouts for Load (14.6).
* Counts after 1.2: model-test files 11 (was 10), UI tests 19 (was 18), DEBUG switches 23 (was 22; the new one is `AMSWS_FEEL`).

### N.8 Housekeeping

Two stray duplicate project folders, `AMSWorkoutSync 2.xcodeproj` and `AMSWorkoutSync 3.xcodeproj` (stale copies from builds 51 and 57), were removed from the repository. `AMSWorkoutSync.xcodeproj` (generated by XcodeGen from `project.yml`) is the only one.

---

## New in 2.0 (74) — the plan lives in the app

Until 1.2 the plan's home was the Excel workbook in Dropbox and the app a careful guest in it. From 2.0 the user may move the plan into the app. It is his choice, by one tap, and reversible for three weeks. Until he taps, nothing in this section is in effect: `home` is `.excel` and sections 3 to 9 describe the app unchanged. Files: `Core/Sources/WorkoutCore/PlanBook.swift`, `PlanImport.swift`, `PlanExport.swift`, `BookOracle.swift`, the end of `App/Sources/Store.swift` ("the plan's home in this app (2.0)"), `Core/Sources/BookCheck/main.swift`.

### P.1 The two homes

`Store.Home` is `excel` or `app`, kept in UserDefaults `plan.home`. `planLivesHere` is `home == .app`.

| | Excel is the home (as before) | The app is the home |
|---|---|---|
| Where the plan is | the workbook in Dropbox (or Files, read only); a cached copy | `plan.json` in Application Support |
| Logging | queued, then sent (9.3) | written into the book at once (`writeHere`, P.4); the queue holds only what could not be applied |
| `refresh()` | downloads, parses | returns at once: "the plan lives here: there is nothing elsewhere to read" |
| `canLog` | Dropbox connected and a path chosen | always true |
| Changing the plan | not possible | possible (P.9) |
| "Waiting to sync" | shown | nothing waits; a stuck entry stays in the queue with its reason but no longer blocks reading the plan |

At start-up, if `plan.home` is `app`, the store reads `plan.json` and publishes it. If the book will not open, `lastProblem` says "The plan kept in this app could not be opened. Its safety copies are untouched — see Settings." and the store falls back to the last cached workbook rather than show nothing.

`publish(book)` sets the displayed plan, extras, zones and mapping from the book (`fromCache = false`, `phase = .ready`) and tells the calendar the plan changed. Everything that reads `plan`, `extras`, `zones` (Today, Sessions, Progress, Load, the calendar, photographs, sharing) therefore works unchanged.

### P.2 The book (`PlanBook`)

A `Codable` document the app owns. Fields:

* `format` (1, `currentFormat`).
* `sessions: [Workout]` — every session, in order: by day, then by the row it had in the workbook, then insertion order (`inOrder`).
* `extras: [ExtraRecord]` — newest day first, then highest row.
* `zones: Zones?`, `weeks: [PlanWeek]` (`number`, `monday` as a day key, `phase`, `tag`; `isEasy` when the tag contains "recovery" or "easy", `isTest` when it contains "test"), `mapping: Mapping` (units and which boxes a session has, as the workbook had them), `origin: PlanOrigin` (`fileName`, `takenAt`, session and extra counts at the move).
* `changes: [PlanChange]` — see P.9; at most 400 are kept, oldest dropped first.
* `stamps: [String: Date]` — when each session (by key) or extra (`"extra:" + id`) last changed. It is what "the newest change wins" will go by between devices; nothing reads it for that yet.
* `removed: [String: Date]` — sessions taken out of the plan and when, so that another device would not bring one back.
* `counter: Int` — how many sessions have been made in the app.

**Permanent session names.** A session keeps the key it had in the workbook (for example `Weekly Schedules!7`: sheet name, `!`, row) for good, whatever is changed or moved afterwards. Photographs (9.11), the move log (3.7) and the Training calendar (9.7) hang on that name, and a session that changed it would quietly lose them. Sessions made in the app are named `App!<n><random>` (P.9).

**`source`.** A `Workout` taken from a single-row workbook line also carries `source`: that row's cells word for word by heading (`[heading: text]`, a formula's cell as its last answer). It holds, for example, the plan week (`planWeek`, from heading "Week") and the key-session star (`isKey`, from heading "Key": any text other than blank).

**Tolerant reading.** `init(from:)` requires only `mapping` and `sessions`; without them there is no book. Every other field falls back (extras `[]`, weeks `[]`, origin invented from the counts, changes `[]`, stamps and removed empty, counter 0). A `Workout` needs `key` and a valid `dayKey`; its other fields fall back, and its sport is classified again from `disciplineRaw`. `PlanChange` also decodes field by field. `missed` is settled on reading: a session is missed when its `done` box holds the plan's own missed word (`mapping.missedValue`, compared after `normalise`). A book written by an older app therefore opens in a newer one (test `testABookFromAnOlderAppStillOpens`).

On disk: JSON, dates as milliseconds since 1970, keys sorted (`encoded()` / `decoded(_:)`).

### P.3 Logging into the book, and the both-ways check

`PlanBook.apply(_ queued: QueuedEntry, now:)` turns the very same queued entries as before into book changes:

1. An entry with an `extra` goes to `apply(extra:)` (below).
2. The session is found by `Sync.findWorkout(for:in:)` or by its key; none → `BookError.noSession`.
3. The entry's weekday names are cleared (the weekday is worked out from the date now); `completedAt` is set to `now` unless the entry is a move or already has one.
4. The cell edits come from **`Plan.buildEdits(session, entry, mapping)`** — the function that wrote the workbook. An empty list means `.dropped`.
5. Each edit is stored as the reader would have read the cell back (`readBack`): a number as its text and number, text trimmed (blank → no value), a date as its day key. A `date` edit moves the session to that day; a `weekday` edit is ignored (it is derived). Nothing about what "logged" means is decided twice.
6. `loggedInSheet` and `logged` come from `Plan.isLogged(results)`; `missed` from the done box; `pending` and `pendingMove` are cleared; the sessions are put in order and the stamp set.

`apply(extra:)`: an edit (`editing` set) changes only the fields named in the target (`ExtraField.*`), keeping the row, and a change of activity also changes the label; the target is found by `ref`, else by day, label and minutes. A new extra is appended on the next row (highest row + 1, at least 2); one already recorded (same `ref`, or same day, label and minutes) is not added twice, which makes a replay harmless. The activity id is found again from its label (`activityID(forLabel:)`, else `other`), as the sheet always did.

**`BookOracle`** (library, so it can run on the Mac against a copy of the real plan as well as in tests) writes one spread of entries twice: into a workbook with the old writer (`Sync.apply`) and into a book made from that same workbook, then reads both and compares session by session and box by box. The spread: a one-tap Done, a full form with awkward text (ö å ä, `<`, `&`, quotes, a decimal comma, a pace), a missed with a note, two moves, a how-hard answer, a second entry on the same session, corrections of two done sessions, a new extra, the same extra again (replay), a correction of it, and a correction of the last old extra. It reports "written / dropped / failed" for each entry on each side (they must agree) and every difference; the book is also saved and read again and compared with itself ("after saving: …"). No difference means logging in the app is what logging into Excel was.

**`book-check`** (`Core/Sources/BookCheck`): `book-check <workbook.xlsx> [today]`. Prints the side-by-side counts and the months, the weeks, the key sessions and the book size, every odd value, the proof verdict, the both-ways result ("differences: none" is wanted), then rehearses the road back: logs the spread into a book, changes one open session (five more minutes, zone Z1, a day later), adds one, removes one rest day, writes the spreadsheet copy and reads it back; and checks that an unchanged book copies to the very same bytes as the workbook. Exit 0 only if all hold. It writes nothing; run it on a copy.

### P.4 Taking the plan in (`PlanImport`)

`PlanImport.read(data, fileName:, today:)` reads the workbook with the app's own readers (`Plan.build`, `Extras.read`, `Zones.read`), then adds what the app never needed while Excel was the home: each single-row session's `source` cells, and the week headings. A week heading is a row whose date column holds a range such as "07 Sep – 13 Sep 2026" (`monday(of:)`: day, month, day, month, year; the year written is the last day's, so a week from December into January starts the year before). The week number comes from the "Week" column, else the running count; the phase and tag from the phase column split on " · ". A plan with no such rows simply has no weeks.

**The proof is taken on the book as it comes back off the disk**: the book is encoded and decoded before it is counted, so what is stored is what he will train from.

**Tally** (`PlanTally`), counted the same way on both sides — `before` from the sessions as `Plan.build` read them, `after` from the decoded book:

* `sessions` — every session; `rest` — sessions whose sport is rest; `training` — all the others.
* `done` — training sessions logged and not missed; `missed` — training sessions marked missed.
* `toCome` — training sessions on `today` or later that are not logged.
* `extras` — every extra; `extrasThatCount` — those that count as training.
* Sessions before today only: `plannedMinutes` — sum of each session's planned minutes (`Plan.plannedSeconds`, rounded to whole minutes per session); `recordedMinutes` — sum of `Load.minutes` for done sessions.
* `months` — for every month with a training session before today: sessions, done, missed, planned and recorded minutes.

The proof lines shown are: Sessions, Training, Rest days, Done, Missed, Still to come, Extra activities, Planned minutes so far, Recorded minutes so far. `PlanProof.matches` is true only when `differences` is empty **and** both tallies are equal. `differences` compares session by session and box by box (day, sport, sport as read, words, phase, blocks, planned, done, missed, and every result box by text and number) and the extras; it also reports a different count, order or a missing session, and stops after 200.

**Oddities** (`Oddity`: `kind`, `place`, `words`), taken in as written, never repaired:

* `order` — rows out of date order within a sheet (one line with a count; the app goes by the date, as it always has).
* `pace` — an average pace written as minutes:seconds with seconds of 60 or more.
* `effort` — a session's or an extra's how-hard value below 1 or above 10.
* `future` — a training session ticked as done on a day after today.
* `restDay` — a training session on a day (before today) that the plan also calls a rest day.

### P.5 The switch

**`Store.takePlanIn()`**: refused with a message if the queue is not empty ("N entries are still waiting to go to Dropbox. Send them first …"). Otherwise it downloads the workbook afresh (DEBUG: `AMSWS_FILE`; else Dropbox; else the cached copy), reads it with `PlanImport.read` and keeps the result in `incoming` with the downloaded bytes. **Nothing is saved.** `cancelTakingIn()` drops both.

**`Store.makeAppTheHome()`** runs only if `incoming` exists, its proof `matches`, the bytes exist and the queue is empty. It then: writes the workbook exactly as downloaded to `plan-original.xlsx`; writes the book to `plan.json` (both atomically; on failure it says "Nothing was changed" and stops); sets `plan.home` = `app` and `plan.switchedAt` = now; publishes the book; and makes the first spreadsheet copy at once (`force`).

Screens: Settings → Your plan → "Move the plan into this app" → Start opens the page "The plan moves in": the button "Take the plan in and count"; the table "EXCEL AND THE APP, SIDE BY SIDE" (Excel's figure and the app's figure for each proof line, a green tick when they are the same, the red word "differs" when not); "MONTH BY MONTH"; "LOOKED ODD IN THE FILE"; the verdict "Everything matches."; the main button "Make this app the plan's home". Words are given in the guide (What's new 2.0). Note the tick: see P.12.

### P.6 Files on disk and keys

| Item | Where | What |
|---|---|---|
| `plan.json` | Application Support | the book |
| `plan-original.xlsx` | Application Support | the workbook exactly as it stood at the switch: the template of every spreadsheet copy and the road back |
| `backups/plan-<yyyy-mm-dd>.json` | Application Support | a safety copy: the book as it was before the first save of that day. Kept only when it does not exist yet; the newest 30 days are kept |
| `plan-left-<yyyy-mm-dd>.json` | Application Support | the book put aside when going back to Excel |
| `Triathlon plan <yyyy-mm-dd>.xlsx` | Documents (Files → On My iPhone → Triathlon) | a spreadsheet copy; the newest eight are kept |
| `plan.home` | UserDefaults | `excel` or `app` |
| `plan.switchedAt` | UserDefaults | when the plan moved in; the three weeks of "Go back" run from here |
| `plan.lastSpreadsheet` | UserDefaults | when the last copy was made |

`save(book)`: encode; keep the day's safety copy (`keepSafetyCopy`: the file that stands on disk before this write); write `plan.json` atomically; publish; then `keepWeeklySpreadsheet`. A failed write sets `lastProblem` ("Could not save the plan on this phone: …") but the book is still shown. `safetyCopies` gives the count and newest day for Settings. Only the plan is in these files; photographs, the move log, the diary and the queue keep their own files (3.x).

### P.7 The spreadsheet copy (`PlanExport.workbook(_:template:)`)

Made from `plan-original.xlsx` by the writer that has always written his plan, so every sheet, heading, colour and formula of his stays. **Only cells that differ are written**:

* For every session that is in the original: the day (and the weekday name, learned from the sheet's own wording), sport, words, planned duration, planned distance, intensity, description, and every result box whose text differs; a box that is now empty is emptied.
* A session taken out of the plan: its row is emptied of what makes it a session (sport, words, description, planned duration, intensity); the row itself stays.
* A session made in the app (not in the original): appended on the first free row after the last used row (+ 2) of the first plan sheet, with its phase, day, weekday, and the boxes above.
* Extras: every row that is new or reads differently is written whole (day, weekday, activity, what, duration, distance, heart rate, effort, "Yes"/"No" for training, notes, ref), through `Extras.ensureSheet`; the Ref heading is added if needed.
* Multi-row sessions (`rows.count > 1`) are not written.
* If nothing differs, the bytes returned are the template itself: an unchanged plan copies to the very same file.

**Read-back check.** Before the bytes are returned they are opened again, the plan is read from them and held against the book: same number of sessions; for each session the day, sport, words, planned, missed and done and every result box; and the extras. A session made in the app is found in the copy by day, sport and words. Any difference throws `PlanExport.Problem.doesNotMatch` ("… It was not saved.") and no file is given out. Photographs and the Training calendar are not part of a spreadsheet.

`Store.spreadsheetCopy()` writes `Triathlon plan <day>.xlsx` into Documents, sets `plan.lastSpreadsheet` and returns the URL (Settings: "Save a copy now" then shares it). `keepWeeklySpreadsheet` runs after every save and after the switch: when no copy has been made for 7 days (or on the switch) it makes one and deletes all but the newest eight. So "by itself every week" means: the first save after a week has passed.

### P.8 Going back to Excel

`Store.goBackToExcel()` is available for 21 days after `plan.switchedAt` (`canGoBackUntil`) while Dropbox is connected and a path is set (`canGoBack`). It downloads the file now in Dropbox and **refuses if its bytes are not identical to `plan-original.xlsx`** ("The Excel file in Dropbox was changed after the plan moved into the app … nothing was done."). Otherwise it makes the spreadsheet copy from the book and original, uploads it against the revision it just read, moves `plan.json` aside as `plan-left-<day>.json`, sets `plan.home` = `excel`, forgets the book and parses the uploaded workbook as before. On any error the plan stays in the app and nothing is changed. The button is red. Since 2.5 it is offered (`canGoBack`) only when `!planIsShared` and iCloud has been checked (`cloud.root != nil` and `cloud.lastMet != nil`); until then `goBackWaits` shows the grey line "Going back to Excel is offered once iCloud has checked whether your iPad or Mac uses this plan too." (`plan-go-back-waits`). The book version is noted when the write-back starts; if a meeting changed the plan while the workbook was being fetched, nothing is written and `homeProblem` reads "The plan changed while it was being written back. Nothing was switched; try again."

### P.9 Changing the plan

Only when `canChangePlan` (`home == .app` and a book). The Store methods `changeSession`, `addSession`, `removeSession`, `undoChange` each call the matching `PlanBook` method and then `save`.

* **`SessionDraft`**: `dayKey`, `sport` (a discipline id: swim, bike, run, strength, mobility, brick, race, rest, other), `title`, `minutes` (always minutes; stored in the plan's own duration unit by `durationToCell`), `intensity`, `purpose`, `isKey`. The page "Change session" shows them as Day, Sport, Words, Length in minutes, Zone or effort, Purpose, Key session.
* **`change(key, to:)`**: the title cannot be emptied (the old one stays); a draft equal to the current one returns nil and records nothing; a bad day throws `badDay`. The session is shaped (sport, words, planned length, zone, description, the star), and a plain one-block session gets one block of words (the purpose, else the title); a plan with warm-up and cool-down columns keeps its own blocks. A moved day also calls `rememberMove` in the Store so Progress "moved rather than lost" counts it. The key is **not** changed, so photographs, the Training calendar and the move history stay with it.
* **`add(draft)`**: counter + 1; key `App!<counter><6 random lowercase letters or digits>`; row `100000 + counter` (above any real row, so it sorts after the workbook's sessions of that day); sheet `App`; phase from the week of that day, else the nearest session's.
* **`remove(key)`**: the session leaves `sessions`, is put in `removed` with the time, and its record is kept in the change (with `undo`).
* **`undo(changeID)`**: an added session goes (and is marked removed); an edited or removed one returns to the plan's side as it was; what was logged since (results, done, missed) stays. A change can be undone once (`undone`).
* **`PlanChange`**: `id`, `at`, `kind` (edit, add, remove), `key`, `title`, `before`, `after` (only what differs, in words, such as "60 min → 40 min"; joined by " · "), `why`, `undo` (the session as it was; nil for an add), `undone`. Settings → "Changes to the plan" lists them newest first with an "Undo" button; an undone one reads "Undone" in grey.

### P.10 Weeks and phases in the book

`week(on:)` finds the heading for the Monday of a day; `phase(on:)` gives that week's phase, else the nearest earlier session's phase, else the first session's.

### P.11 Tests, switches and counts

* **Model tests** (`PlanBookTests`, six, seconds, on the fixture workbook): `testTakingThePlanInChangesNothing`; `testLoggingIntoTheBookIsWhatLoggingIntoExcelWas` (the oracle); `testASessionCanBeChangedAndTheChangeTakenBack`; `testASessionCanBeAddedLoggedAndRemoved`; `testABookFromAnOlderAppStillOpens`; `testAWeekHeadingGivesItsMonday`.
* **Screen tests** (UI tests 20 and 21, controls found by identifier): `PlanHomeUITests` (the page "The plan moves in": counting, the proof, the switch) and `PlanChangeUITests` (changing a session, making and taking one out, taking a change back).
* **DEBUG switches** (compiled only in DEBUG; see 14.6): `AMSWS_HOME=app` (with `AMSWS_FILE`: the same file, taken in, the app as the plan's home, no Dropbox needed); `AMSWS_MOVEIN` (opens the page "The plan moves in"); `AMSWS_EDIT` (opens "Change session" for a session); `AMSWS_CHANGES` (opens "Changes to the plan").
* `AMSWS_RESET` also clears `plan.home` and `plan.switchedAt` (`Store.swift`).

### P.12 What 2.0 deliberately does not do

* No iPad or Mac app, no sync of the book between devices (the `stamps` and `removed` fields are there for it, unused). The plan lives on this iPhone, and in the iPhone's backup.
* The app does not follow the Excel file after the switch; there is no merge from Excel into the app. The only way back is "Go back to Excel" (three weeks) or a spreadsheet copy.
* No page for entering a new zone test; the zones are those the workbook held at the switch.
* No change of a session's several-row blocks (a session whose workbook lines span more than one row cannot be written into a spreadsheet copy) and no editing of weeks or phases.
* Nothing is "mended" on the way in: odd values are shown, not changed.
* No suggestions, no advice, no health claim; the app changes the plan only when told.
* Not in 2.0, said honestly in What's new as "Coming next": iPad and Mac, the morning check with Garmin numbers, suggestions by the rule book, Claude built in, links to Workout Companion and Magic Morning.

**Signs added.** Green word "same" in the side-by-side table = the two figures agree (see P.15); red "differs"; red buttons "Go back to Excel" and "Take out of the plan" take something away; "Undone" in grey; "Lives in this app". **Judgement for the owner:** the green tick otherwise means "done and nothing else" (11.5, N.6); in the side-by-side table it means "the same". This breaks the rule that a mark means one thing in the whole app. The guide says so openly, but a word ("Same") or an equals sign would be cleaner.


### P.13 A copy outside the phone (added during 2.0)

While Dropbox is connected and a plan path is known, `Store.copyToDropboxSoon()` runs after every save of the book: fifteen seconds after the last change, `copyToDropboxNow()` writes `PlanExport.workbook(book, template: plan-original.xlsx)` to `<folder of the old workbook>/Triathlon plan from the app.xlsx` through `Dropbox.uploadCopy` (mode `overwrite`, no revision: the file is written by the app and never read). A failure leaves the copy owed and it is tried again when the app next comes to the front (`refresh()` in app mode). `UserDefaults` key `plan.lastDropboxCopy`; Settings row id `plan-dropbox-copy`. The original workbook is never touched by this. Skipped in DEBUG runs that use `AMSWS_FILE`.

### P.14 Tabs change at once

`BottomBar` sets the tab without `withAnimation`. With the 0.2 s slide, the paged `TabView` could stop half-way between two pages when a tab was tapped after a session had been added from the Sessions tab (caught by `PlanChangeUITests`). Swiping between pages is unchanged. `SessionEditView.save()` also resigns the keyboard before closing.

### P.15 Words, not the tick, in the side-by-side table

The move-in page marks agreeing figures with the green word "same" and differing ones with the red word "differs". The done tick is not used there: it means done and nothing else.


### P.16 Hardening after the expert review (25 Nov 2026, before 2.0 was released)

A data-safety review and 35 adversarial tests (`PlanBookEdgeTests`) changed the following before release:

- **Nothing looks saved that is not.** `Store.save` returns whether the book reached the disk; the screen is updated and the waiting list cleared only then. A failed save leaves every entry waiting and says so. An entry already written is remembered by its id in `PlanBook.applied` (newest 300) and is not written twice if the app was stopped between saving the book and clearing the list. Entries still waiting at launch are written in then.
- **No number that is not a number.** `PlanBook.readBack`, the extras and a draft's length accept finite values only (a typed "Infinity" or "1e999" is dropped); the encoder turns any that still got in into text instead of refusing every later save.
- **Reading is strict about damage, tolerant about age.** A field that is absent takes its default; a field that is present and unreadable throws. `Store.init` then puts back the newest safety copy that opens (the unreadable file is kept as `plan-unreadable-<time>.json`) and says which day it is from; with no safety copy the app shows the problem and does not fall back to the Excel file. A book with `format` above this app's is never saved over (`BookError.newerApp`).
- **The switch re-reads the Excel file at the tap** (`makeAppTheHome` → `finishSwitch`): if it changed since it was counted, it is counted again and shown again. A `plan.json` already there is moved aside (`plan-before-<time>.json`), never overwritten. With Dropbox set but not reachable, an older copy on the phone is not taken in.
- **Going back** blocks logging and changes while it runs, checks the book did not change meanwhile, and recognises a write-back that an earlier, interrupted try already made.
- **Undo.** Only the newest change to a session can be undone (`PlanBook.canUndo`; the list says "Changed again since" on older ones). Undoing an "add" of a session that has been logged takes it out as a removal, which keeps what was logged and can itself be undone. A session moved after a change stays on its day when that change is undone (`PlanChange.afterDay`). A removal is never pruned from the list of changes.
- **An entry means the session it names.** `PlanBook.apply` looks a session up by its key; the looser search by day and wording is used only for an entry that has no key. An entry for a session taken out of the plan is refused, not written into a similar one.
- **Small:** day keys are stored normalised; an impossible date in a week heading gives no week; a corrected "what it was" of an extra is trimmed; the months of the count include anything already logged, so they add up to Done and Missed; the spreadsheet copy carries the key-session star and the week number of sessions made in the app.

Tests: 130 data tests (`swift test --package-path Core`), of which 7 in `PlanBookTests` and 35 in `PlanBookEdgeTests`; two screen tests for 2.0.


## New in 2.1 (75) — tests, safety copies, Thursday rides, lines on a session's page

Four additions. The first three work only once the plan lives in the app (`canChangePlan`, see P.9). The session lines (S.4) show always. Files: `App/Sources/ZonesView.swift` (test list and test page), the safety-copy page, the Thursday-rides page, `SessionView.swift`; Store groundwork in `Store.swift` ("tests and zones", "putting a safety copy back", "changing the plan itself"). The words of the screens are in What's new 2.1.

### S.1 Enter a test result

**Where.** Settings → "Your zones" (identifier `tests-list`): the zone sheet, and under it every test the plan holds, newest first, one row each (`test-row`). The main button (full colour, never grey) "Enter a test result" (`test-enter`) comes first; under it the tests that have numbers, newest first; then one card "Still to come" (`test-row-waiting`) with the plan's tests that have no numbers yet. Before the plan lives in the app a test is entered in Excel as before.

**The page** "Enter a test result" has these boxes, each its own row; an empty box means "not tested this time" and at least one number is needed; with Cancel (`test-cancel`; Escape on a Mac keyboard) and Save (`test-save`):

| Box | Identifier | Format | Limits |
|---|---|---|---|
| Threshold pulse | `test-lthr` | beats a minute | 80 to 220 |
| Bike power (FTP) | `test-ftp` | watts | 50 to 500 |
| Swim pace per 100 m | `test-swim` | minutes and seconds, like 1:50 | 1:00 to 4:00 (stored as seconds a 100 m) |
| Weight | `test-weight` | kilograms | 35 to 150 |
| First day | `test-first` | a day | not after the last day |
| Last day | `test-last` | a day | not before the first day |
| Notes | `test-notes` | free text | none |

* "Same as the last test" (`test-same`) fills the four numbers with those of the newest test and leaves the days and the notes alone.
* A grey line (`test-becomes`) says which test the entry becomes: it fills the next test the plan has waiting for numbers (for example "Saves as Test 3"); if none is waiting it becomes a new test.
* **Save never greys out.** A tap on Save with something missing or out of its limits writes nothing and shows one red line (`test-problem`), above Save, saying what is missing or wrong. A good Save calls `Store.recordTest`: the test is added to the book and saved, the page closes, the list shows it first.
* The zones follow the newest numbers. The app stores and shows what is entered; it never says whether a result is good or bad. Sessions already logged are not changed.

### S.2 Safety copies

**Where.** Settings → "Safety copies" is one row; it opens the page `plan-safety`, title `safety-title`. A copy is made at the start of each day the plan changes (not every day) and kept for 30 days. One row per day that has a copy (`safety-row`), newest first; each row gives the day and what the copy holds, like "310 sessions · 64 done · 4 changes so far" (`Store.safetyCopySummary`; invented numbers). With no copy the page shows one grey line (`safety-none`): "No safety copies yet. The first one is made the next time the plan changes." The page can only be reached once the plan lives in the app.

**Putting one back.** Each row has the red outlined button "Put this copy back" (`safety-put-back`). It asks first (`safety-confirm`) with Cancel and a red confirming button. On confirming, `Store.restoreSafetyCopy(day)` copies the plan as it is now aside (`plan-before-restore-<time>.json`), writes the chosen copy over `plan.json`, empties the waiting list, refreshes the screen and owes the copy in Dropbox. The plan goes back to how it was at the start of that day; everything logged or changed from that day on is taken out. A green line (`safety-done`) says "The plan is back as it was at the start of Mon 23 Nov." A copy that will not open, or a failed write, shows a red line (`safety-problem`) and changes nothing. Refused while Going back to Excel runs. Everything logged or changed from that day on is not in the copy. (From 2.2, on a plan shared with another device, what was logged since stays; and the list also holds the copies kept around iCloud: see W.3.6.)

### S.3 Thursday rides

*(2.19 (95): the Settings row `plan-rides` is removed. The rides it added stay in the plan as ordinary sessions, with their one Undo in Changes to the plan; see "New in 2.19" E. The text below describes the page as it was.)*

**Where.** Settings → "Thursday rides" (`plan-rides`, title `rides-title`). Source of the rule: a private coach note (option 1); the page itself carries no personal numbers.

**The rule.** An easy ride (sport Bike, not a key session) each Thursday from the next Monday to the race (no fixed start date), by the phase of that week:

| Week | Ride |
|---|---|
| Base 2 | 45 min |
| Base 3 | growing from 50 to 60 min |
| Build | 60 min |
| Peak | 45 min |
| Easy week, test week, the taper | 30 min easy spin |
| Race-practice week, race week | none |

**The page.** Every ride, one row each (`rides-row`); every week with its planned time before → after in hours and minutes (`rides-week-row`); the main button "Add 29 rides" (`rides-add`; the number is the real count); Cancel (`rides-cancel`). Nothing is added until the button is tapped. The tap adds all rides in one save through `Store.addSessions(_:why:)` (all or none), each as a change in Changes to the plan, so each ride can be undone there (P.9: the newest change to a session) or changed, moved and taken out like any session. Cancel before, "Done" after; afterwards a green line (`rides-done`) says "29 rides added. Undo them under Changes to the plan." A Thursday that already has its ride is skipped; when all are there the page says "These rides are already in your plan." (`rides-already`, `rides-none` when there is nothing to list). If adding fails, a red line (`rides-problem`) says so and nothing is changed.

### S.4 On a session's page (`SessionView.swift`)

Shown whether the plan is in Excel or in the app, on the kinds of session below.

* **Eating and drinking** (`session-fuel`): a session over 90 minutes that is still to do carries one grey line: "Over 90 minutes: eat and drink as you go — about 30–60 g of carbohydrate an hour."
* **Protein** (`session-protein`): a strength session, to do or done, carries one grey line: "After strength: a meal or snack with 20–30 g of protein within an hour or two."
* Both are general sport habits, not medical advice; text only, no button, no count.
* **Garmin Connect card** (`garmin-card`, "Build it like this in Garmin Connect"): a run or ride made of repeats, like 3 × 8 min at Z3, carries the card while it is still to do. Swims, strength, finished sessions and texts the app cannot read into steps have none. Folded it is one line with a small green button "Show the steps" ("Hide the steps" when open). The steps: open Garmin Connect, More → Training & Planning → Workouts → Create a Workout, the sport, a warm-up, a repeat with its effort and recovery, a cool-down, name and save. "Copy the steps" (`garmin-copy`) copies them as text. Saved there, the workout stays in the Workouts list: copy it for next week and send it to your watch. The app itself sends nothing to the watch.

### S.5 Switches, identifiers, signs

* **DEBUG switches** (see 14.6): `AMSWS_TEST=1` opens the test list in Your zones; `AMSWS_TEST=new` opens the page "Enter a test result"; `AMSWS_SAFETY=1` opens "Safety copies"; `AMSWS_RIDES=1` opens "Thursday rides"; `AMSWS_GARMIN=1` opens a session with the Garmin card.
* **Identifiers:** `tests-list, test-row, test-enter, test-lthr, test-ftp, test-swim, test-weight, test-notes, test-same, test-save, test-cancel, test-problem, test-becomes, test-row-waiting, test-first, test-last · plan-safety, safety-title, safety-row, safety-put-back, safety-confirm, safety-done, safety-problem, safety-none · plan-rides, rides-title, rides-row, rides-week-row, rides-add, rides-cancel, rides-done, rides-already, rides-none, rides-problem · session-fuel, session-protein, garmin-card, garmin-copy`.
* **Signs.** The red button "Put this copy back" joins the red buttons that take something away. A red line above Save on the test page, or at the top of Safety copies or Thursday rides: what is missing or what failed. A grey line above Save: which test the entry becomes. A green line after putting a copy back or adding rides: done. A grey line on a session: a general habit, text only. "before → after": a week's time now and with the rides. "Show the steps / Hide the steps" opens and closes the Garmin steps on the session's own page. No new mark or colour; "Signs in this app" lists these in words.
* **Words.** What's new has "2.1 (75) Enter a test, safety copies, Thursday rides". How this works changed in Where the plan lives, Changing the plan, On a session's page (new), How your plan is kept safe, Your zones, What this app does not do and Signs in this app.

### S.6 What 2.1 deliberately does not do

* It puts nothing on the watch; the Garmin card is a set of steps to copy.
* It judges no test and advises on none; zones are the sheet's formulas, never worked out by the app.
* No second Thursday option (a run off the bike, a Monday ride) and no strength change.
* The three new pages offer nothing while the plan lives in Excel.
* No iPad or Mac app, as in P.12.

## New in 2.2 (76) — iPad and Mac, the same plan everywhere, Garmin in the morning

Three additions, and one rule that holds them together: **nothing leaves the user's own devices except through his own iCloud (the plan, his answers, the iPhone's Health numbers) and, when he has saved a key, a read-only request from the device to Garmin.** Nothing goes to the watch. Nothing the app shows here is advice, and the Garmin numbers never reach the plan. Files: `WideRoot.swift`, `PlanPage.swift`, `WeekBoard.swift`, `MonthGrid.swift`, `YearView.swift`, `SeasonView.swift`, `PlanNumbers.swift`, `Core/.../PlanOverview.swift` (iPad and Mac); `PlanCloud.swift`, `ICloudPage.swift`, `SafetyCopiesView.swift`, `WaitingForPlanView.swift`, `SyncStatus.swift`, `Device.swift`, `Store.swift`, `Core/.../BookMerge.swift`, `CloudFiles.swift`, `DiaryDoc.swift`, `HealthShare.swift` (iCloud); `GarminSettingsView.swift`, `MorningNumbersView.swift`, `GarminClient.swift`, `GarminKey.swift`, `GarminReader.swift`, `Core/.../GarminMorning.swift` (Garmin). The words of the screens are in What's new 2.2 and How this works. All numbers and times in examples are invented.

### W.1 Which device is which (`Device.swift`)

One build serves the iPhone, the iPad and the Mac. The Mac runs the iPad app ("Designed for iPad", installed from TestFlight; `ProcessInfo.isiOSAppOnMac`). `Device.kind` is `iPhone`, `iPad` or `Mac` (DEBUG: `AMSWS_DEVICE`). `TARGETED_DEVICE_FAMILY` is `1,2`. `Device.word` is the word the screens use. `Device.rank` orders marks that carry no time: Mac 1, iPad 2, iPhone 3. `Device.id` is this installation's own name, made once and kept in UserDefaults (`sync.deviceID`).

Per device:

| Belongs to | What |
|---|---|
| The iPhone only | Dropbox and the copy in Dropbox, the Training calendar, "Go back to Excel" |
| The iPhone and the iPad | Apple Health: Settings → Apple Health (`SettingsView.swift`) hides Connect only on the Mac, which shows "From your iPhone" instead; an iPad shows Connect like the iPhone, and also the numbers the iPhone shared |
| Each device itself | Photographs (not in iCloud), the safety copies, the spreadsheet copies in that device's Files, the copy from before iCloud, the Garmin key and the last Garmin reading, waiting log (iPhone on Excel only) |
| Shared through iCloud | The plan (sessions, logs, extras, tests, zones, changes), his morning and how-hard answers, the iPhone's Health numbers (read only on the others), the list of devices |

An iPad or a Mac with no plan of its own has no Excel, no Dropbox and nothing to choose. Settings → Your plan then shows the row "Not on this iPad yet" (`plan-from-icloud`): "Your plan arrives from iCloud by itself. Today says what it is waiting for." (iPad or Mac in place of iPad). Once the plan is there the row says "Lives in this app and in iCloud" (iPhone: "Lives in this app"), with the counts. Settings → Calendar on an iPad or Mac shows "Kept by your iPhone" (`calendar-on-iphone`): "The Training calendar is written by your iPhone and appears in Calendar on this iPad through iCloud." On a Mac, Settings → Apple Health shows "From your iPhone" (`health-from-iphone`): "Apple Health lives on your iPhone; its numbers arrive from there — from iPhone, as of 07:12." Dropbox, "Waiting to sync" and "Copy in Dropbox" are not shown off the iPhone. "Move the plan into this app" is on the iPhone only.

### W.2 The wide look (iPad and Mac)

**When.** `horizontalSizeClass == .regular` and the device is not an iPhone (an iPhone on its side keeps the phone look). `AMSWorkoutSyncApp` then shows `WideRoot` instead of the three-tab bar. Pages inside are held to a reading width of 680 points where they are text (`readableWidth`; Today and Sessions 760).

**The side list** (216 points wide, left): the heading "Triathlon" and **six** rows in order (since 2.6; written as five before), each word in its part's colour (Today green, Plan blue = the plan's blue, Sessions blue, Body raspberry, Progress purple, Settings grey), identifiers `side-today`, `side-plan`, `side-sessions`, `side-body`, `side-progress`, `side-settings`. There is no separate Week page and no separate Season page: both are on Plan. The row open has a pale box and the selected trait. The app opens on Today. Tapping the open row comes back to that row's first screen (as the phone's bar does); Progress has none. Keyboard (Mac): Command + 1 to 6. At the foot, the sync line (`sync-status`): a dot and its words, see W.4. Pull to refresh works on Today and Plan.

**Plan** (`PlanPage.swift`; `SideRow.plan`). One scrolling page, top to bottom:

1. **The season** (`season-view`), always, across the whole width (see below).
2. **The heading row**: the switch **Week · Month · Year** (`plan-switch`, buttons `plan-switch-week|month|year`; the chosen word white on the plan's blue, the others blue on nothing, in a blue capsule outline); the title of what is shown (`plan-title`); its time; and the small green outlined step buttons, which change nothing in the plan: Week has "Previous week" (`week-prev`), "This week" (`week-this`), "Next week" (`week-next`); Month has "Previous month", "This month", "Next month" (`month-prev|this|next`); Year has none. The title is "Week 12 · Build · Easy week" (the week's number, its phase's short name, then "Test week", "Easy week" or the week's tag; with no week number in the plan, the first and last day), or "November 2026", or "Season 2026–27" (the years of the first and last day of the plan; "Season 2026" within one year). The time is "<planned> planned", or "<planned> planned · <done> done" once something is done, over the days shown. When the row does not fit on one line, the switch and the buttons take a line of their own and the title is never cut.
3. **The hint** `plan-hint` "Drag a session to another day" (footnote, grey) above the Month view when the plan can be changed (`canChangePlan`); on Week the board shows the same words itself (`week-hint`, with "swipe sideways for the other days" after a dot when fewer than seven columns fit, unless the week stands in two rows, see 2.5). Year has none.
4. **The view** (Week, Month or Year) and, with it, **his numbers** (`plan-numbers`, `PlanNumbers.swift`): in a column 290 points wide on the right of the view when the page (the window less the side list, less 32 points of margin) is at least **1,150 points** wide; under the view, in two columns, when it is narrower. The numbers follow what the view shows: this week ("This week", or "Week of 23 Nov"), the month ("November 2026") or the season ("The season").

**State.** The view (`AMSWS_PLAN` in DEBUG: `week`, `month` or `year`), the Monday of the week shown and the month shown are kept by `WideRoot` while the app runs, so leaving Plan and coming back finds them as they were. The app starts on this week and this month. Week · Month · Year share the choice: a tap on a season bar sets the week and switches to Week; "+2 more" in a month cell does the same for that day's week; a tap on a month block in Year sets the month and switches to Month.

**Week** (`WeekBoard.swift`, board `week-board`, title `week-title` where the board draws its own head). One column per day, Monday to Sunday (`week-day-<day key>`), as many as fit but at most seven, each at least **118 points** wide with 6 points between, sharing the width exactly; with fewer than seven, the board scrolls sideways in steps of a whole column, starts where today can be seen, and the hint adds "swipe sideways for the other days" (since 2.5 not when four to six columns fit: then two rows, see "New in 2.5").

* A day column: the heading "Mon 23" (today's heavier and green), the day's training sessions (a rest row is not shown on a day with a session moved onto it; a rest day shows its rest row), under a hairline the day's extras, and "+ Add" (`week-add-<day key>`, in the plan's blue) at the foot, only when the plan can be changed. Today's column is tinted differently.
* A session card (`week-card-<key>`): its sport's colour as a 4-point edge (hatched once marked missed), its name (up to four lines, cut at a dash, bracket or slash by `BoardCard.boardTitle`), its length ("45 min", "1h 05m"), the green tick in a circle when done (label "Done"), and the red word "Missed" with a red frame when missed. Tapping opens the session page.
* An extra (`week-extra-<id>`): dotted outline and light ground in its own colour, its words, its length, the paler tick extras carry everywhere; tapping opens the extra's page.
* **Drag.** Only a session **still to do** that is not a rest day can be lifted (`draggable`); a done, a missed or a rest session cannot. Dropping on another day's column (`dropDestination`; the column gets a 2-point blue outline while targeted) calls `Store.moveSession(key, to:)` through `MovedLine.move`: the same change the Change page makes with only the day new, an entry in Changes to the plan. Dropping on its own day, or a drop that is refused, changes nothing. There are no arrow buttons anywhere.
* **After a move** (`MovedLine`, on Week and on Month). A line (`week-moved`) says "<title> moved to Fri 27 Nov" for eight seconds, with the button "Undo" (`week-undo`, in the plan's blue, shown while that change can still be undone), which undoes exactly that change.
* **+ Add** opens "New session" (`SessionEditView`, no key) with that day and the sport run chosen.
* With no plan loaded the page shows the empty-workbook page.

**Month** (`MonthGrid.swift`, `month-grid`). The month as a calendar with a row for each week that touches it. At the left of a row (74 points): "Week 12" (or the Monday's date when the plan has no such week), "Easy week" or "Test week" where so, the planned time, and "<time> done" once something is done, one line each. Then seven cells, Monday to Sunday (`month-day-<day key>`), minimum 62 points tall, all of a row as tall as its fullest. A cell: the day's number ("23", today's "23 · Today" bold and green); days of the neighbouring months at 45 % strength. One chip per session (`month-chip-<key>`): the sport's colour as a 3-point edge (hatched when missed), a short name (`MonthChip.chipTitle`: the board's title cut at a comma or a plus when that leaves six letters or more; in a cell narrower than about 100 points the sport's own word, "Run"), the length, the green tick or the red word "Missed" with a red frame (in a narrow cell a missed chip leaves out its length). Extras (`month-extra-<id>`) are dotted chips with the paler tick. **At most three chips a cell** (`MonthGrid.mostChips`): with more, two chips and a green line "+N more" (`month-more-<day key>`), which opens that day's week. Drag works as on Week (chips of sessions still to do are lifted; the cell gets a blue outline while targeted); the same `MovedLine` stands under the grid. A tap on a chip opens the session.

**Progress on a wide window** (`ProgressView.swift`). From 860 points of page width the cards under the road card stand in two columns (`progress-two-columns`): left Is it working?, Fitness and freshness, Load; right Twelve weeks, Where the hours went, the "too early" note, So far, Consistency, Which sport runs behind, Missed or moved. Reading width 1,280 instead of 820. Card sentences wrap; none is cut. Below 860 points: one column, as on the iPhone.

**Year** (`YearView.swift`, `year-view`). One block for every month from the plan's first to its last (`year-month-<yyyy-mm>`; adaptive grid, 150–250 points a block, so an 11-inch iPad on its side shows six months a row and the whole plan year in two rows). A block: the month's name (bold, green for the month today is in), "<planned> · <done> done" (or only the planned time), and a calendar of squares, seven across, one for each day of the month's weeks (days of other months empty). A square (`PlanOverview.main` picks the day's main session, the longest planned one that is not rest): in the main session's sport colour, **solid** when recorded (`StateFill` done), **pale** while to do, **hatched** when missed; an **empty outline** on a rest day or a day without a session; the race's colour on race day; a **dark outline** round today. A tap on a block opens that month in Month. Under the blocks the key (`year-key`) with the same squares and the words "Recorded", "Still to do", "Missed", "Rest day", "Race day" (only when the plan has a race), "Today", and "Colour = the day's main sport · Tap a month to open it". Under the key, **Phases** (`SeasonPhases`): a heading "Phases", then one row for each named phase (`season-phase-<index>`): its colour chip, name (bold for the phase today is in), first and last day, "<n> week(s)", the planned time. Each figure sits right beside its name.

**The season** (`SeasonView.swift`, `season-view`; always above the heading row).

* **Weeks.** From the book's weeks; a plan read from Excel has none, so they are made from its sessions. Weeks after the race's Monday are left out. Planned time per week is summed from the sessions as they stand now (moves included). Phases are runs of weeks with the same phase name.
* **Bars** (`season-week-<n>`, height 104 points): height = planned time against the tallest week (at least 4 points); colour = `Theme.phase(index, of: phases)`, cool early, warm near the race, as on Progress; every bar has the phase's **full colour** (since 2.4.1 (79) no bar is pale; before, an easy week was drawn at 38 % strength); a **test week** shows "T" and an **easy week** "E" above its bar, the whole words "Test" and "Easy" where the bar is at least 26 points wide (rule in "New in 2.4.1 (79)"). **The outline** (2 points, text colour, 3 points outside the bars) stands round the bars of what the page shows: the week on Week, all the weeks of the month on Month (one outline round the run), on Year (since 2.21 (101)) every bar of the season, open at the right end when the plan goes on after the last bar (rule in "New in 2.21 (101)"). A tap on a bar sets that week and switches to Week. A thin green line (`season-today`, 1.5 points, label "Today") stands inside the week that holds today at the day's place, with the word "Today" at its top. Phase names (short: the part before a dash or colon) stand centred under their weeks in their colour, pushed apart only as far as they must be.
* **The race** (`season-race`): at the right above the bars, the race flag, the race's name (or "Race") and its date with the year, in the season colour (amber-brown). Only when the plan has a race.
* **The key** (`season-key`), under the bars: with letters: "E = easy week · T = test week · Tap a bar to see its week" (only the letters that occur in the plan are named); with the whole words: "Tap a bar to see its week". (Before 2.4.1 (79): "Pale = easy week · Tap a bar to see its week".)

**His numbers** (`PlanNumbers.swift`). Four cards on the surface colour, each with a purple bold title (the Progress colour); no judgement words:

| Card | Id | Holds |
|---|---|---|
| "By sport" + the scope | `plan-by-sport` | one line for each sport that has something planned in the days shown: its name, "<done> of <planned>" (or only the planned time while nothing is done), and a 6-point bar: pale for planned, solid for done, in the sport's colour, all against the sport with the most. With nothing planned: "Nothing planned". |
| "Load · last 12 weeks, up to today" (title "Load", note "last 12 weeks, up to today", since 2.5) | `plan-load` | twelve small purple bars (`Load.weeks` of the last twelve weeks, the same load as on Progress; this week at full strength, the others 55 %), and under them "This week so far 1,671 · usual week 1,540" (invented numbers; "usual week" only when there is one; numbers written as on Progress, thousands comma, real minus sign) and the line "Load = minutes × how hard (1–10)". Always the twelve weeks up to today, whatever week or month is shown. |
| "Plan followed" + the scope | `plan-followed` | "<done> of <due> sessions due so far" (since 2.5; before: "<done> of <due> sessions"; and, when `PlanOverview.doneAhead` is above 0, a grey caption "<n> more done ahead of its day") and "<percent> %": of the sessions in the days shown that were due by today (every one before today, and today's once recorded; `PlanOverview.followed`), how many are recorded and not missed. With none due: "Nothing due yet". |
| "To the race" | `plan-race` | "<n> week(s)" (whole weeks from today to race day, a part week counted as one) and the race day with the year. Only when the plan has a race that is not past. |

**Escape.** On the Mac every page with Cancel has Escape as Cancel (the keyboard shortcut `cancelAction`), including Settings → Garmin and the plate's "Done".

### W.3 iCloud — the files, the meeting, the merge

**Where.** The app's own container `iCloud.com.schabbauer.AMSWorkoutSync` (entitlement `CloudDocuments`; hidden from Files on purpose), folder `Sync/`:

| File | Written by | Holds | Rule |
|---|---|---|---|
| `plan.json` | every device that has the plan in the app | the whole plan book | joined at every meeting (W.3.3) |
| `diary.json` | every device | his morning answers (key `feel:<day key>`) and how-hard answers (key `answer:<Health workout id>`) | the answer with the later mark wins per day or workout; the same mark with two answers, the larger; nothing is ever taken out |
| `health-from-iphone.json` | the iPhone only | the last 14 days of morning numbers and Health workouts, the workouts the Load card draws, and `writtenAt` | never joined: the newest `writtenAt` wins; read forgivingly (a field a newer app added is passed over, one workout that cannot be read loses only itself) |
| `devices/<device id>.json` | that device only | kind, app version and build, `lastMet`, `joinedAt`, `home` (`app`, `excel` or `none`) | rewritten when something in it changed, otherwise at most every ten minutes |
| `plan-original.xlsx` | the first device that has it | the frozen workbook the plan was taken from | written once, never over; a different workbook goes beside it as `plan-original-<ms>.xlsx`; a device without it takes the one whose hash the plan's `origin.originalHash` names (so "Save a copy now" works everywhere) |
| `plan-left-<unix time>.json` | the only device, when the plan goes back to Excel | the plan put aside | kept; nothing adopts it later |

**W.3.1 When a device meets iCloud.** At launch and whenever the app comes to the front (`start()`); 1.5 seconds after a change here (several quick changes go up together); half a second after iCloud's own notice that something in the folder is new (files not yet here are asked for); every 30 seconds while the app is active (a quiet look in case a notice was missed); "Sync now" on the iCloud page. A meeting that is already running asks for one more afterwards (0.3 s). **The first meeting waits for iCloud's list of the folder** (`gathered`, up to 20 seconds): before the list comes, a plan that is there can look absent, and a device with an old plan of its own would put it beside the real one. If no list has come after 20 seconds the status stays "On its way", `planState` is "looking" and nothing is written. A device with iCloud off, signed out or a simulator build stays as before 2.1 (status "iCloud is off"). Screen tests and pictures that pass `AMSWS_FILE`, `AMSWS_RESET` or run under XCTest do not meet iCloud, unless `AMSWS_FAKE_CLOUD` hands them a folder.

**W.3.2 What a meeting does, in order.** (1) Reads the devices folder. (2) The plan, by the device's role: *busy* (moving in, going back, or a plan that would not open) — iCloud waits; *Excel* (an iPhone whose plan still lives in Excel) — nothing is shared, and the move-in page offers iCloud's plan; *empty* (an iPad or Mac with no plan) — takes the plan in iCloud without asking, there being nothing here to lose; *member* — joins (below). A member whose file is absent while another device's file says its plan lives in the app does not write the plan up: it waits (the page says "Your plan from your iPhone has not reached this iPad yet. Nothing is sent from here until it has.", `waitingWhy`; `PlanMeeting.shouldWriteUp`). (3) The diary. (4) Health: the iPhone writes (asked of Health at most every twenty minutes, since the numbers change once a morning), the others read. (5) This device's own file. Then the dot: green if everything settled, amber if something is still on its way, red with words if there is a problem.

**W.3.3 The rules of the join (`BookMerge`).** In plain words:

* A session has two sides, each with its own mark: the plan side (day, sport, words, length) and the log side (what he recorded). Each side comes from the copy that changed it last, so a change of plan on one device and a log on another both stay.
* Only a "removed" mark takes anything out. A removal as late as the last thing done to the session takes it out, with two exceptions that bring it back: a log made after the removal, and a log the removing device never saw (the removal's own undo line holds another log, or none, so taking it out would lose what was logged: `neverSeen`). Changes to the plan then has a line, already marked undone, with the words "Came back: logged after it was taken out" or "Came back: logged on another device before it was taken out".
* Extras are joined by id the same way.
* A copy that is missing, empty or not yet downloaded is "nothing there yet", never "everything was removed". A file that is there but still on its way is "waiting"; one that cannot be read just now is "waiting", never empty.
* Same answer whichever copy is named first; joining twice is joining once. A tie on marks goes to the longer text, then the larger.
* Every conflict copy iCloud parked beside a file is read and joined; after writing, only the conflict copies that were joined are cleared, so one that arrived in the meantime waits for the next meeting.
* It refuses rather than guesses: a plan from a newer app (`format` higher than this app's) is never written over, and the device says "Update Triathlon on this device". Two plans taken in separately (a different workbook, or the same one taken in at another time) are never joined: the status is "Two different plans — choose one in Settings › iCloud".
* When the join changes the plan here, it is put in place only if the plan here did not change while the two were being joined (otherwise it joins again in a moment); if there is no room or it cannot be written, nothing changes and nothing goes up: "The plan from your other devices could not be saved on this iPad". A plan or diary iCloud holds that cannot be read is kept on this device (`parkFromICloud`) before anything is written over it.
* A mark more than five minutes ahead of this device's clock sets "clock behind" (the red line on the iCloud page).

**W.3.4 Before iCloud.** The first time a device is about to meet iCloud it keeps one copy of its plan, diary and waiting log, "for good" (`Application Support/Before iCloud/`: `plan-<stamp>.json`, `diary-<stamp>.json`, `waiting-<stamp>.json`). If there is no room, nothing is shared and the status says "No room for a copy before iCloud, so nothing was shared". Settings → iCloud → "Copy from before iCloud" (`icloud-before-copy`) says "The plan on this iPad as it was before it first met iCloud. Kept for good." with the button "Share"; a device that had no plan then says "None on this iPad: it had no plan of its own before iCloud." Choosing one of two plans keeps the one not kept among the safety copies instead (W.3.6).

**W.3.5 Going back.** "Go back to Excel" is closed once another device has met iCloud with this plan (`goBackClosed`): Settings shows "Your iPad or Mac uses this plan too — a spreadsheet copy is the way out." (`plan-go-back-closed`). On the only device, going back puts `plan.json` aside as `plan-left-<time>.json`. Safety copies, spreadsheet copies and the iPhone's backup work as in 2.0 and 2.1, per device. (OPEN, in the code: a device that adopted the plan and then sees it gone keeps its own copy and puts it back at its next meeting; that is why going back is closed once another device has joined.)

**W.3.6 Copies around a meeting, and putting one back.**

* **Before a meeting that changes this device's plan** (`Store.takeFromCloud` → `keepBeforeMerge`): after the day's copy (`keepSafetyCopy`), the plan as it stands here is copied to `backups/before-merge-<yyyy-MM-dd-HHmmss>.json`, or, when the meeting takes something away from this device, `before-merge-<stamp>-from-<device>-took.json` (`<device>` is mac, ipad, iphone or other_devices). The newest **20** of each kind are kept: the `-took` copies are counted apart, so twenty quiet meetings cannot push them out. If the copy cannot be made the plan is not put in place ("No room for a safety copy, so the plan from your other devices was not put in place. Nothing was changed.").
* **One of two plans** (`PlanCloud.choose`): keeping this device's plan puts the iCloud plan aside as `other-plan-<stamp>-icloud.json`; taking iCloud's plan first puts this device's plan (with what the iCloud file adds to it, when it is the same plan) aside as `other-plan-<stamp>-here.json`. These two are never pruned.
* **Words in the list** (`SafetyCopiesView.rowTitle`): "Wed 25 Nov 2026, 09:12 — before your Mac's changes came in" (`-took`; "your iPad's", "your iPhone's", or "your other devices'" for a quiet one); "… — the other plan from iCloud, put aside when you kept this one"; "… — the plan this iPad had before it took the other one"; the older "… — just before a copy was put back".
* **Putting one back** (`Store.restoreSafetyCopy`). A copy of the other of two plans is put back whole with its own marks, and iCloud then asks which plan to keep. On a plan that is **shared** (`planIsShared`: another device has met this plan) the copy goes back through `PlanBook.putBack(_:over:)`: its days, words and lengths, its weeks and which sessions are in it go back and are marked as a change made now, so every device takes them; what was logged since stays (a session's log is the copy's only where the copy's log mark is the later one; a logged session the copy does not have stays; extras, test results and zones stay as they are). The question says: "The plan goes back to how it was in this copy: its days, words and lengths, and which sessions are in it — on all your devices. What you logged since then stays. The plan as it is now is kept aside first." On a plan that is not shared, the old rule holds (everything since the copy is taken out). The green line afterwards for these copies: "The plan is back as it was on <day and time>."
* **What a meeting took out** (`PlanCloud.takenNotice`, kept in UserDefaults `sync.takenNotice`): when a join takes sessions away from this device, "<n> thing was taken out by your Mac — see Safety copies" ("2 things were taken out by …"; "your other devices" when the others are of more than one kind). It shows as the sync status `.noted` (a green dot like `.same`, these words instead of "Same on all devices") and on the iCloud page (`icloud-taken`, bold footnote), until the iCloud page or the Safety copies page has been seen (`takenNoticeSeen`: on appearing / on leaving), when the status goes back to `.same`.

### W.4 Settings → iCloud, the dot, the waiting page

**The sync dot** (`SyncStatus`): always a dot with words, never alone. Five states: **green** "Same on all devices" (everything settled; the iCloud row adds " · 07:12"); **green with other words** (`noted`): what a meeting took out (W.3.6), until it has been seen; **amber** "On its way" (the colour of the amber extra-hour block, `Theme.extraHour`); **grey** "iCloud is off" (iCloud off, or the device not signed in); **red**, the words say which (a refusal, no room, a plan that cannot be saved, "Update Triathlon on this device", "Two different plans — choose one in Settings › iCloud", "This app's iCloud folder is not available" when the app was built without its iCloud permission). It is shown: at the foot of the side list (iPad and Mac, `sync-status`), on the iCloud row in Settings (above the page), on the iCloud page, and in the waiting page.

**Settings → iCloud** (row `settings-icloud`, the first under "Your plan"; page title `icloud-title` "iCloud"). Top to bottom:

* The dot and its words in a headline (`icloud-status`), and under it one grey line (`icloud-detail`): off — "Sign in to iCloud on this iPad (Settings → your name → iCloud), then open Triathlon again. Until then the plan on this iPad is not shared." (on a Mac: System Settings → your name → iCloud); on its way — the waiting words when there are some ("Your plan from your iPhone has not reached this iPad yet. Nothing is sent from here until it has."), else "Your plan is on its way between your devices." (an iPhone still on Excel: "Your plan still lives in Excel on this iPhone, so it is not shared yet."); same, or green with the taken-out words — "Last met iCloud 07:12." (the taken-out words, bold, stand above, `icloud-taken`) (an iPhone on Excel: "Your morning answers are shared. The plan is shared once it lives in this app."); problem — "Nothing on this iPad was changed. Last met iCloud …" (two plans: "Your iCloud holds a plan from another move into the app. Look at both below and choose the one to keep — the other is kept in Settings › Safety copies, where it can be put back.").
* Red line (`icloud-clock-behind`) when the clock is behind: "This iPad's clock is behind. Set it to the right time (Settings → General → Date & Time → Set Automatically), so the newest change always wins."
* When two plans exist: "Two different plans" with two cards, "On this iPad" (`two-plans-left`) and "In iCloud, from your iPhone" (`two-plans-right`; "your other devices" when it cannot be told): sessions and how many are done, last change, moved in on; each with the green button "Use this one" (`two-plans-left-use`, `two-plans-right-use`). "Use this one" under the plan on this device keeps it at once. Under the plan in iCloud it opens a question first (`two-plans-words`): "Use that plan here?" and, in words, "On this iPad: 214 sessions, 31 done, last change Wed 25 Nov 2026, 09:12." and the same for iCloud's plan (invented numbers), then "The plan on this iPad is replaced by the one from your iPhone. It is kept in Settings › Safety copies, where it can be put back."; with the buttons "Cancel" (`two-plans-cancel`) and the red "Use that plan here" (`two-plans-confirm`). The one not kept is listed in Safety copies (W.3.6).
* The full-width button "Sync now" (`icloud-sync-now`); since 2.5 not shown while iCloud is off (status `.off`).
* "Your devices" (`icloud-devices`): one row per device (`icloud-device-<kind>`), iPhone first, then iPad, then Mac: "iPad · this one · last seen 07:12 · 2.2 (76)". With none: "None yet. Each iPhone, iPad and Mac appears here once it has met iCloud."
* "What is shared": "The plan, everything you log and change, and your morning and how-hard answers are the same on your iPhone, iPad and Mac. Apple Health numbers come from your iPhone. The Training calendar and Dropbox stay on your iPhone."
* "Before iCloud": "Copy from before iCloud" (W.3.4).

**The waiting page** (`WaitingForPlanView`, shown as Today on an iPad or Mac that has no plan yet, and for two seconds after the plan arrives): the plan mark, the title "Your training plan" (`waiting-plan-title`), then one card with a dot and one line (`waiting-plan-<state>`), and a grey note under it. States (identifier suffix; dot colour; line):

| State | Dot | Line |
|---|---|---|
| `icloud-off` | grey | "Sign in to iCloud on this iPad (Settings → your name → iCloud), then open Triathlon again." (Mac: "…this Mac (System Settings → your name → iCloud)…") |
| `working` | amber | "Bringing your plan from iCloud…" and the file's size when known |
| `none` | amber | "Your plan lives on your iPhone. Open Triathlon there once — it puts the plan in iCloud." |
| `excel` | amber | "Your plan still lives in Excel. On your iPhone: Settings → Your plan → Move the plan into this app." |
| `ready` | green | "Plan from your iPhone · 214 sessions · last change 07:12" (sessions without rest days since 2.5, `PlanBook.trainingCount`) (or "from iCloud" when no iPhone has met it); the note says "Opening it now." |
| `update` | red | "Update Triathlon on this device"; the note: "This plan was saved by a newer Triathlon. Nothing here was changed. Update the app in TestFlight, then open it again." |
| `problem` | red | the words of the problem, or "iCloud could not be reached just now" |

The note under the other states: "Your iPhone, iPad and Mac show the same plan once it is here. Nothing needs choosing on this iPad." (Mac). `excel` is shown when an iPhone's device file says its home is Excel. The page leaves by itself when the plan has arrived (after the two seconds).

**The move-in page on an iPhone.** When iCloud already holds a plan (`cloudHasPlan`) and no Excel file has been taken in this time, "The plan moves in" shows, instead of the Excel steps, "Your plan is already in iCloud — it was moved into the app on another device. Use it here, and this iPhone shows the same plan as your other devices." and "Anything still waiting on this iPhone is written into it. Your Excel file is not changed." with the green button "Use the plan from iCloud" (`movein-use-icloud`; while working "Bringing the plan from iCloud…"). A newer plan: "The plan in iCloud comes from a newer version of Triathlon. Update the app on this iPhone first."; still on its way: "The plan is still on its way from iCloud. Try again in a moment."; unreadable: "The plan in iCloud could not be read. Nothing was changed." The finished page says "It is the same plan as on your other devices. Your Excel file stays in Dropbox, untouched."

**Health numbers on the iPad and Mac.** The Today morning line is the iPhone's, taken from `health-from-iphone.json`, with a grey line under it (`morning-from-iphone`): "from iPhone, as of 07:12"; older than 18 hours: "from iPhone, earlier today 07:12", "from iPhone, yesterday 07:12" or "from iPhone, 22 Nov 07:12", and the row at 60 % strength. The Load card's Health workouts follow the same share.

### W.5 Morning numbers from Garmin

**Settings → Garmin** (all devices; row `settings-garmin` under "Garmin"). The row says "Garmin · not connected" with "Overnight HRV, sleep, Body Battery and stress from your Garmin watch", or "Garmin · connected" with "Today and Body show your Garmin numbers". The page (`garmin-title` "Garmin"):

* *Not connected:* a grey paragraph (make a personal key once in your Garmin Connect account at connect.garmin.com, paste it here once), a secure field "Paste your Garmin key" (`garmin-key`), a red line (`garmin-problem`) when needed, and **Cancel** (`garmin-cancel`; Escape on a Mac) and **Save** (`garmin-save`, full green; "Checking…" while it asks Garmin). Save with nothing typed: "Nothing typed yet. Paste your Garmin key into the field first." A key Garmin refuses: "Garmin did not accept this key." Other words: "Could not reach Garmin. Try again in a moment.", "Garmin did not answer as expected.", "This device could not keep the key. Try again." A good Save keeps the key, clears the field, and reads the numbers once.
* *Connected:* a card with "Connected" (green, `garmin-status`), a row of dots (the key is never shown again) and "Last read 07:12"; the red problem line if the last read failed; **Read again now** (`garmin-again`; "Reading…" meanwhile; ignores the half hour) and **Remove the key** (`garmin-remove`, red, asks: "Remove the key?" with "Remove the key" and "Keep it"; "Today and Body stop showing Garmin numbers. You can paste a key again at any time."). Removing deletes the key, forgets the access token, and deletes the numbers file.
* Always at the foot: "The key stays on this device only. The numbers are shown, they never change your plan."

**The key.** Keychain, service `com.schabbauer.AMSWorkoutSync.garmin`, account `personal-key`, accessible after first unlock, not synchronised. Never in UserDefaults, the plan, a copy, iCloud, a log, an error message, the numbers file, or the repository (it is public). An iPad or a Mac that should show the numbers needs its own key typed there. The access token Garmin gives for it is kept in memory only (about a day; a new one a few minutes before it runs out, or after a 401), and the session has no cache and no cookies.

**What is asked of Garmin** (`GarminClient`, host `personal.connectapi.garmin.com`, read only, six small reads for one morning, a failed one only meaning "no number"; the key, a refused key or no connection end the read): `POST /personalapitoken-service/personal-api/personal-api-key/token` (the key goes in the Authorization header, once, to get the token); then `GET` `/usersummary-service/usersummary/daily?calendarDate=<day>`, `/sleep-service/sleep/dailySleep?date=<day>`, `/hrv-service/hrv/<day>`, `/hrv-service/hrv/daily/<from>/<day before>`, `/sleep-service/sleep/dailySleepSummariesByDate?startDate=<from>&endDate=<day>`, `/usersummary-service/v2/dailysummaries?startDate=<from>&endDate=<day>`. Nothing is ever written to Garmin. The answers are read forgivingly (`GarminMorning`: a missing field, a number as a string or an answer wrapped one level deeper gives "no number", never a crash).

**When it reads** (`GarminReader`): when Today appears, at most once in 30 minutes (`readEvery`); "Read again now" and a good Save at once. The morning's day is today, except before 04:00, when the night that last ended belongs to yesterday. An answer with no numbers (the watch has not sent the night yet) never replaces numbers already held. The last reading is kept in `Application Support/garmin-morning.json` (numbers only, plus Body Battery at waking, one value a day for 20 days, to make its own normal); it shows at once on launch. Removing the key empties it.

**On Today** (`morning-garmin`, one line, two at most): "HRV 64 (+3) · Sleep 7h 20m · Resting 47 (−2) · Body Battery 71" (since 2.5 `GarminWords.sleep` uses `formatDuration`; before: "7 h 20"). Names grey, figures bold. A bracket is always there on HRV and Resting: the difference from his own normal as "+3", "−1" or "±0", **green** the good way (HRV higher, resting lower), **red** the other way, **grey** when it is within the larger of 1 and 4 % of the normal, and, while there is no normal yet, grey "(normal in 3 days)" or "(normal tomorrow)". The normal is the average of up to 14 earlier days and exists from the fourth day (`Fortnight.daysNeeded`, as for Health). Sleep and Body Battery carry no bracket. Under the line, the dot and its words (`morning-dot`): **green** "Garmin · this morning, read 07:12"; **grey** "Garmin · older numbers from Mon 23 Nov". The line leaves itself out with no key or no number. Where Garmin has a number Apple Health also has (sleep, HRV, resting), the Health line drops its own (`withoutDuplicates`); with no Health line, the Garmin line sits right under the heading. Tap the line for the plate.

**The plate** (`MorningNumbersView`, `morning-plate`, a sheet that opens at half height or full): "Garmin, this morning" in green; the dot with "From this morning · read 07:12 from Garmin" or "Older numbers from Mon 23 Nov · read 07:12 from Garmin" (`morning-plate-dot`); five cards (`morning-row-hrv`, `-sleep`, `-resting`, `-bodybattery`, `-stress`): "HRV overnight 64 ms (+3)" with "Normal 61 over 13 days · Garmin's balanced range 52–68"; "Sleep last night 7h 20m"; "Resting heart rate 47 bpm (−2)"; "Body Battery on waking 71"; "Stress yesterday 28"; each with the name first and the figure right beside it, and under it "Normal … over N days" or "No normal yet · N of 14 days"; a missing one says "none yet" and "Garmin has not given this one yet."; "Your watch last sent its numbers to Garmin at 07:05."; "Shown only. These numbers never change your plan."; and **Done** (`morning-plate-done`; Escape on a Mac).

**Shown only.** No judgement, no advice, no score, no suggestion, nothing written into the plan; the numbers are not in iCloud and not in any copy.

### W.6 Identifiers, signs, switches, tests

* **Identifiers (new):** `side-today, side-plan, side-sessions, side-progress, side-settings, sync-status · plan-switch, plan-switch-<week|month|year>, plan-title, plan-hint, plan-numbers, plan-by-sport, plan-load, plan-followed, plan-race · week-board, week-title, week-hint, week-prev, week-this, week-next, week-day-<day key>, week-card-<key>, week-extra-<id>, week-add-<day key>, week-moved, week-undo · month-grid, month-prev, month-this, month-next, month-day-<day key>, month-chip-<key>, month-extra-<id>, month-more-<day key> · year-view, year-month-<yyyy-mm>, year-key · season-view, season-key, season-race, season-today, season-week-<n>, season-phase-<i> · settings-icloud, icloud-title, icloud-status, icloud-detail, icloud-clock-behind, icloud-sync-now, icloud-devices, icloud-device-<kind>, icloud-before-copy, icloud-taken, two-plans-left, two-plans-right, two-plans-left-use, two-plans-right-use, two-plans-words, two-plans-cancel, two-plans-confirm · waiting-plan-title, waiting-plan-<icloud-off|working|none|excel|ready|update|problem> · plan-from-icloud, plan-go-back-closed, calendar-on-iphone, health-from-iphone, movein-use-icloud · settings-garmin, garmin-title, garmin-key, garmin-save, garmin-cancel, garmin-status, garmin-again, garmin-remove, garmin-problem · morning-garmin, morning-dot, morning-from-iphone, morning-plate, morning-plate-dot, morning-plate-done, morning-row-<hrv|sleep|resting|bodybattery|stress>`.
* **DEBUG switches:** see 14.6 (`AMSWS_SIDE`, `AMSWS_PLAN`, `AMSWS_DEVICE`, `AMSWS_FAKE_CLOUD`, `AMSWS_CLOUD_SEED`, `AMSWS_CLOUD_PAGE`, `AMSWS_WAITING`, `AMSWS_FAKE_GARMIN`, `AMSWS_GARMIN_PAGE`, `AMSWS_MORNING_PLATE`).
* **Signs added** (each with words in How this works → Signs in this app):
  * the **sync dot**: green "Same on all devices" (or, with other words, what a meeting took out), amber "On its way", grey "iCloud is off", red = a problem, the words say which; never without its words;
  * the **Garmin dot**: green "Garmin · this morning, read …", grey "Garmin · older numbers from …";
  * a **letter E above a Season bar** = an easy week, **T** = a test week (since 2.4.1 (79); before, a pale bar meant an easy week); the **outline** = the week, the weeks of the month, or on Year every bar of the season (since 2.21 (101)); an outline **with no right side** = the plan goes on past the last bar; the **thin green line** with "Today" = today; the **flag** = the race;
  * the **Plan switch** (chosen word white on blue), the **blue frame** round a day or a cell while a session is dragged over it, "+ Add" and "Undo" in blue: the plan's blue;
  * on **Year**: solid, pale, hatched, empty-outline and race-colour squares and a dark outline (solid = recorded, pale = still to do, hatched = missed, empty outline = rest day, race colour = race day, dark outline = today), each in the key in words;
  * the green **"+N more"** in a month cell = more than three chips; a tap opens that day's week;
  * the **purple** titles and bars in his numbers (the Progress colour);
  * a **grey "from iPhone, as of …"** line = the iPhone's Health numbers, shown on iPad and Mac;
  * the side list's five coloured words.
* **Collisions with older signs, checked against "a mark or colour means one thing":**
  * *Green dot (sync, Garmin) and the green tick.* The tick (a white check in a green disc) means "done" and nothing else; the dots are small plain circles and are always beside their words. They never carry the meaning alone. Same family of green as "today" and "same" (`Theme.today`), as before.
  * *Amber sync dot and the amber block.* The sync dot's amber is `Theme.extraHour`, the colour of the amber block under the week card (a full hour of extra training time). Different place, size and shape; the dot always has its words. Recorded as the one near-collision of 2.2. The waiting page uses the same amber dot for "waiting".
  * *Red.* The red dot means a problem, as red words everywhere mean something went wrong; no change in meaning.
  * *Grey.* The grey sync dot (off) and the grey Garmin dot (older) both mean "not live"; no change.
  * *Pale.* On the Season, a pale bar meant an easy week (until 2.4 (78); since 2.4.1 (79) it does not); on the week card on Today a lighter block means still to do; and "paler tick" means an extra. Three uses of "paler", each in its own place; the Season bar says "Easy" in words where it has room and has a label for the screen reader.
  * *Blue.* The side list's Plan and Sessions share the plan's blue, and so do the switch, + Add, Undo and the drag frame. All are about the plan; none of them means anything else.
  * *Today.* Today is green on the Season line, on the week board's day name and in a month cell, and a dark outline on a Year square (2.4 to 2.52: a green one). The word "Today" or the key's line says it in each place.
  * *Pale again.* On Year and in By sport, pale means still to do (as on the week card). Until 2.4 (78) the Season bar's pale meant an easy week, and the key said so ("Pale = easy week"); since 2.4.1 (79) pale means still to do only.
  * *Amber-brown* (`Theme.season`, the Season's colour) is a different, darker orange than the amber block.
* **Tests (new):** `Core/Tests/WorkoutCoreTests/BookMergeTests.swift` and `CloudMeetingTests.swift` (the join, two devices through a plain folder), `GarminMorningTests.swift` (the readers, the normal, the 30 minutes); UI tests `UITests/WideLayoutUITests.swift` (the Plan page with Week, Month and Year, the season, his numbers, the phone look unchanged), `ICloudUITests.swift` (the iCloud page, a second device waiting then opening the plan), `GarminMorningUITests.swift` (the line and the plate, no key no line, an empty key refused in words), all with `AMSWS_DEVICE`, `AMSWS_FAKE_CLOUD` and `AMSWS_FAKE_GARMIN`.

### W.7 What 2.2 deliberately does not do

* It never writes to Garmin and puts nothing on the watch; the Garmin numbers never change a plan, and no rule uses them (2.17: except the strength tick, which uses a Garmin strength activity, not a number).
* It gives no advice and says nothing medical.
* It sends nothing anywhere but the user's own iCloud (and the read-only request to Garmin from a device that has a key).
* Photographs are not shared between devices; the Garmin key is not shared; safety copies are per device. The spreadsheet copy in Dropbox is written by the iPhone only.
* Dropbox, the Training calendar and Apple Health stay on the iPhone; Apple Health's numbers are shown, not written, on iPad and Mac.
* It does not join two separately imported plans; he chooses, and taking the other device's plan asks first. The plan not kept goes into Safety copies.
* Going back to Excel is closed once another device uses the plan.
* The iPad and Mac look has no new editing screens: Plan uses New session and Change, and the drag is a Change with a new day. Plan shows and moves; it suggests nothing.

## New in 2.3 (77) — suggestions by the rule book, Claude built in, the link to two neighbour apps

Three additions and one rule that holds them together: **nothing in the plan changes except by the user's own tap; nothing is ever driven by sleep; the app never speaks like a doctor.** Files: `Core/Sources/WorkoutCore/RuleBook*.swift` (the engine, pure: no clock, no network, no files), `SuggestionLog.swift` (what is kept and how a card is applied), `App/Sources/Suggestions.swift` (`SuggestionKeeper`), `SuggestionCard.swift`, `StopSignView.swift`, `SuggestionsSettingsView.swift`; `ClaudePick.swift`, `ClaudeWiring.swift`, `ClaudeExport.swift` (Core), `ClaudeClient.swift`, `ClaudeKey.swift`, `ClaudeSettingsView.swift` (App); `NeighbourNotes.swift` (Core), `Neighbours.swift` (App). `MARKETING_VERSION` 2.3, `CURRENT_PROJECT_VERSION` 77.

### V.1 The rule book (`RuleBook.evaluate`)

**What it is.** A fixed set of triggers, a menu of seven moves and thirteen hard limits, written from the user's own training guide (his "guide", section numbers in the code comments). It takes a value, `RuleBookInput` (sessions, weeks, week caps, today, the morning answers, the log of earlier cards, his stop-sign and illness taps, "something hurts" days, settings), and returns an `Outcome`: the trigger that fired, one `Suggestion` or nothing, and every candidate it tried with the limits that failed. `rule-check` (Mac command line, `Core/Sources/RuleCheck`) walks it over past days of a copy of a workbook and prints the cards it would have shown; it writes nothing.

**Order.** Asked in this order, the first trigger that has candidates builds them: his own taps (S5, the illness steps), a session that came in already breaking a limit (IN), T3 (back after a break), T2 (a missed key session), "something hurts" (Q2), T1 (tired signs), T4 (a long session too far ahead), T5 (a big week), T6 (behind the plan; **switched off**, `planReviewOn` false, no switch on screen), back-to-back quality (Q1, only when the user asked for it). Each candidate is applied to a copy of the plan and run through every limit; the first that passes is the card, the next two that pass (at most) are "Other choice". If none passes, the next trigger gets its turn, unless the calm limits (L10, L11) said no: then the day stays silent. The check is run: when Today appears, after the morning answer (or from 07:00 without one), after a session is logged, and (Sunday from 18:00) in the evening, which today only T6 uses. A check that nothing changed since the last one does nothing (`lastCheck`).

**The moves** (the only changes a card, or Claude, can ever propose): M1 take a session out (becomes "rest (your choice)", status changed, counted 0, followed, never missed), M2 swap with the next easy session of the same plan week, M3 shorter (a share of the planned minutes, to 5, or T4's step), M4 easier (zones 1–2; strength: effort 4–5; optionally as a row or an easy spin), M5 another day in the same week (never a Friday), M6 the next easy week brought forward to today, M7 a whole day rest.

**The limits** (`RuleBookLimits.swift`): L1 Friday is rest. L2 no new hard days in a row (the plan's own pairs are left). L3 a week stays within the minutes the plan first gave it. L4 a week that gains minutes may not outgrow 1.10 × the mean of the last three weeks. L5 long rides and runs grow a step (a tenth of the longest in the last 21 days; at least 5 min ride, 3 min run). L6 protected: tests, race simulations, the race and race week are never touched (the illness steps may drop tests and key sessions); easy weeks and the taper only get easier; M6 only from a load week into an easy week at most one phase ahead. L7 nothing longer, nothing harder, no new session. L8 no make-up (T2's swap excepted). L9 the Monday swim does not go two weeks running. L10 until 48 h symptom-free, nothing but the illness steps. L11 calm: one open card, one a day, two in seven days, none in race week (week 44), a session a taken card changed is left alone for seven days. L12 each trigger may use only its own moves (menu table in code). L13 no doctor talk: the words healthy, fit, safe, your heart never appear in a card, and the footer is on every card.

**Cool-downs and ladders** (numbers in `RuleBookSettings`, tunable in code, no screen): T1's ladder (extra rest day or an easier session; then the next 3 days easy or at 70 %; then the next easy week brought forward, or the 3 days) climbs one step at a time, the next only after a taken step has passed; after Keep my plan silent for 4 days (`tiredCoolDownDays`), after 14 days the ladder starts over; T4 after Keep my plan silent for that sport for 14 days; T5 only on a Monday, at most once in 14 days, when last week was 1.3 × its cap and 1.3 × the mean of the last four weeks (hikes count); T3 starts at a gap of 4 days, under 7 days two easy days, 7 to 20 days a week at half then (seven days after a taken week) a week at three quarters, 21 days or more is T6's review (off). T2 needs a gap of 2 or 3 days that held a key session (not a test, not a simulation) and puts it on the day of the first later non-key session of the same week.

**Reads and never reads.** Reads: the morning answers (a "bad signal day" is Bad or Tired, i.e. 2 or less; two such days in a week make a tired week), how hard a session felt against its plan (`feltHarderMargin` 2), minutes planned and done, extras, hikes and walks of 30 minutes or more from the watch (counted as training: `hikesAlwaysCount`), and his own taps. **Never read: sleep, resting pulse (fixed to "shown only", Q5 has no screen), Body Battery, stress, a single HRV value.** HRV has code behind it (`hrvLowDays`, active only from `hrvStartDay` 2027-01-15 with 42 nights, and then only together with a morning answer of 3 or less) but **the app never gives the engine any HRV number**, so it cannot act. A single poor morning, a single hard session, a single missed day, doing more than planned are not triggers.

**Words** (`RuleBookWords.swift`): fixed templates, British, no percentages in reasons ("about a third more than"). The buttons "Make it easier" or "Change my plan" (2.49.6; "Take it" before), "Train as planned" ("Keep my plan" before), "Other choice"; the footer "Training suggestion — not medical advice."; the reasons start "Why: …"; "your guide" in a reason means his own training guide.

### V.2 Today: the card, the keeper, what is kept

**Where.** `SuggestionArea` is directly under the morning question on Today (`TodayView`), and takes no room when there is nothing to show. Cards are made **on the iPhone only** (`Device.isPhone`) and only once the plan lives in the app (`store.canChangePlan`) and the switch is on. An iPad or Mac never makes a card.

**The card** (`SuggestionCardView`, `suggestion-card`): headline (`suggestion-headline`, headline font), reason (`suggestion-why`, grey), when Claude's pick is in use the grey caption "Picked by Claude from the rule book's choices" (`suggestion-claude`), then two buttons side by side (stacked at accessibility text sizes), the same size: since 2.43 "Take it" (`suggestion-take`) is solid `Theme.plan` blue with white text (his pick, 11 Dec 2026; before 2.43 both were the same blue outline, deliberately equal) and "Keep my plan" (`suggestion-keep`) stays outlined in `Theme.plan`. Then, when there are other choices, the blue word "Other choice" (`suggestion-other`), which opens up to two rows (`suggestion-other-1`, `suggestion-other-2`), each a headline with its own blue "Take it". The footer in tiny grey. A plan review has no "Take it" (T6 is off).

**After "Take it".** The card's place shows "Changed —" (`suggestion-changed`) and the blue small button "Undo" (`suggestion-undo`) with the headline under it, for the rest of that day. "Take it" writes through `Store.applySuggestion`: one entry per changed session in Changes to the plan, with the reason "Suggestion: <headline>"; the log is written first, then the plan, and if the log cannot be saved nothing is written; a second tap while one is being written is ignored. Undo takes back exactly those changes and only while none of them has been changed since; otherwise it says "This session was changed again since, so nothing was undone." (`suggestion-undo-refused`); if they are already gone: "This change is no longer in your plan." (`suggestion-gone`). An undone card reads as Keep my plan to the rule book, and the log still says it was taken and undone.

**Before it writes.** `SuggestionApply.fits`: the sessions the choice touches must still be exactly as when the card was made (the snapshot `before`), none done, none moved into the past, nothing longer or harder, and every limit but L11 must still pass. If not, nothing is written and the card is put away with the grey line "The plan has changed since this suggestion, so it was put away." (`suggestion-stale`). The same check runs when the app comes back to the front.

**Answers** (`RBAnswer`): took(n) (0 the card's own choice, 1–2 the others), keptPlan, closedUnanswered (a card not answered by the end of the day of its first session, closed silently as Keep my plan), planChanged (put away: it no longer fitted), paused (put away: Stop sign or "I'm ill"). `closesOn` is the day of the first session it would change (today at the earliest).

**What is kept** (`suggestions.json` in the device's Application Support, `SuggestionKeep`, format 1, plus `rulebook-caps.json`): the switch (`on`: nil until he touches it, which means **on**), his answers (`RuleBookSettings`), every card oldest first (`SuggestionEntry`: the record with its choices, the limits each candidate failed, his answer; the other headlines; changeIDs; undone; the `before` snapshots; `claudeAsked`, `claudePicked`), his Stop sign and illness taps (`RBHealthTaps`), the days he tapped a place under "Something hurts?", and the sessions already asked. The week caps (what each week held when the plan was taken in) are frozen once per plan. A different plan taken in (`origin.takenAt`) starts a fresh list of cards and "asked" marks; his answers and taps stay. **Every part must read or the whole file counts as unreadable**: then no card is shown and nothing is written (never the defaults over his answers, never a pause ended silently); the page says "The suggestions' own notes could not be read, so suggestions are resting. Your plan is untouched." (`suggest-unreadable`), and Settings → Suggestions offers "Start the notes afresh" (`suggest-afresh`, asks "Start the suggestions' notes afresh?", then "Start afresh" `suggest-afresh-yes` / "Cancel"): the unreadable file is moved to `suggestions.unreadable-<time>.json`, never deleted.

**Per device, except the pause.** Neither file is in iCloud and neither is in a copy or the plan. The log of cards, his answers to them, "Something hurts?" and the settings are therefore **per device**. What is shared of a card is only its effect, an ordinary change to the plan.

**The pause, shared** (`PauseShare.swift`, `PlanCloud.pauseShare`, `SuggestionKeeper.tapsChanged` / `pauseFromICloud`). Stop sign and "I'm ill" (`RBHealthTaps`) are the same on all his devices: they go through the app's own iCloud folder as a separate small file, `Sync/pause.json` (format 1: `health`, and a stamp per part, `stop` and `ill`, each `{at, lifts}` in milliseconds), beside the plan and never inside the plan document or its merge. Every meeting with iCloud (the same plumbing as the diary: found, watched, coordinated, conflict copies read and cleared) reads it and any conflict copies, joins them with this device's taps and writes back what is joined; a file that cannot be read is parked (`parkFromICloud`) and never taken for "all clear"; nothing is read or written while this device's `suggestions.json` cannot be read. A tap here (`openedStopSign`, `stopSignByMistake`, `doctorSeen`, `ill`, `illByMistake`, `symptomFree`, `stillNotRight`) stamps the part it changed (`SuggestionKeep.stopStamp` / `illStamp`, kept in `suggestions.json`) and starts a meeting at once (`PlanCloud.localChanged`). **The rule, per part** (`PauseShare.join`): the newest stamp wins, except that a part that is on (stop: `stopSignSince` and no `doctorSeenOn` since; ill: `illSince` set) is lifted by an all clear only if that all clear ended this very pause or a later one (`lifts` ≥ the pause's stamp) and is not older than it. So an older all clear, an all clear from a device that never saw this pause, and a device from before 2.3 (stamps 0) never lift a pause. Two versions of the same illness keep every "Still not right" day of both. The join is done once more against the taps as they are at that moment, so a tap made while iCloud was being read is never lost. A pause or an illness that arrives puts away the open card (`putAwayOpen(.paused)`) and the iPhone makes no card while it lasts. **With iCloud off**, or before a device has met iCloud, each device keeps its own taps, exactly as before. Tests: `PauseShareTests.swift`.

### V.3 Stop sign, "I'm ill", "Something hurts?", his own edits

**The one pill** (`NotWellPill`, `not-well`) **[since 2.35 (115) only at the foot of a session's page; on Today the plate opens from the face Unwell]**: "Not well?", a small bordered caption-size pill (the size of the week card's "Key" pill), shown on Today (until 2.34) only when the plan lives in the app (on a session's page it always shows). **[Place and colour as built in 2.3; since 2.4.2 (80) it is grey (`Theme.secondary`) and sits centred at the very foot of Today, see "New in 2.4.2 (80)" below.]** On Today it was not in the header (the phase heading keeps the whole line): in 2.3 it sat in the Today colour at the right end of the morning question's title (`FeelCard`) while that was open, otherwise right-aligned on a row of its own under the morning line; at the foot of a session's page (`StopSignButton`) it stands as before (grey since 2.4.2 (80)). It opens a sheet (medium detent, title "Not well?", "Done" `not-well-close`, Escape closes) with two rows, each a button with one line under its words: "Stop sign" (`stop-sign`; "Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign and pauses suggestions.") and "I'm ill" (`ill-button`; "A cold, fever or stomach bug. Opens the illness questions and the steps back."). Tapping a row swaps the sheet's content for the page (one sheet, no second presentation); behaviour of both pages is unchanged. On a session that is today or later the page shows, beside them, "Paused" or "Rest — not until 48 h symptom-free" (`session-ladder`).

**Stop sign page** (`StopSignView`, navigation title "Stop sign", close button "Done" `stop-close`, Escape closes). Words, fixed, from `RuleBookWords`: "Stop training now." (red, `stop-title`); "Chest pain or pressure · unusual breathlessness · dizziness or fainting · a racing or uneven heartbeat."; "These need a doctor to look at them before you train again. If it is strong or does not pass, call 112."; "The app pauses all training suggestions until you tap "A doctor has seen me"."; "Training app, not medical advice." **Opening the page pauses at once** (`stopSignSince` = today, `doctorSeenOn` cleared) and puts away any open card (answer paused). While paused: "Paused" (`stop-paused`) and the full green button "A doctor has seen me" (`stop-doctor`), the only way out; no number and no waiting lifts it. "Opened by mistake" (`stop-mistake`) appears only on the day it was opened and takes it back (the cards it put away come back).

**I'm ill page** (`IllnessView`, title "I'm ill", close "Done" `ill-close`): the current step's fixed sentence (`stop-step`); the question "Fever, or chest / body aches?" with "Yes" (`stop-fever`, below the neck) and "No, a cold above the neck" (`stop-neck`), unless he is already resting or paused; "Symptom-free since" with a date (between the illness day and today) and "Save" (`stop-free`) while he is resting or has a cold; "Still not right" (`stop-not-right`, once a day, in week 1 back); "I tapped this by mistake" (`ill-mistake`) only on the day of the tap.

**The steps** (`RuleBook.ladderStep`, whole days, never hours: "48 h" is read as the two whole days after the symptom-free day, a little longer, never shorter). Fever: Rest ("Rest until 48 hours completely symptom-free. Your guide asks you to respect this strictly.") until two days after the symptom-free day; two extra easy days ("Two extra easy days, as your guide says after fever or chest symptoms."); then, by the number of days out: under 7 the plan as written; 7 to 20 days week 1 ("about half, all easy, no key sessions"), week 2 ("about three quarters, one quality session mid-week") and a week of "Back on your plan."; 21 days or more "The whole plan shifts instead (your guide, section 5)." (no card; T6's review is off). "Still not right" adds three easy days to week 1. A cold above the neck: "Cold above the neck: easy only, shorter, until it has gone." The steps come as cards of trigger S5 (their own, they may follow another card the same day; limits L10 and L11 do not apply to S5); keys and tests may be dropped by them, a simulation, the race and race week never.

**The grey line on Today** (`ladder-line`, `ladderStatus`; only when the plan lives in the app): "Suggestions are paused — Stop sign"; "Resting after illness: day 2 — until 48 hours symptom-free"; "Back after illness: day 1 — easy only"; "Cold: day 3 — easy only, shorter"; "Back after illness: day 4 — about half, all easy"; "Back after illness: day 9 — about three quarters" (day numbers invented). **No card is shown while paused or resting** (`quiet`; L10 also stops every other trigger); in the later steps only the steps' own cards come.

**Since 2.84 this panel is gone; the note Ache or pain does its work (see "New in 2.84").** Before: **"Something hurts?"** (`HurtsAsk`, `hurts-ask`): on a session's page, under "How hard was it?", for a logged session of today or yesterday, once per session (`hurtAsked`), when the switch (Q2, `somethingHurtsTap`) is on: buttons "Calf" (`hurts-calf`), "Achilles" (`hurts-achilles`), "Knee" (`hurts-knee`), "Other" (`hurts-other`), "Nothing hurts" (`hurts-none`), green outlined. Calf, Achilles and Knee mark the day; "Other" and "Nothing hurts" are only remembered. A marked day (today or yesterday) makes trigger Q2 build, for the first easy run within six days that may be touched: "row, same minutes, easy", "easy spin, same minutes", or rest (drop); the reason "Why: you said something hurts; your guide makes the Thursday run a row or an easy spin." The app says nothing about what is wrong.

**His own edit** (`OwnEditNote`, `own-edit-note`, one grey footnote, never red, never a question, never a block): on the Move page (`MoveView`, when the chosen day differs) and the Change page (`SessionEditView`), the first of the rule book's warnings for L1, L2, L3, L6, L8, said as a statement: "Friday is your rest day." / "That makes two hard days in a row." / "That week goes over its planned time." / "It is in your easy week; it is meant to stay." / "This one is protected in your plan." / "A missed session is gone for good." **The drag on iPad and Mac** (`MovedLine.move` in `WeekBoard.swift`, used by the week board and the month grid): the same statement, from `SuggestionKeeper.note(forMoving:to:)` worked out on the plan before the move, is shown as a grey footnote (`week-moved-note`) under "<title> moved to <day>" (`week-moved`) in the eight-second notice with "Undo". The move is always made; the line never blocks it.

### V.4 Settings → Suggestions

Row `settings-suggestions` under "Changes to the plan" in Settings → Your plan, shown only once the plan lives in the app: "Suggestions", sub "On — the app suggests, you decide" or "Off". The page (title "Suggestions", Cancel `suggest-cancel` with Escape, Save `suggest-save`; changes are held until Save): switch "Suggest changes to my plan" (`suggest-on`; "The app suggests, you decide: nothing in your plan changes until you tap Take it."); heading "Your answers"; four switches, blue: "Keep hard bike and hard run on days in a row" (`suggest-q1`; off lets the app suggest the run quality on Thursday), "Ask "Something hurts?" after a session" (`suggest-q2`), "An easy week brought forward leaves the later one easy too" (`suggest-q3`), "Long rides and runs grow a step at a time" (`suggest-q4`); heading "What was suggested" with every card newest first (`suggest-log-row`: day, headline, reason, and his answer in words: "Taken", "Other choice: …", "Kept my plan", "No answer", "Put away — the plan had changed", "Put away — you paused", "Taken, then undone", "Other choice: … — undone"; "No answer yet" while open), or "Nothing yet." (`suggest-log-empty`). The fifth open question (resting pulse) has no screen: it is fixed to "shown only". Save is disabled when the notes cannot be read.

### V.5 Claude built in (optional)

**Off until two things are done**: a key typed and the switch turned on. The switch (`claude-on`, "Let Claude choose among the suggestions", `UserDefaults` `claude-on`, per device) is disabled and says "Needs a key first." until a key exists; removing the key switches it off. Nothing about Claude happens without both.

**What Claude may do.** Only pick one number of the card's menu and write the reason. `ClaudePick`: 0 keeps the plan, 1 is the rule book's own pick, 2 and 3 its other choices. The rule book alone decides whether a card exists and what is on its menu (limits included); Claude never sees a move it could invent. Asked **once per card** (`claudeAsked`, so a restart or a second check never asks again), only right after a card was made today, never for a plan review.

**The card never waits.** It is shown at once with the rule book's pick. Claude gets **one attempt, no retry, 20 s** (`ClaudePick.requestTimeout`, `attempts` 1; the request and the session use the same timeout). When the answer comes it is used only if all hold: it came within 25 s of the ask (`ClaudePick.lateAfter`) and he has not touched the card since — opened "Other choice" or tapped anywhere on it (`SuggestionKeeper.touched`, `ClaudePick.mayUse`); the card is still the open card of today, unanswered, unchanged (same words, moves and snapshot), no change written; the pick is 1 or more (0, "keep the plan", leaves the card as it is, because the card has its own Keep button) and inside the menu; the reason passes `cleanWhy`; the card is re-checked against the plan (`fits`). Then the chosen choice takes the first place, its reason replaces the rule book's, the order of the other choices follows, `claudePicked` is set and the caption shows. So the card can change its words only within the first seconds and never after he has touched it. Any other outcome leaves the rule book's card.

**What the app checks in an answer** (`ClaudePick.read`): the stop reason must be a normal end (a refusal or cut-off is never read); the answer must be JSON with an integer `pick` (not a true/false) and a text `why`; the pick inside the menu; the reason made one line, given "Why: " if missing, 5 to 160 characters, and **none of** doctor, diagnos, injur, should see, medication, sleep, slept, hrv, pulse, medical, symptom, illness, sick, fever, physio, heart, pain (any case, anywhere in the text), no links or markup; and it must pass the rule book's own word check too (`RuleBook.l13Words`, L13: healthy, fit, safe, your heart, as whole words), inside `ClaudePick.cleanWhy`, so `read` and `accepts` both apply it. A reason that fails leaves the rule book's pick and reason. The footer stays on the card. The instructions sent with each question say: ONE short sentence, never medical, never sleep, resting pulse or HRV, never a number not in the situation.

**What is sent** (`ClaudePick.request`, `ClaudeContext.make`) to `https://api.anthropic.com/v1/messages` (model `claude-opus-5-5`, headers `anthropic-version` 2026-10-21 and the fallback beta, key in `x-api-key`, structured answer `{pick, why}`, effort low, `max_tokens` 16000, fallbacks default; an ephemeral session: no cache, no cookies): the fixed instructions; the menu (0 = keep my plan; 1 = the headline and the rule book's reason; 2, 3 = the other headlines); today's date; for each of the last 14 days that had a planned session, a done session, an extra or a morning answer: minutes planned, minutes done, the highest effort as "n of 10", the morning answer 1 to 5, extras such as "hike 90 min"; for each of the next 7 days: the sports, minutes and zone words, or "rest". **Not sent:** name, photographs, notes, session titles, tests, zones, weight, the race, Garmin or Health numbers, sleep, the key of any other service, the plan file, anything of another device. A freshly typed key is checked with one tiny message ("Reply OK", 16 tokens, nothing of his). Nothing goes anywhere else.

**The key** (`ClaudeKey`): Keychain generic password, service `com.schabbauer.AMSWorkoutSync.claude`, account `anthropic-key`, accessible after first unlock, not synchronised. Never in `UserDefaults`, the plan, a copy, iCloud, a log, the meter, an error message or the repository (public). Typed in a secure field (`claude-key`; spaces removed); "Save" (`claude-save`, full green; "Checking…" meanwhile) keeps it only if Anthropic accepts it; "Cancel" (`claude-cancel`, Escape) clears the field. Words: "Nothing typed yet. Type your Anthropic key into the field first."; "Anthropic did not accept this key." (also shown under "Key saved" after a 401 on a real question, `claude-problem`); "Anthropic could not be reached just now. Try again in a minute."; "This device could not keep the key. Try again." Saved: "Key saved" (green, `claude-status`) and dots; "Remove the key" (red outlined, `claude-remove`) asks "Remove the key?" with "Remove the key" and "Keep it" and the message "Claude stops choosing. The suggestions come from the rule book alone. You can type a key again at any time."

**The cap and the log.** `ClaudeMeter`: the month's ledger (`claude-meter.json`, per device): tokens in and out, US dollars, answers. Dollars are the app's own estimate from the tokens of each answer at 4.00 per million in (cache writes as input), 0.20 per million cache read, 20.00 per million out. A question is asked only while the month's dollars are under the cap **12.00** (`defaultCap`; 5.00 up to 2.37, raised in 2.38, fixed in code, checked before the question: the last answer can take the month a little over); a new calendar month starts from nothing. An answer that cannot be used is still counted. The page line (`claude-month`): "This month: 0.12 US dollars of 12.00 · 6 answers" (invented). The log (`claude-log.json`, per device, 200 kept, 30 shown, `claude-log-row`, heading "What Claude answered"): time, "Kept your plan" / "Chose: <headline>" / "No usable answer, the rule book's own pick stood", the reason, the cost; never the key and never the plan. The explanation on the page (three lines): what it does ("It picks among the choices the rule book offers and words the reason. It changes nothing; you still tap."), what goes (`claude-sent` and the line before it: the choices on the card and the rule book's reason; today's date; for each of the last 14 days the minutes planned and done, how hard the hardest session felt, the morning answer and any extras, such as a walk or hike of 30 minutes or more the watch recorded; the next 7 days of the plan, each session's sport, minutes and effort; the key, so Anthropic knows the question is his; then "Nothing else is sent: not your name, notes, session titles, photographs, tests, zones, weight, or the Health and Garmin morning numbers."), the cost ("It costs about a dollar a month, never more than 12 US dollars a month (5 up to 2.37; see 2.38). The app stops asking when the month reaches it."). At the foot: "Your key stays on this device only." Only the iPhone makes cards, so only the iPhone ever asks; a key typed on an iPad or a Mac is kept there and unused.

**Export for Claude** (`ClaudeExport.brief`, heading "Export for Claude", button "Share the plan as text" `claude-export`, opens the system share sheet): plain text, no code: "MY TRAINING SEASON" with the date; PHASES (with special weeks); TESTS AND ZONES (every test with threshold pulse, bike power, swim pace, weight, notes; the zones in use); THE LAST 8 WEEKS (minutes done / planned per sport, total, missed and not logged, extras that count as training); THE NEXT 4 WEEKS (each day's sessions: sport, minutes, zone words, title, "(done)" or "(missed)"). It **sends nothing by itself**, works with no key, and what happens to it after sharing is up to the app he shares it to. Settings row `settings-claude` under the heading "Claude" (between Garmin and Calendar): "Claude", sub "Off · lets Claude choose among the suggestions, and shares your plan as text" or "On · This month: …"; page title `claude-title`.

### V.6 The link to AMS Workout Companion and AMS Magic Morning Routine (`Neighbours.swift`, `NeighbourNotes.swift`, commit 7f32f05)

**It only works once the neighbour apps' matching versions are installed** (they write and read the same note). Until then there is no note, none of it shows, and the app behaves as before. The screens call the apps "Workouts" and "Magic Morning".

**The note.** One small piece of JSON in one Keychain item: service `ams.training.notes`, account `v1`, access group `D24ENP83QQ.com.schabbauer.AMSWorkoutSync` (this app's own group; the neighbours list it in their entitlements), accessible after first unlock, **not synchronised**: on this iPhone only. It holds `format` (1), `feel` (day, value 1–5, time, from: "morning", "training" or "workouts") and `done` (a list: id, day, kind "strength", "stretch" or "routine", title, minutes, effort, time, from). Fields this app does not know are kept and written back unchanged; a note that is broken or of a higher `format` is neither read nor changed (as if there were none); only the last 14 days of `done` are kept when this app writes (`pruned`); a note larger than 8000 bytes is not written. Every failure is silent. Which apps are installed is asked with `canOpenURL` for `amsworkouts` and `amsmorning` (`LSApplicationQueriesSchemes`), nothing else of them is read. This app opens on `amsworkoutsync://today` (its existing scheme) from the neighbours, onto the first screen of Today.

**When.** `Neighbours.cameToFront` runs when Today appears and when the app comes to the front: reads the note, takes over this morning's answer, or hands on his own.

**The morning answer, taken once** (`NeighbourRules.takeOverFeel` / `writingFeel`). If the diary has no answer for today and the note's `feel` is of today and a value 1–5, that answer goes into the diary (`Diary.setFeel`) and the question card is not shown (`hasFeel`). The first answer of the day wins: an answer given in this app is never replaced by a note. An answer that was itself taken over (marked by day in UserDefaults, `neighbour.feelTakenOverDay`, or equal to a neighbour's note of today) is not his own: while the note of today is from another app, a changed value in it replaces the diary's answer (`takeOverFeel(..., ownAnswerWasTakenOver:)`, test `testTakenOverAnswerFollowsTheNotesButOwnAnswerNeverChanges`). If he answered here, the answer is put in the note (`from: "training"`) unless a note of today from another app is there; this app only ever changes its own earlier answer, and an earlier day's note is replaced. The five words: Bad (1), Tired (2), OK (3), Good (4), Great (5). The answer is **a normal answer after that**: shared through iCloud (`diary.json`), in the Mornings bars, read by the rule book (T1 and the "tired week"), and given to Claude as the morning number. The line on Today (`feel-from-neighbour`): "Feeling good — from Magic Morning" (or "from Workouts"); grey, one line, no tap: an answer taken over cannot be changed here, so one calm grey caption under it says "Answered in Magic Morning — change it there." (`feel-from-neighbour-note`; "Workouts" when that app gave it). It replaces the answer on the Health line for that day. No line when he answered here; that answer is changed by a tap on the morning line as before.

**Strength done in Workouts** (*since 2.16 build 92 the tap is replaced by a tick: see "New in 2.16"; what follows now holds only as the fallback, the "Log it" line, when the tick cannot happen*) (`Neighbours.strength(for:among:)`, `NeighbourDoneLine`, `neighbour-done`). On a strength session still to do that is the first strength session of its day still to do, when the note holds a `strength` item for that day that has not been used: the grey line "Done in Workouts at 07:40 · 35 min" (time in the phone's zone; a missing part is left out) and the small full-green button "Log it" (`neighbour-log`); on the session's page and under the session on Today. "Log it" logs through the ordinary logging (`Store.log`): duration = the note's minutes, or the planned length if there are none (nothing is logged if there is neither), effort = the note's if 1–10. Nothing is logged without the tap. The note's id is kept (`neighbour.loggedFrom` in `UserDefaults`, **per device**) so it is used once; afterwards the session says "Logged from Workouts". "Open Workouts" (`open-workouts`, small grey) on a strength session's page, shown only when Workouts is installed; it opens `amsworkouts://open`.

**Stretching** (`NeighbourRules.stretchMornings`): "Stretching: 4 of the last 7 mornings" (`stretch-line`, caption, grey) in the Load card on Progress, the number of different days with a `stretch` item in the last 7 days, today included; no line when there is no stretch item at all. A count only: nothing reads it and no suggestion uses it.

**What it does not do.** It never writes to the plan by itself. The only things that enter from the neighbours are the morning answer (into the diary) and a strength session he logs with "Log it". Nothing is sent to the internet.

### V.7 Identifiers, signs, switches, tests

* **Identifiers (new):** `suggestion-card, suggestion-headline, suggestion-why, suggestion-claude, suggestion-take, suggestion-keep, suggestion-other, suggestion-other-1, suggestion-other-2, suggestion-changed, suggestion-undo, suggestion-stale, suggestion-gone, suggestion-undo-refused, ladder-line, session-ladder, stop-sign, ill-button, stop-title, stop-paused, stop-doctor, stop-mistake, stop-close, stop-step, stop-fever, stop-neck, stop-free, stop-not-right, ill-close, ill-mistake, hurts-ask, hurts-calf, hurts-achilles, hurts-knee, hurts-other, hurts-none, own-edit-note, week-moved-note, settings-suggestions, suggest-on, suggest-q1 to suggest-q4, suggest-cancel, suggest-save, suggest-log-row, suggest-log-empty, suggest-unreadable, suggest-afresh, suggest-afresh-yes · settings-claude, claude-title, claude-key, claude-save, claude-cancel, claude-status, claude-remove, claude-on, claude-month, claude-problem, claude-log-row, claude-export, claude-sent · feel-from-neighbour, neighbour-done, neighbour-log, open-workouts, stretch-line`.
* **DEBUG switches:** `AMSWS_SUGGEST` (`card`, `other`, `changed`: a card on Today made by the real engine from two invented poor mornings, or a fixed sample), `AMSWS_SUGGEST_LOG` (three invented log rows), `AMSWS_STOP` (the Stop sign page), `AMSWS_HURTS` ("Something hurts?"), `AMSWS_CLAUDE_PAGE` (the Claude page), `AMSWS_FAKE_CLAUDE` (a saved key, invented rows, no network), `AMSWS_FAKE_NOTES` (invented neighbour notes: a feel from Magic Morning, a strength note for today, four stretch mornings).
* **Signs added** (each with words in How this works → Signs in this app): the card's solid blue Take it beside the outlined Keep my plan (2.43; the two were equal outlines before); the blue "Other choice"; "Changed — Undo"; the grey ladder line; the small "Not well?" pill (with the plate's "Stop sign" and "I'm ill"); the grey "Answered in Magic Morning — change it there."; the red "Stop training now." and the green "A doctor has seen me"; the green outlined place buttons; the grey own-edit line; the grey "Picked by Claude…"; green "Key saved" with dots; the cost line; the grey "— from Magic Morning" line; the grey "Done in Workouts…" with the small green "Log it"; "Open Workouts"; the grey "Stretching: n of the last 7 mornings".
* **Collisions with older signs, checked against "a mark or colour means one thing":**
  * *Blue.* Blue means "changing the plan" (Move, Change, + Session). The card's "Take it" changes it; "Keep my plan" does not, but is outlined in the same blue on purpose, so that the two answers weigh the same. Said in the signs as "your answer to a change"; a soft collision, recorded.
  * *Full green.* The full green "Done" means "recorded as planned" and "Log it" (small, beside the Workouts line) means "record what Workouts says": both mean "record it"; "Log it" is small and always beside its words. A session can show both. Recorded as the near-collision of 2.3.
  * *Green outlined.* The place buttons under "Something hurts?" are green outlined ordinary actions, as defined; they change nothing in the plan.
  * *Red.* "Stop training now." is the one red heading, as red means a warning. The own-edit line is grey, never red, on purpose.
  * *Grey lines.* The ladder line, the own-edit line, the Workouts line, the "— from Magic Morning" line and the stretching line are all grey information; none carries a different meaning by colour alone; each has its words.
  * *Green switch (Claude) and blue switches (Suggestions).* A switch's colour is not a sign; the words beside it say what it does.
* **Tests (new):** model tests (`Core/Tests/WorkoutCoreTests`): `RuleBookTests.swift`, `RuleBookTriggerTests.swift`, `RuleBookExampleTests.swift` (the worked examples), `SuggestionLogTests.swift`, `SuggestionSafetyTests.swift`, `ClaudePickTests.swift`, `ClaudeWiringTests.swift`, `PauseShareTests.swift` (the shared pause, Claude's word check, the late answer), `NeighbourNotesTests.swift` (with `RuleBookFixture.swift`); UI tests: `UITests/SuggestionUITests.swift`, `ClaudeUITests.swift`, `NeighbourUITests.swift` (invented plan, the DEBUG switches above). Pass/fail is Apple's run after each push; they were not re-run for this text.

### V.8 What 2.3 deliberately does not do

* It never changes the plan without a tap. It never adds a session, lengthens, hardens, makes up the missed, or touches a test, a race simulation, the race or race week.
* It is never driven by sleep, resting pulse, Body Battery, stress or HRV; Garmin's numbers still never reach a rule (2.17: except the strength tick of a session; see "New in 2.17").
* It never speaks like a doctor: fixed words, the footer on every card, the Stop sign sends him to a doctor, not to a number.
* Claude never decides whether a card appears, never adds a choice, never changes the plan and never receives the key's owner's name, photographs, notes, tests, weight, or Health's and Garmin's morning numbers (walks and hikes of 30 minutes or more the watch recorded go as extras, as listed above).
* The cards, his answers to them and the Claude key, switch, count and log are per device; the iPad and Mac make no cards. The pause and the illness steps are shared through iCloud (`pause.json`), and stay per device only with iCloud off.
* The plan review (T6) is off.
* The neighbour link needs the neighbour apps' matching versions and reaches nothing but the iPhone's own password store.

## New in 2.4 (78) — Claude says when it cannot choose, one morning answer on every device, sign fixes

One idea: **when something is not as it seems, the screen says so in words, and a mark or colour means one thing.** Nothing in the plan, the rule book or the data of the plan changes. Version shown: 2.4 (78), 25 November 2026.

### X.1 Claude says when it cannot choose

**Before (2.3).** When Anthropic refused (key ended, no credit), the app silently used the rule book's own pick; only one line in the log under Settings › Connections › Claude said so.

**Now.** While the trouble lasts, two places say so in words: one line on Settings › Connections › Claude under "Key saved", and one grey line on the suggestion card on Today, under the reason (`Why:` line). The suggestion itself always appears and works; only who picks changes. Nothing is ever bought by the app.

**What decides the case** (from the answer to the request for a card; the first rule that fits wins):

| Answer from Anthropic | Case |
|---|---|
| HTTP 401 or 403 | key no longer accepted |
| HTTP 402, or an error of type `billing_error`, or an error message that speaks of the credit balance | no credit |
| the app's own month meter is at its 5-dollar cap (checked before the question, so nothing is sent) | cap reached |
| anything else: no network, timeouts, HTTP 429, 5xx, an unusable answer | no line at all; one line in the log, as in 2.3 |

**The words** (fixed; page / card):

1. Key no longer accepted. Page: "Anthropic no longer accepts this key. It may have ended or been removed. Until you type a new one, the rule book chooses alone." Card: "Claude could not choose: Anthropic no longer accepts your key. Settings › Connections › Claude."
2. No credit. Page: "Your Anthropic account has no credit left. Until you add credit at Anthropic, the rule book chooses alone." Card: "Claude could not choose: your Anthropic account has no credit left. Settings › Connections › Claude."
3. Cap reached. Page: "This month's 12 US dollars (5 up to 2.37) are used. Claude chooses again next month. Until then the rule book chooses alone." Card: "Claude could not choose: this month's 12 US dollars (5 up to 2.37) are used." (no pointer to Settings: nothing to fix there.)

**The row** Settings › Connections › Claude then reads "On, but not choosing · " followed by "key no longer accepted", "no credit left at Anthropic" or "this month's 12 US dollars are used".

**When it clears.** At the next answer with HTTP 200, or when a new key is typed and accepted (a key change). It is kept across restarts (it is a small per-device note, never in iCloud, never in the plan or a copy). The cap case also ends by itself when the month turns, because the meter does. The grey card line is shown on the card only while the trouble lasts, in the same grey as the other card lines; it carries no colour of its own and no button. It changes nothing in the card's menu, its buttons, its checks or its words. It is not read by the rule book and never sent anywhere.

**Unchanged:** one try of at most 20 seconds per card, the answer checks, the word check, the data sent, the 5-dollar cap, the log (a line is still written for every refusal, including these).

### X.2 A taken-over morning answer says so on every device

**Before.** Only the iPhone that took the answer over from AMS Magic Morning Routine (or AMS Workout Companion) showed "Feeling good — from Magic Morning" with the grey "Answered in Magic Morning — change it there." and kept it unchangeable. The diary document that travels through iCloud held only the value, so an iPad or Mac showed the answer as its own and offered to change it.

**Now.** The diary document gains an optional field `feelFrom` (day → the app that answered; `"morning"` for Magic Morning, `"workouts"` for Workouts, the same words as the note's `from`). It is written when an answer is taken over. When two devices meet (the iCloud merge), `feelFrom` follows the winning answer of the day: whichever device's answer for that day wins, its `feelFrom` (or its absence) wins with it, so a value is never shown with another answer's origin. An answer given in this app (the five faces, or a change of an own answer) removes that day's `feelFrom`. An older app version ignores the field and keeps writing the document as before; a newer version reading a document without it shows the answer as the user's own. iPad and Mac now show the same line, "Feeling good — from Magic Morning", and the grey line "Answered in Magic Morning — change it there."; the answer cannot be changed there. Everything else about taking over (first answer of the day wins, Mornings bars, rule book reading, Claude's numbers) is as in V.6.

### X.3 Sign fixes (a mark or colour means one thing)

1. **Year view, today.** Today's day square is outlined in **green**, the green of today everywhere else (before: a dark outline). The key under the months shows the green outline for "Today". Rest day stays a grey empty outline; race day stays red.
2. **Waiting to sync.** The "Waiting to sync" labels (cards, the session's page) and the waiting headline on a session's page are **grey** (before: green, which means done). Green means done only.
3. **"Send it now".** In the red warning at the top of Today (logging has waited more than a day; only while the plan is in Excel) the button "Send it now" is **green** (before: red). Red stays for the warning's frame and for things that take something away.
4. **Words beside marks.** The share mark says **"Send"** (a session's page, and photographs); the flag on Progress says **"The race"**; in Move, "+1" reads **"+1 day"**; the small mark on an extra reads **"Counts as training"** (before: marks alone).
5. **Sessions, the four numbers.** No number counts rest days any more (`PlanTab.filterCount`, rule `PlanOverview.countedInAll`; before: Upcoming and All counted rest days still to come, and so did the bar). All = Done + Missed + Upcoming, and the bar is drawn from the same three counts. The lists themselves still show rest days.
6. **Race day badge.** A race day's badge shows the **flag** (before: the general "other" mark), so the flag means the race everywhere (Progress, the Plan page's season bars, badges).

### X.4 Icons

All the app's hand-drawn marks now come from the central AMS icon library that every AMS app shares. Nothing looks different.

### X.5 Identifiers, signs, tests

* **Signs added or changed** (each with words in How this works → Signs in this app): the grey "Claude could not choose: …" line on a card; the grey line under "Key saved" and the row "On, but not choosing · …"; the green outline on Year; grey "Waiting to sync"; green "Send it now"; "Send", "The race", "+1 day" and "Counts as training" beside their marks; the flag on a race day's badge; the heart on "Log details" (Apple Health holds numbers for this session) is now listed there too; "Feeling good — from Magic Morning" is the same on iPhone, iPad and Mac.
* **Collisions checked:** green means done only (no waiting words, no warning in green except the one action that puts things right, a button, never a status); grey lines are information, each with words; red is the warning frame and what takes something away.
* **Tests:** one small data test per rule: the case chosen from each kind of answer (401, 403, 402, `billing_error`, the credit-balance message, the cap, 429, 5xx, timeout); clearing on HTTP 200 and on a key change; kept across a restart; `feelFrom` written, merged with the winning answer, removed by an own answer, ignored by the older shape; the count on All against Done + Missed + Upcoming. One screen test finds the new lines and buttons by their identifiers.

### X.6 What 2.4 deliberately does not do

* It does not buy, top up or change anything at Anthropic; it only says what happened.
* It shows nothing for a short hiccup (no network, Anthropic busy, HTTP 429 or 5xx): only the log.
* It does not change who may make cards (the iPhone only), the rule book, the plan or any figure.

## New in 2.4.1 (79) — season bars: a letter for easy and test weeks

**Also in 2.4.1: an iPad or Mac that shows an old workbook takes iCloud's plan.** Found on his Mac on 25 November 2026: a workbook bookmark and cached copy from September made `Store.hasNoPlanAtAll` false, so the device's `cloudRole` was `.excel`, which waited for a move-in page that only the iPhone has. The Mac went on showing the old Excel file, Today offered **Connect Dropbox** (`today-connect-dropbox`), and the status dot still read "Same on all devices". Rule now: `PlanMeeting.takesCloudPlanOverWorkbook(isPhone:cloudHasPlan:)` — true for an iPad or Mac when iCloud holds a plan; the meeting then adopts it (`PlanCloud.adopt` → `Store.adoptOverOldWorkbook` → `useCloudPlan`, the same path as the iPhone's "Use the plan from iCloud": anything waiting is written into that plan, the home becomes the app, the cached workbook stays on disk). The iPhone on Excel is unchanged (asked on its move-in page). Tests: data test `testAnIPadOrMacShowingTheOldWorkbookTakesTheCloudPlan`, screen test `ICloudUITests.testADeviceShowingTheOldWorkbookTakesThePlanFromICloud`.

One idea: **pale means one thing.** Only the season bars on iPad and Mac change; the iPhone has no season bars. Nothing in the plan, the rule book or the data changes. Version shown: 2.4.1 (79), 25 November 2026.

**Before (2.4).** An easy week was a pale bar (38 % strength) and showed "Easy" above it only where the bar was at least 26 points wide; a test week showed "Test" only where there was room, and nothing on a narrow bar. The key read "Pale = easy week · Tap a bar to see its week". Pale also means still to do (Year, By sport, the week card on Today), so one sign had two meanings.

**Now.**
* Every bar (`season-week-<n>`, identifiers unchanged) has its phase's full colour. Easy weeks are still shorter bars, because less is planned.
* **The letter rule** `PlanOverview.weekLetter(isEasy:isTest:)`: a test week shows "T"; otherwise an easy week shows "E"; otherwise nothing. A test week therefore always shows, also on a narrow bar.
* **Words instead of letters** from a bar width of 26 points: "Test" and "Easy" take the place of "T" and "E".
* **The key** (`season-key`): with letters, "E = easy week · T = test week · Tap a bar to see its week", naming only the letters that occur in the plan; with the whole words, "Tap a bar to see its week".
* **The outline** round the chosen week (or the weeks of the month) grows by the letter's height, so it goes round the letter too.
* Unchanged: bar height, phase colours, the Today line, the flag, tapping a bar, the screen-reader label.

**Signs.** Pale now means still to do only. The sign-check finding "pale has two meanings" is closed. How this works (Plan, the season bars; Season) and Signs in this app (On iPad and Mac, the Plan page) say it in the same words.

**Tests.** One small data test for `weekLetter` (test, easy, both, neither).

## New in 2.4.2 (80) — Not well? at the foot of Today, in grey

One thing changes: where the "Not well?" pill sits on Today, and its colour. Nothing in the plan, the rule book, the data or any other screen changes. Version shown: 2.4.2 (80), 25 November 2026.

**Before (2.3 to 2.4.1).** On Today the pill was a small bordered pill in the Today colour near the top: at the right end of the title "How do you feel?" while the morning question was open (`FeelCard`), otherwise on a right-aligned row of its own just under the morning line. The owner found it a very prominent place that "does not feel positive". At the foot of a session's page it was also in the Today colour.

**Now.**
* **Where.** On Today: one pill, centred, at the very foot of the screen, under everything else, under the Tomorrow block. It is no longer beside or under the morning question, and there is no row for it near the top. Shown on Today only once the plan lives in the app (unchanged). On a session's page (`StopSignButton`): at the foot, as before.
* **Style.** Small bordered pill, caption-size text, grey (`Theme.secondary`) on Today and on a session's page (before: the Today colour). It stays a button with its words, not a status mark; grey keeps its other meanings only for lines of information.
* **Identifier** unchanged: `not-well`.
* **What it opens** unchanged: the sheet "Not well?" with two rows, "Stop sign" (`stop-sign`) and "I'm ill" (`ill-button`), "Done" `not-well-close`; both pages behave as before.

**Signs.** The small grey pill "Not well?" at the foot of Today and of a session opens Stop sign / I'm ill. How this works (Today, the morning; Stop sign and I'm ill) and Signs in this app (Suggestions) say it in the same words.

**Tests.** No new rule, so no new data test. The existing screen test `SuggestionUITests.testStopSignPageOpens` finds the pill by its identifier `not-well`.

## New in 2.5 (81) — data kept safer, one number for one thing, a tidier look

Version shown: 2.5 (81), 25 November 2026. The base is the released 2.4.2 (80) plus one fix (the green "Done" tick's spoken name, lost in 2.4 when the drawn marks moved to AMS-Icons, is one accessibility element again). This section lists what 2.5 changes; where an older section says otherwise, this section is the newer.

### Kept safe

* **Thursday rides, one name per week.** `ThursdayRides.key(for:)` = `App!thu-<Monday of the ride's week>`. `Store.addSessions(_:why:)` passes it as `fixedKey` to `PlanBook.add(_:why:fixedKey:)` when `why == ThursdayRides.why`; if the book already holds that name, nothing is added and the existing session is returned. Two devices adding the rides before iCloud carried them over therefore make one ride per Thursday, and the meeting joins them by name (before: two, with random names). An ordinary new session still gets `App!<counter><random>`; a fixed name starts with a letter after the "!", so the two never meet. Data test: `testTwoDevicesAddingTheRidesMakeOneRidePerThursday`.
* **Suggestions never from a stale plan.** The suggestion keeper's input cache key and the plan version a Claude question was asked against both include `Store.bookVersion` (counts every plan put on screen, also a meeting's). After a change from another device the input is made afresh and a Claude answer for the old version is dropped (`claudeAnswered`), so "Take it" cannot write over that change.
* **Go back to Excel waits for iCloud.** See 3.x "Going back" above: `canGoBack` needs `!planIsShared` and `cloudChecked` (`cloud.root != nil && cloud.lastMet != nil`); `goBackWaits` shows the grey line `plan-go-back-waits`. `goBackToExcel()` notes `bookVersion` before it downloads the workbook and, if it changed, writes nothing and sets `homeProblem` "The plan changed while it was being written back. Nothing was switched; try again."
* **A taken-over morning answer keeps its time.** `NeighbourRules.takenOverMoment(_:now:)` = the note's own `at`, never later than now, now when it does not read. `Neighbours` passes it to `Diary.setFeel(_:on:from:at:)`, so an answer given later in this app on another device is newer by its mark and is not replaced. The "taken over" marker counts only while the diary still holds the `from` note (a merge that left no `from` means an own answer). Data test: `testATakenOverAnswerKeepsTheNotesOwnTime`.
* **Newest safety copy.** `Store.newestSafetyCopy()` orders by the moment the copy was made (`Store.copyMoment`), not by file name: `plan-<day>-before-0912` is newer than the start-of-day `plan-<day>` though it sorts before it. It is the copy taken when the plan file will not open.
* **iPad and Mac never log into the old workbook.** The logging gate (`canLog`) is `Device.isPhone && dropboxPath != nil && Dropbox.isConnected` when the plan is not in the app. On an iPad or Mac whose plan is not yet in the app, Today's header shows the grey caption "The plan is on its way from iCloud" (`today-plan-on-its-way`) instead of the Connect Dropbox chip (before: the chip; what was logged was lost when the device took iCloud's plan, 2.4.1).
* **An entry from the Excel days.** In `PlanBook.apply`, a queued entry made before the plan moved in (`createdAt < origin.takenAt`) is looked up with `Sync.findWorkout` (sport, and day or wording) and not by its stored row key, which may now name another session; if none is found it stays waiting with `BookError.noSession`. Its `completedAt` is the time it was made (`createdAt`), not the time it was written. Data test: `testAnEntryFromTheExcelDaysIsNotWrittenIntoAnotherSession`.

### One number for one thing

* **Sessions without rest days.** `PlanBook.trainingCount` (sessions whose discipline is not rest) is the count on Safety copies ("N sessions · M done · K changes so far"), on the iCloud page (`TwoPlansView`: "N sessions · M done", and the "N sessions, M done, last change …" line) and in "Plan from your iPhone · N sessions" (`PlanState.arrived`): the same number as the Sessions tab and Settings → Your plan. Data test: `testTrainingCountLeavesRestDaysOut`.
* **One way to write a length.** `formatDuration` writes "1h 10m" (the space is a non-breaking one, so a length never splits over two lines), "45m", "5m 30s" and, for nothing, "0m" (before: "0s"). It is used by the month chips and week cards (before: "45 min" below an hour), Thursday rides, Progress (`hoursShort`: "66h 08m", before "66h"), Today's health line and Garmin sleep (`GarminWords.sleep`: "7h 20m", before "7 h 20").
* **Plan page numbers.** By sport: "<done> done of <planned>", or "<planned> planned" while nothing is done. Plan followed: "<done> of <due> sessions due so far", plus the caption "<n> more done ahead of its day" from `PlanOverview.doneAhead` (sessions in the range recorded on a day after today; they count in the hours done, not in "followed"). The Load card: title "Load" with the note "last 12 weeks, up to today" (always about now, whatever week is chosen), "This week so far N · usual week M", the line "Load = minutes × how hard (1–10)", numbers by an en_GB decimal formatter with a real minus sign (`PlanNumbers.figure`), as on Progress. Data test: `testASessionDoneAheadIsNamedNotCountedAsFollowed`.
* **Progress words.** The race card: "done so far, of N in the plan". So far: "Of the M sessions due up to yesterday, N were done" (figure "done"). Consistency: "in a row now", "most in a row". "Which sport runs behind" and "Where the hours went": the percentage and the figure stand directly after the sport's name (fixed widths), the bar or the plan note after them. The foot line, the Missed-or-moved card and Your zones say nothing of the workbook when `planLivesHere`. Today's line in the road is `Theme.today` (before: the text colour).

### Looks, iPhone

* **Today.** The grey "Answered in Magic Morning — change it there." line has a line of its own: `GarminMorningRow(alone:)` is true only when there is neither a health line nor a taken-over answer. The Garmin line is a `ViewThatFits` that breaks between two figures (never after a " · "), last resort three lines. On a first run with no plan (`view.plan.isEmpty`) Today shows one grey line "No plan yet — Settings → Your plan brings it in." (`today-no-plan`) and no week card and no session card (before: "0s planned" and an empty card). The week card's hours stand under the title "This week" on the left; the bar stays at the right. "Rest / not a plan sport" is a row of its own in the week key.
* **Buttons.** `Theme.mainButton` is the full-colour main button's green, `#00875A` by day and at night (white words need the deeper green; `Theme.today` stays the bright mint at night for text and marks). `mainSmallButton()` is the small full-colour style. Used on a to-do session's "Done · 1h 10m" (`session-done-as-planned`), Save on the Garmin and Claude pages, and every full-width main button (Enter a test result, Save on the log, edit, extra and test forms, Add rides, Sync now, Use this one, the move-in buttons, Send it now). On the log form, "Use" for a Health workout is `.bordered` (only Save is full colour); a soft fade above Save shows the form runs under it.
* **Figures beside names.** Zone sheet rows (`zone-row`: label, then value, then a spacer); Progress SportCard and MixCard; the This week card; the date beside the version in What's new.
* **Settings sub-pages.** Garmin, Claude and The plan moves in use the small centred inline title (`garmin-title`, `claude-title`, `movein-title`) like the others; Cancel on The plan moves in is a toolbar item. "Save it" on a new extra is "Save" (`extra-save`). The Garmin morning plate (`MorningNumbersView`) is in a navigation stack with Done at the top right (`morning-plate-done`, Escape on a Mac).
* **How this works.** Each part's name is a heading (`.title3`, bold, `Theme.today`, header trait); a paragraph that opens with a short title line and a bullet list gets a bold heading (unchanged).
* **Night tint.** `Theme.stillToDo(_:)` = the sport's colour at 0.34 by day and 0.58 at night; used by the week strip's still-to-do bars (`StateFill`) and by the Year squares (`yearFill`), so the two agree and the sports read apart at night. By day nothing changes.
* **Smaller.** The zone sheet's height follows its content (`presentationDetents` `.height(content + 64)` and `.large`). Enter a test result: the boxes sit in one `Grid` (name, box 84 points, unit). The average heart rate box has the grey example "e.g. 135" (`LogForm`, `ExtraFormView`). A rest day in the Sessions list has no intensity pill when its text is empty or a dash. The iCloud page's Your devices box is full width. Photos: "On this phone only, and in the iPhone's own backup." on an iPhone, "On this device only." on an iPad or Mac, then " Not in iCloud, not in Dropbox.". Settings → Your plan on an iPad or Mac: "Lives in this app and in iCloud", or "Lives in this app — iCloud is off" when `cloud.status == .off`. Escape is Cancel on the Move page (`keyboardShortcut(.cancelAction)`). The "Done" tick's spoken name is "Done" (one accessibility element).

### Looks, iPad and Mac (the Plan page)

* **Month** (`MonthGrid(fitHeight:)`). The page tells the month the height left under the heading (`PlanPage.topHeight`); a hidden copy of the weeks with full titles is measured, and when it does not fit, every chip uses the short sport word (as in a narrow cell; the narrow-cell rule is unchanged). The Plan page's scroll view brings today's week row (`MonthGrid.rowID`) into view, anchored at the bottom, on appearing, on changing the view and on changing the month, only for the current month. The extra chip (`MonthExtraChip`) has the name on the whole width and the length and the paler tick on the line under it.
* **Week** (`WeekBoard.twoRows(in:)`). When four to six columns fit (`columns(in:)`), the week stands in two rows, Monday to Thursday over Friday to Sunday, each column `(width − 3 gaps) / 4` wide; no sideways swipe and no "swipe sideways" in the hint. Seven columns, or fewer than four, behave as before. A column's heading is "Mon 22 Mar" on a Monday and on the 1st of a month, otherwise "Tue 23". `BoardCard.keepTogether` joins ranges and units with non-breaking characters ("95–105 rpm", "Z3–low Z4", "4×3 min"); it is used on the week card and the month chip titles.
* **Heading.** The switch and the buttons stand on one line, the title and its time always on a line of their own under it (before: all on one line when the window was wide).
* **Year.** The hours of every month block stand on the second line, under the name; every block is padded to six week rows, so the blocks are the same height; Phases (`SeasonPhases(columns: 2)`) stand in two columns, each phase as its name with "dates · weeks · hours" under it (one column and one row each remains on the other uses).
* **Season bars.** `todayMark(skip:)`: the green Today line is drawn in two pieces, leaving the span of the E or T letter of today's week (`letterSpan`).

### Words in the guide

How this works, What's new 2.2 and this specification had wrong or old sentences corrected (the old Season page, Excel as the plan's normal home, the order of things on Today, and more). The guide's parts that changed with 2.5 are named at the end of the 2.5 entry in What's new.

### Tests

New small data tests: Thursday rides (`ThursdayRidesTests`), the taken-over morning moment (`NeighbourNotesTests`), an Excel-days entry (`PlanBookTests`), `trainingCount` (`PlanOverviewCountTests`), `doneAhead` (`PlanOverviewTests`). `ReadingTests` follows the new `formatDuration` ("0m" for nothing). No new screen test; the existing ones find their things by the same identifiers.

## New in 2.6 (82) — the Body page

Version shown: 2.6 (82), 25 November 2026. The base is the released 2.5 (81). One new page, **Body**, and one behind-the-scenes fix. Where an older section says otherwise (four tabs, five rows in the side list), this section is the newer. The page is shown only: it changes no plan and makes no suggestion.

### B.1 Where it sits

* **iPhone.** A fifth tab in the middle of the bar. Before: Today · Sessions · Progress · Settings (`today`, `plan`, `progress`, `settings`). Now: Today · Sessions · Body · Progress · Settings, the new id `body`. Each cell is a fifth of the bar. Identifier `tab-body`. Pressing the Body tab again does nothing special.
* **iPad and Mac.** Its own row in the side list. Before: Today · Plan · Sessions · Progress · Settings. Now: Today · Plan · Sessions · Body · Progress · Settings (six rows). Identifier `side-body`. On a Mac, Command + 1 to 6 choose a row.
* **Mark and colour.** A heart with a pulse line. The colour is raspberry, a deep pink, for the page's heading, its head card and its tab; no other part of the app uses it. (Exact values: see the code, `Theme`.)

### B.2 The page (identifier `body-page`)

* **Top line:** the day and when the numbers were read, "Wed 25 Nov · read 17:31".
* **Head card "Body Battery"** (`body-hero`): filled with raspberry, white words. The number now (example 40) with the word "now"; beside it "Highest today 82" and, when there were workouts, "2 workouts took 23" (the points the day's workouts cost: the sum of the drains of the workouts whose cost Garmin gives, others are not counted). Under it the curve from midnight to now, ending at a white dot (now); the rest of the day stays empty, no dotted line. An hour scale 00 · 06 · 12 · 18 · 24, and each of today's workouts as a short solid white bar above the curve (until 2.6 a tap on it did nothing; since 2.7 it opens a page, see "New in 2.7"), as long as the workout lasted, with its words above it and a thin white line down from each end ("Run −18", "Swim −9"; the bar runs from the workout's `start` to its `end`; no lighter or pale band). A workout whose cost Garmin does not give (`drain` is nil) shows its name only.
* **Four tiles**, each with the name in small capitals, the figure right beside its unit, one grey line and seven slim bars for the last seven days with the weekday letters under them:

| Tile | Identifier | Figure | Grey line |
|---|---|---|---|
| Sleep | `body-tile-sleep` | last night's time, "6h 10m" | "7-night average 5h 50m" |
| HRV | `body-tile-hrv` | last night's value, "48 ms" | "your normal 42–55"; while Garmin gives no range yet (`stillLearning`), "still learning your normal" (Garmin needs about three weeks of nights) |
| Resting pulse | `body-tile-resting` | today's, "52 beats" | "your normal 51" |
| Stress | `body-tile-stress` | today's average, "31 average" | "highest today 74" |

* All seven bars are the same full raspberry (no paler bars). A day without a reading shows a small grey dash "–" where its bar would be, never a zero (`DayValue.value` is nil). Today's bar is the last one; its weekday letter is bold and green (`Theme.today`, today's green everywhere).
* Lengths are written as everywhere in the app (`formatDuration`): "6h 10m", never "6 h 10".
* **Sleep is shown only.** It never leads to a suggestion (the owner's own decision).
* **Tap a tile** (`body-peek`): a small page with that instrument's seven days in numbers, newest first; title e.g. "Sleep · last 7 days"; the first row reads "Today" (for Sleep and HRV "Last night"); a day without data reads "no reading". Button Done (`body-peek-done`); on a Mac Escape closes it.
* **Foot** (until 2.6: "Tap a tile for its 7 days in numbers."; since 2.7 see "New in 2.7"): and "From your Garmin watch · shown only, it changes no plan."
* **Between midnight and about 04:00** the curve can be empty (the day has only begun); sleep and HRV then still show the night before (`nightDay`).

### B.3 Empty states

* **No Garmin key** (`body-connect`): "Connect your Garmin key to see your body's numbers here." and a full-colour button "Open Garmin settings" that opens the Garmin settings page right there on the Body page (the same page as Settings → Garmin).
* **A key but no numbers yet** (`body-empty`): "No numbers from Garmin yet. Wear the watch, sync it in Garmin Connect, then pull down here."

### B.4 Where the numbers come from

* **The key** is the personal key saved in Settings → Garmin, the same key the morning numbers on Today use (one key, two places; nothing new is stored for the key).
* **The calls** are `GarminClient.body(day:)` in `App/Sources/GarminClient.swift`: six small reads, any one of which may fail without losing the rest: the day's Body Battery report (`/wellness-service/wellness/bodyBattery/reports/daily`, with its activity events for the workouts' costs), the day's workouts (`/activitylist-service/activities/search/activities`), the sleep range, the HRV night and the HRV range, and the daily summaries (resting pulse, stress). Read only; nothing is written to Garmin.
* **The model** is `BodyDay` in `Core/Sources/WorkoutCore/BodyDay.swift`: `day` ("2026-11-25"), `readAt`, and the optional parts `battery` (`points`, `workouts` with `id`, `name`, `type`, `start`, `end`, `drain`; `now`, `highest`, `lowest`), `sleep` (`lastNight` in hours, `nights`), `hrv` (`lastNight`, `rangeLow`, `rangeHigh`, `stillLearning`, `days`), `resting` (`today`, `normal`, `days`) and `stress` (`average`, `highest`, `days`). `DayValue` is a day with a value or nil. `GarminBody.build` puts the pieces together; it forgives: a missing piece is nil or an empty list, never 0, never NaN. `GarminBody.drain` is the Board's rule for a workout's cost: Garmin's own activity event within 10 minutes of the start, else the reading at the start minus the reading at the end. `GarminBody.shownDays` = 7; the pulse's own normal looks back the same fortnight as the morning's.
* **When:** read when the page opens, at most once in 30 minutes; pull down to read now.
* **Kept on the device:** the last reading is saved in `garmin-body.json` (`GarminBodyFile`: the `BodyDay` and the time of the last try), so the page shows at once. Numbers only; the key is not in it. Nothing leaves the device except the question to Garmin.
* **The Mac Board keeps running.** The page shows four of the AMS Garmin Board's instruments (Sleep, HRV, Resting pulse, Stress) and its Body Battery, in the app's own look; it does not replace it.

### B.5 Switches and identifiers

* **Identifiers (new):** `tab-body`, `side-body`, `body-page`, `body-hero`, `body-tile-sleep`, `body-tile-hrv`, `body-tile-resting`, `body-tile-stress`, `body-peek`, `body-peek-done`, `body-connect`, `body-empty`.
* **DEBUG switches (new):** `AMSWS_FAKE_GARMIN` also gives the Body page invented numbers (see 14.6); `AMSWS_TAB=body` opens the iPhone on Body; `AMSWS_SIDE=body` opens the wide layout on Body; `AMSWS_BODY_PEEK=sleep|hrv|resting|stress` opens the page with that tile's seven days standing open (for a picture).

### B.6 Signs added

* Raspberry = the Body page (heading, head card, tab). A heart with a pulse line = Body (the small plain heart on Log details still means "Apple Health holds numbers from your watch").
* A white bar over the Body Battery curve, with its words above it and a thin white line down from each end = a workout. (Lighter and pale keep their one meaning, still to do.)
* The white dot at the end of the curve = now; the rest of the day stays empty.
* A small grey dash "–" in a tile's row of bars = no reading that day.
* A bold green weekday letter under a tile's last bar = today (green is today everywhere).

### B.7 Behind the scenes

GitHub's test run (`.github/workflows/tests.yml`) gives up on a test machine that never starts after 20 minutes (before: 30).

### B.8 Version history

* 2.6 (82), 25 November 2026: the Body page; the key in Settings → Garmin feeds Today's morning line and Body; the test run's start-up limit 20 minutes.

### B.9 What 2.6 deliberately does not do

It does not change any plan (2.17: except that a Garmin strength activity can tick a planned strength session, outside this page), make any suggestion (sleep least of all), write anything to Garmin, or replace the Mac's AMS Garmin Board.

### B.10 Tests

Small data tests for `BodyDay` and `GarminBody` (the readers, the workouts' costs, nil never 0). One screen test finds the Body page by `body-page`, its head card by `body-hero` and the four tiles by their identifiers.

## New in 2.7 (83) — tap a workout on the Body page, yesterday's line

Version shown: 2.7 (83), 25 November 2026. The base is the released 2.6 (82). Two additions to the Body page. Where the 2.6 section says otherwise (a tap on a workout does nothing; the old foot line; today's curve alone), this section is the newer. The page is still shown only: a tap writes nothing and changes no plan.

### C.1 Tap a workout

* **Before (until 2.6):** the workouts on the curve only showed; a tap did nothing. **Now:** tap a workout and a page opens.
* **Tap area.** The workout's words, its bar, or anywhere in the column under them, at least **44 points** wide. Neighbouring workouts share the room: where two tap areas would overlap they are cut halfway between the two workouts.
* **Identifiers.** `body-workout-0`, `body-workout-1`, … on the tap areas, in time order.
* **What opens, in this order** (the first that matches wins):
  1. **A planned session.** The plan has a session of that sport on that day: that session's page opens, right there on the Body page (the same session page as from Today), with the back arrow at the top left leading back to Body. Two workouts of one sport and two sessions of that sport on the day: the first workout opens the first session, the second the second.
  2. **An extra.** Otherwise, an extra of that kind on that day (for example a Walk extra for a walk from the watch): that extra's page opens, the same plate as when an extra is tapped on Today.
  3. **A looser match.** Otherwise, a walk or hike opens that day's run session; a swim, ride or run, or a multisport recording, opens that day's Brick or Race session.
  4. **The facts plate.** Otherwise a small plate (`body-workout-plate`) with the workout's own facts from Garmin: its name as the title (example "Morning run"), then "Started 06:45 · Lasted 1h 00m · Body Battery −17" (or "no cost from Garmin" when Garmin gives none), one grey line "Not in your plan and not among your extras for this day.", and Done (`body-workout-done`) at the top right; on a Mac Escape closes it.
* **Same day only.** Only the same calendar day counts. A rest day never matches.
* **The sport** is taken from Garmin's own sport name: swim, bike, run, strength, rowing, mobility (yoga, pilates, stretching), walk (walk or hike). Anything else is "other" and goes to the facts plate.
* **Opens only.** The tap logs nothing, writes nothing and changes no plan.
* **The session's page** opened from Body looks as it does from Today (its own green); only the back arrow belongs to Body.
* **The rule** is `BodyTap.targets` in the core (a pure function): it follows the rule a session's page already uses to offer the day's watch workouts for its log form (same day, same sport, a walk may be the run), but stricter, because here a wrong match would open the wrong page.

### C.2 Yesterday's line

* **Before (until 2.6):** the card showed today's Body Battery only. **Now:** yesterday's Body Battery is drawn too, as a thin line across the whole 24 hours, behind today's curve, with no fill under it. Today's curve is unchanged: the thick white line with a soft fill; the white dot is now.
* **Label.** At the top right of the card stands a short piece of the same line and the word "yesterday" (`body-yesterday`).
* **Look.** A thin dark line, a deep plum, darker than the card (`Theme.bodyYesterday`, `0x4E0A2C` by day, `0x45082A` at night; 1.8 points). Martin picked it on 25 November 2026 from one picture with three looks; the other two were a thin white line and white dashes.
* **Why not pale and not dotted.** In this app pale already means "still to do" and dotted already means "an extra outside the plan", so yesterday's line is neither.
* **No readings.** A day without yesterday's readings (watch not worn, or the first day) shows no second line and no word "yesterday".
* **Read.** One more small read from Garmin: yesterday's curve. **Kept.** Yesterday's curve cannot change any more, so it is read once a day and then kept on the device. It counts as whole when its last reading lies in the last half hour before midnight; a shorter one (the watch had not sent the evening yet) is read again at the next reading. Today's own read is exactly as in 2.6; yesterday is asked for by itself. The rule "at most one read in half an hour, pull down to read now" is unchanged. The readings are cut to yesterday's own 24 hours. Still shown only; nothing is written to Garmin.

### C.3 The foot of the page

Before: "Tap a tile for its 7 days in numbers." Now: "Tap a workout or a tile for more." The second line is unchanged: "From your Garmin watch · shown only, it changes no plan."

### C.4 Identifiers (new)

`body-workout-0`, `body-workout-1`, … (tap areas, in time order); `body-yesterday` (the word on the card); `body-workout-plate` and `body-workout-done` (the facts plate's grey line and its Done button); `body-workout-row-0`, `-1`, `-2` (the plate's rows: Started, Lasted, Body Battery); `body-foot` (the foot line). `body-hero` now sits on the card's row of figures (it still speaks the whole card), so the tap areas inside the card can be found.

Picture switches (test builds only): `AMSWS_BODY_WORKOUT=0|1…` opens that workout as a tap would; `AMSWS_BODY_NO_YESTERDAY=1` leaves yesterday's readings out of the invented day. The invented day now has two workouts (a morning run, strength at noon) and a day before it.

### C.5 Signs added

* A white bar over the curve = one of today's workouts; tap it to open its session, its extra or its facts.
* A thin line behind today's curve with the word "yesterday" = yesterday's Body Battery, for comparison only; neither pale nor dotted (reasons in C.2).

### C.6 Version history

* 2.7 (83), 25 November 2026: tap a workout on the Body page; yesterday's line; the new foot line.

### C.7 Tests

`BodyTapTests` (data): the matching order (session, extra, looser match, facts plate), the same-day rule, and the shared tap room (areas cut halfway between neighbours). `BodyDayTests` (data): yesterday's readings are cut to yesterday's 24 hours. Also there: a curve that stops in the evening is not kept as whole, an older kept file without yesterday still reads, and the facts plate's rows. Screen test `testAWorkoutOnTheCurveOpensItsSessionOrItsFacts`: the word yesterday and the foot line are there, the run's tap area is at least a finger wide and high and opens the run's session with a way back, the strength workout opens its facts and Done closes them.

## New in 2.8 (84) — Body in more depth, reminders, away mode, race page, notes beside a log, Garmin on a done session, Claude on the week

Version shown: 2.8 (84), 25 November 2026. The base is the released 2.7 (83). Forty-one of the 50 suggestions the owner was shown on 25 November 2026 are built here, in thirteen lanes. Four of his picks (a Mac menu bar app, a Deck Mate key, a line in PARAGON, an app tour) come separately and are not in this release. Where an older section says otherwise (four Body tiles, no notices, no Settings rows for Reminders, Weather, Away, Favourite sessions or Race and kit, Claude only choosing among the rule book's menu), this section is the newer. Everything new is shown only or is written by a tap, and no new thing changes the plan by itself. All examples are invented.

Shared rules of the release. (a) **The shelf** (D.1) holds the new things that must follow the owner between devices. (b) Per-device things live in `UserDefaults` or `Application Support` and are listed in D.14. (c) New signs are listed in D.15 with every near-clash. (d) The text of the guide, What's new, the signs and this section were written from the thirteen lane reports and checked against the code; where the two differ the code is named.

### D.1 The shelf (`Core/Sources/WorkoutCore/Shelf.swift`, `App/Sources/ShelfStore.swift`, step `shelf(_:)` in `PlanCloud.swift`)

* **What it is.** One small synced file, kept apart from the plan, the diary and the pause. On the device: `Application Support/shelf.json`, saved atomically before it is shown. In iCloud: `<container>/Sync/shelf.json`, beside `plan.json`, `diary.json` and `pause.json`. Format 1.
* **Entries.** Per key one entry: `value` (JSON text, bytes kept exactly), `stamp` (whole milliseconds), `device` (`Device.id`), `removed`. Merge per key: newest stamp, then the larger device id, then the larger entry bytes, so every device picks the same one (commutative, associative, idempotent). A removal is a tombstone and is never pruned, so an offline device cannot bring a value back. Limits: 64 KB for a value (`set` returns false), 200 characters for a key; sensible: under 2 KB an entry and the file under about 500 KB.
* **Tolerance.** An entry this build cannot read is kept as it was; unknown fields on an entry or at the top are written back. A local file that cannot be read is moved to `shelf-unreadable-<date>.json`, the shelf starts empty and the app opens; if it cannot even be moved nothing is written and nothing travels. An unreadable iCloud file is parked in "From iCloud unreadable" before it is written over; conflict copies are read and joined and only joined copies are cleared (the same `CloudFiles.read/write` path as the diary).
* **Meeting.** Step "4b" of `PlanCloud.meet()`, after the plan, the diary and the pause, never before or instead of the plan. Triggered as the diary is: launch and front, the 30-second heartbeat, an iCloud folder change, going to the background, and every local change (`ShelfStore.onChange` → `cloud.localChanged()`; one line in `Store.init`). iCloud off: it stays on the device. The one-off "Before iCloud" copy now takes `shelf.json` too. The shelf is in neither the safety copies nor Go back to Excel. DEBUG `AMSWS_RESET` empties it, and RESET/UI tests stay off iCloud (unless `AMSWS_FAKE_CLOUD`).
* **API for screens.** `ShelfStore.shared.value(T.self, for:)`, `set(_:for:) -> Bool`, `remove(for:)`, `has(_:)`, `keys(prefix:)`, `@Published revision`. Values are any `Codable`; dates as whole milliseconds; new fields need defaults.
* **Keys in use.**

| Key | Value | Written by |
|---|---|---|
| `favourites` | one ordered list, at most 40 templates | Favourite sessions |
| `away` | `{from, until, has:[pool, bike, gym, openwater]}` (removed when switched off) | Away |
| `session/<Workout.key>/brick`, `/stomach`, `/niggle`, `/openwater` | one small struct each | the log form's Save (the done page writes the niggle directly) |
| `gear/<uuid>` | one shoe or bike each | Shoes and bikes |
| `race/<race day, e.g. 2027-07-11>/pacing`, `/fuel`, `/checklist` | one entry each; the checklist holds items and ticks together | Race page |

* **Safety (r28-safety).** A shelf file that cannot be READ (for example on a locked device) blocks writing and is read again before the next use; only a file that cannot be understood is moved aside. Every refused `set` (at the eight call sites) shows a `Not saved` alert, even over a sheet (`ShelfStore`); the Away page stays open when its change is refused. Key sizes are tested (40 favourites at maximum length about 30 KB; a 141-item checklist under 32 KB).
* **Known risks.** Per key, the newest wins: two offline edits of the same key lose one. A fast clock wins. Tombstones are never pruned. A session moved by a changed key orphans its notes. No in-app way yet to put back a parked shelf file. Real two-device iCloud behaviour was not tried.
* **Design differences from the first design note** (`round-28/shelf-design.md`, the code wins): `away.has` holds four values (the note said three); the favourites list holds 40 (the note said 30); the race key is the race's day; the checklist is one entry with items and ticks (the note said a set of ticked ids); the favourites and race keys follow the code as listed above.
* **Tests.** `ShelfTests` (10): set/get/remove round trip; too-large and bad keys refused; stamp never goes backward with the clock set back; merge is commutative, associative and idempotent; a clock tie with the same device still agrees; a removal is not brought back by an older copy; unknown entries and fields survive byte for byte; a file that is not a shelf fails as a whole; a join with nothing in iCloud writes up and never empties; random interleavings of three devices end equal (300-round soak with clock skew).

### D.2 Body (`BodyView.swift`, `BodyMore.swift`, `BodyPage.swift`, `BodyDay.swift`, `GarminClient.swift`, `GarminReader.swift`)

Order of the page, top to bottom: heading; calm line (`body-calm-line`); the top card (`body-hero`, with `body-charge` and `body-yesterday` and the workout areas as in C); Body Battery · last 7 days (`body-week`); the range switch (`body-range`, `body-range-7`, `body-range-4w`, `body-range-12w`, `body-range-note`); six tiles (`body-tile-<instrument>`); Share (`body-share`, `body-share-note`); the foot (`body-foot`). Still shown only.

* **Week card.** Heading `BODY BATTERY · LAST 7 DAYS` in Body's colour; seven columns (`body-week-day-0…6`, oldest left); each a mini curve of that day over 24 hours (0 to 100, thinned to at most 48 readings, the last always kept), the weekday letter (today bold and in the green of today), the highest, then the lowest as whole points; a day without readings has `–`. A white dot on today's curve is now. The line "Under each day: the highest, then the lowest." The card is there when at least one day has readings. Garmin: the daily Body Battery report with start = 6 days ago and end = today answers a list of days; each reading (`bodyBatteryValuesArray` pairs of time and value, 0 to 100) is filed under the calendar day of its own time, whichever entry it came in, duplicates by time dropped; today's curve is the one already read. A held week is kept while it is exactly the seven days ending today and one of the six earlier days has readings.
* **Night's charge.** `BodyPage.charge`: the rise from the night's lowest reading (readings from 18:00 the evening before until midnight, from yesterday's curve; or only since midnight when that evening is not there) to the highest reading of the morning before 11:00 that is later than that low. A rise below 1 gives nothing. Words: `Charged +44 overnight`. On the top card beside the number.
* **Calm line.** `BodyPage.calmLine`: counts HRV against Garmin's range (below or above it), resting pulse against `resting.normal`, and Body Battery on waking against the morning's normal (the last two weeks); inside means less than the larger of 1 and 4 percent of the normal away (`BodyPage.within`, the morning line's rule). Only measures with a normal count; none gives no line. Words: `3 of 3 in your normal range`, with ` · HRV below it` (or above; `resting pulse below it`; `Body Battery on waking above it`) for what is outside. No colour, no advice, no suggestion.
* **Normal band.** HRV: Garmin's range as a band behind the bars; resting pulse: 0.96 to 1.04 of the normal. A grey outlined rounded box (stroke 1 pt at 45 percent) with the word `normal` at its left; the bar scale takes the band in (`BodyPage.bars(_:band:)`). Sleep, Stress, Steps and Intensity minutes have none.
* **Range.** `BodyPage.Span`: `7` ("7 days"), `4w` ("4 weeks"), `12w` ("12 weeks"). The longer ones turn every tile into weekly averages, oldest first, the last being this week (`BodyPage.weekly`): a week counts only its days with a reading, never a missing day as 0; a week with none has no value (a dash); each bar is named by its Monday, shown as its day of the month (twelve bars name every third). Today's figure stays today's; its grey line gives the span's average (`spanAverage`). The note "Each bar is one week's average, named by its Monday's date." The page of a tile's numbers has one row for each week and the same note; Intensity adds "A vigorous minute counts twice, as Garmin counts it." (`peekNote`).
* **Days kept** (`BodyHistory`, a file on the device): value per day for sleep, hrv, resting, stress, steps and intensity, plus when each longer view was last tried; nothing older than the span is kept. A longer view asks Garmin only from the first day of its oldest week that has no reading in any of the four older instruments (a day with any reading is held), at most once in 30 minutes for each view (`readHistoryIfDue`); an older kept file without the new fields still reads.
* **Tiles.** Steps: figure = today's steps grouped with a comma (`8,400`), unit `steps`, grey line `7-day average …`. Intensity minutes: figure = this week's total (Monday to today), unit `of <weekly goal>` when Garmin gives a goal, else `this week`, grey line `moderate <n> · vigorous <n>` (this week's minutes, Monday to today); the seven slim bars are the last seven days, so before Sunday they can add up to more than the figure; a day's value = moderate + 2 × vigorous (Garmin's way). A day with no steps at all is a day without the watch and is left out; a week of zeros gives short bars, not dashes. Breathing rate and blood oxygen are not built.
* **Share.** A capsule in Body's fill with the share mark and `Share`; renders `BodyShareCard` in the look on screen (day or night) through the share sheet (`SharedPicture`, `ShareSheet`); the line below reads "The picture shows your Garmin numbers of today."
* **Garmin calls and guessed shapes.** `/wellness-service/wellness/bodyBattery/reports/daily` for the week (list of days; readings filed by their own time: guessed); `/usersummary-service/v2/dailysummaries` for `movement.steps.{value,goal}` and `intensityMinutes.{moderate,vigorous,goal}` (the shape the Mac's Board code reads); sleep, HRV and the rest in chunks of 31 days for the longer views. None was called against the real service before the release.
* **Picture switches** (DEBUG): `AMSWS_BODY_RANGE=7|4w|12w`, `AMSWS_BODY_PEEK=<instrument>` (now also `steps`, `intensity`), plus 2.7's `AMSWS_BODY_WORKOUT`, `AMSWS_BODY_NO_YESTERDAY`.
* **Signs added.** Grey outlined box with `normal`; raspberry-filled word of the range switch; week bars named by their Monday (the last bold and green: this week); a dot on today's mini curve (now).
* **Tests.** `BodyMoreTests` (8): the night's charge from the evening before to the morning's high; the calm line states where the numbers sit and nothing more; weekly averages count only days with readings; the longer views keep today's figure and say their average; the normal band is inside the bars' scale; steps and intensity tiles and their parsing; the Body Battery week files each reading under its own day; the days kept decode from an old file and ask only for what is missing. Screen: `BodyUITests` (extended).

### D.3 Today (`TodayView.swift`, `TodayWeather.swift`, `WeekSoFarStrip.swift`, `ReturnLadderCard.swift`, `TodayWeatherRules.swift`, `WeekSoFar.swift`, `ReturnLadder.swift`, `Daylight.swift`)

Order of Today now (new things in bold): header; **away line** (`AwayTodayLine`); morning line and question; suggestion area; the week card; today's sessions, each followed by **the weather line**; directly under the session cards **Sunday card** (`SundayCardArea`), **The way back** (`ReturnLadderCard`) and **Your week with Claude** (`ClaudeReviewCard`) (moved there after the screen walks, so today's session stays near the top); extras and the rest as before; **Week so far** before Tomorrow; Tomorrow; Not well?.

* **Weather and daylight (picks 13, 14).** One grey line under today's outdoor session: `11° · feels 7° · breezy 5 m/s · rain likely 15–16 · Light until 16:12`; before sunrise `Light from 08:05`; after sunset the daylight part goes; the line breaks into two lines (no dot at the start of the second) when it does not fit one row. Outdoor = run, bike, brick, race, open-water swim, hike or walk; not a pool swim, strength, mobility, rest, nor anything with indoor, turbo or treadmill in its words. The hours = the plan's start time when a column named Time, Start or Uhrzeit holds one (and the plan's duration after it), else the daylight hours. Source: Open-Meteo (the same service as AMS Packing, no key), coordinates rounded to 0.1 degree, answer cached one hour, wind in m/s, °C. Location: when-in-use, reduced accuracy; the question is asked only when Today first shows an outdoor session with the switch on; `NSLocationWhenInUseUsageDescription` in `project.yml`. No permission or no network: the line is absent. Daylight is computed for the phone's time zone (`Daylight`, tested at two known places). Settings → Weather → "Weather and daylight on Today" (`settings-weather-switch`), on by default, per device (`UserDefaults`). Identifiers `today-weather`, `today-daylight`. Switch `AMSWS_FAKE_WEATHER=1`.
* **Week so far (pick 15).** Card `WEEK SO FAR` above Tomorrow (`week-so-far`, `week-so-far-<sport>`): per sport its mark and name, `1h 20m of 2h 30m` beside it, one slim bar (done = the sport's full colour, rest = `Theme.stillToDo`). The numbers are `PlanOverview.bySport` (as the Plan page) plus the extras that count as training as done only, and only for a sport the plan has that week.
* **The way back (pick 43).** `RuleBook.ladderStep` asked day by day gives the real steps: Rest, Two easy days, Week 1 back (half, all easy), Week 2 back (three quarters), Back on your plan; after a cold: easy and shorter, then the weeks (only if out seven days or more). The current step is a filled green stair, a step behind has a tick, a step ahead is pale. The words are the rule book's own sentences (the rule book has no minutes). While still ill the stairs ahead show lengths, not dates. Shown on Today while the grey ladder line shows and in the week after (`return-ladder`, `return-step-<n>`), and on the I'm ill page under its content. Switch `AMSWS_LADDER=1` (step 2).
  * **2.43 (123), 11 Dec 2026, redesign (his asks: more visible at night, "I don't understand what it is saying", how being ill influences today's plan).** Before: stairs shifted right, steps ahead pale and see-through, the rule book's sentences, white text on bright green at night. Now: a thin green rim round the card; first line `ReturnLadder.intro` ("After an illness you come back in N steps, so you don't fall ill again. You are on step X of N."); a bold line `ReturnLadder.todayLine` (rest: no training, also not the sessions shown, the plan is left as it is while resting; later steps: the app offers a card that makes the coming days lighter, the plan changes only when Take it is tapped on that card; back: train as your plan says); steps numbered 1 to N in a straight list, dates on the right ("now, since <date>" while resting with no end known); done = green circle with tick, now = filled green row with the number (dark ink at night, white by day), still to come = number in a green ring at full strength. Plain words per step from `ReturnLadder.plain` (Rest, Two easy days, Cold, Week 1 back, Week 2 back, Back on your plan). While resting Today also shows a small line: "Felt well again? Tap the Unwell face above, then I'm ill, and set Symptom-free since. The next steps then get their dates." Core functions `ReturnLadder.plain`, `.intro`, `.todayLine`; data test `WayBack243Tests`. The card's rules (which step, when shown) are unchanged; so are the identifiers.
* **Tests.** `TodayRound28Tests` (4): sunrise and sunset at two known places; weather words and which sessions are outdoor; the week so far per sport; the return stairs are the rule book's steps. Screen: `TodayRound28UITests` (compiled; assumes the fixture's 2026-09-16 has an outdoor session).

### D.4 Reminders (`Core/…/Reminders.swift`, `App/Sources/Reminders.swift`, `RemindersSettingsView.swift`)

* **Scheduling rule.** Local notifications only. Worked out on the device from the plan (`Reminders.schedule`: sessions, the clock, the switches), laid with `UNUserNotificationCenter` (notice identifiers start with `Reminders.idPrefix`; the test notice is `reminder-test-now`), laid again 1.5 seconds after any change of the plan or a pause and whenever the app comes to the front. Old pending notices with the prefix are removed first. While a pause or an illness is on (`PauseShare.stopOn` / `illOn`) nothing is scheduled at all. A time already past is skipped.
* **Evening reminder** (pick 11; default off, 20:00). Title `Training`, body `Tomorrow: Run · 45 min easy`, `Tomorrow: Swim 40 min · Strength 30 min` or `Tomorrow: rest day`. Seven evenings ahead. Lengths under an hour read `45 min`, longer use `formatDuration`. A tap opens Today.
* **Sunday card** (pick 16; default off, 18:00, its own switch). Notice `Next week: 7 sessions · 8h 40m`. A card on Today directly under today's session cards (`sunday-card`) from that time until Monday 08:00: blue head (`Theme.plan`) `NEXT WEEK`, the count, the total, the phase's name, the pill `E · easy week` or `T · test week`; rows weekday, sport badge, title, length; a small `Close` (`sunday-card-close`) puts it away until next Sunday (`reminders.closedCardWeek`). It shows only while the Sunday switch is on.
* **Missed session** (pick 42; default off, 08:00). `Yesterday's Run was not logged.` Category `reminder-missed-move` (with `Move to today`) or `reminder-missed`; actions `reminder-skip` (`Skip it`, `Store.markMissed`), `reminder-move` (`Move to today`, `Store.move`; left out when the plan cannot change or `SuggestionKeeper.note(forMoving:)` has an objection, the app's only existing rule-book check, a grey note that never blocks in the app itself), `reminder-done` (`It is done`: opens the session with its log form). Up to three sessions each morning, one notice each; only yesterday is asked. All three actions are iOS foreground actions: the app opens first; if the plan is not loaded within about eight seconds, or the session was logged or marked meanwhile, or the move is no longer allowed, the app opens on that session instead. The `amsworkoutsync://session/…` link opens a session on the phone layout only (a tap on the wide layout opens the app; Skip and Move still work).
* **Settings → Reminders** (`settings-reminders`, row `settings-reminders-row`, above the Calendar heading): a head card in Settings' slate, three switches with a time each (`reminder-evening-switch`/`-time`, `reminder-sunday-switch`/`-time`, `reminder-missed-switch`/`-time`), a plain line for what each sends, `Send a test now` (`reminder-test`, full green), `reminders-refused` (a calm line) with `Open iOS settings` (`reminders-open-settings`) when iOS refused, Cancel/Save (`reminders-cancel`, `reminders-save`; Escape is Cancel). The iOS permission is asked when the first switch is turned on (and by the test button if never asked). The row's line: `On — evening, Sunday, missed session` or `Off — evening, Sunday, missed session` when all three are off. The Weather section (D.3) stands directly under Reminders.
* **Per device.** `ReminderSettingsStore` in `UserDefaults`: `reminders.settings`, `reminders.closedCardWeek`.
* **Picture switches.** `AMSWS_REMINDERS_PAGE=1` (or `=denied`), `AMSWS_SUNDAY_CARD=1` (next week on Today, ignoring the switch).
* **Tests.** `RemindersTests` (5): tomorrow's line for one session, two and rest; the evening schedule skips a past time and fills a week; the Sunday total and card; the missed question with and without Move; silence while paused. Screen: `RemindersUITests` (2, compiled).
* **Not proven.** A real notice, the buttons, a cold-start opening of a session.

### D.5 Plan tools (`SessionSearch.swift`, `PlanPrint.swift`, `PoolCard.swift`, `SessionPurposeLine.swift`; core `SessionSearch`, `SwimSet`, `SessionPurpose`)

* **Search (21).** The Sessions page (iPhone tab Sessions, side row Sessions): field `Search sessions` (`session-search`) under the heading, `Clear` (`search-clear`). Core `SessionSearch`: fold (case and accents), every word must match, date words (weekday, month, year, day, `yyyy-mm-dd`). Groups `To come`, `Done` and `Missed` (only when one matches), newest first; rows are `SessionCard` or `ExtraCard` (`search-result-<n>`) with a grey line: `Notes: …calf…` or `Found in the title and date` (extras also begin with their date). Empty: `Nothing found for 'xyz'.` (`search-empty`). The four filters are hidden while searching. Command-F focuses the field (`KeyCommands`). Free text searched: notes and a long "Done" cell. Switch `AMSWS_SEARCH=<word>` (with `AMSWS_TAB=plan` on the phone, `AMSWS_SIDE=sessions` wide).
* **Print (22).** The Sessions page has its heading alone and under it one row of small word buttons: `Print` (`plan-print`), `+ Session` and `Ask about your plan`; `Print` is also in the wide Plan page's button row. Sheet `print-sheet` "Print the plan": `print-choice-this-week|next-week|this-month`, `print-preview` (A4), `print-cancel` (Escape), `print-save` (`Save as PDF`, share sheet), `print-do` (`Print`, the main button, the system print panel). Week landscape with a column for each day; month portrait calendar grid; black on white; each session a small sport-coloured bar plus the sport word in capitals, its length and zone words; week or month total and each sport's total. Fixed point sizes (paper). Sessions only: no extras, no done marks. Switch `AMSWS_PRINT=week|month|next`.
* **Pool card (24).** Swim session page, button `Pool card` (`pool-card-open`). Full screen `pool-card`: `Whole set 1,500 m` (`pool-total`), a row for each step (`pool-row-<n>`, e.g. `4 × 100 m · rest 20 s · Z3`, section heading above), the current row filled in swim blue, large `Back` and `Next` (`pool-back`, `pool-next`), `Done` (`pool-done`); `isIdleTimerDisabled` on while open. Text styles only (`.largeTitle`, `.title`). Core `SwimSet`: tolerant parser (`4x100`, `4 × 100m`, `200 easy`, `rest 20s`, `Z3`, joined by `+`, `then`, commas or new lines; headings Warm-up, Main set, Cool-down, Technique); what it cannot read (for example `1.5 km`) stays as a row of its own, unchanged; steps from the sections, from the title when the sections hold no distance. Switch `AMSWS_POOL_CARD=1`.
* **Why (41).** Grey footnote `Why: …` under the title of every non-rest session page (`session-why`) and on today's card (`showsWhy`). Core `SessionPurpose`: 21 kinds, reusing `RuleBook.labels`, `zones` and `sessionClass`; adds the sport, the length against the sport's median, the phase and the easy-week tag; an unknown kind has no line. The sentences are fixed text.
* **Tests.** `PlanToolsTests` (3): search matches every word anywhere, ignoring case and accents; the swim set reads the usual ways; every purpose has its own plain line. Screen: `PlanToolsUITests` (4, compiled).
* **Not proven.** The real PDF and the print panel; the purpose wording on the real plan.

### D.6 Away and No-gym version (`AwayViews.swift`, `NoGymViews.swift`, core `Away.swift`, `NoGymCircuit.swift`, `Suggestions.swift`)

* **Page.** Settings → Your plan → `Away` (`settings-away-row`: `Off - for a trip: say what you will have there` or `Until Wed 6 Jan - sessions you cannot do there are marked`); a small word button `Away` (`suggest-away`) at the top of Settings → Suggestions. Page `settings-away`: slate head card (`AWAY`, `Away until Wed 6 Jan` or `Not away`, `no pool, no gym`), switch `I am away` (`away-switch`), `From` (`away-from`), `Until` (`away-until`, the last day away), `WHAT I HAVE THERE`: switches Pool, Bike (or turbo), Gym, Open water (`away-has-pool|bike|gym|openwater`); switches and not ticks, because the tick means done. Cancel/Save (`away-cancel`, `away-save`; Escape is Cancel). Switch off and Save removes the `away` key. Follows the owner between devices (shelf key `away`).
* **Chip.** A grey `Pill` of words only (`away-chip`): `No pool while away`, `No bike while away`, `No gym while away`, and `No open water while away` for a swim whose words say open water. On `SessionCard` (everywhere it is used) and on the session page; only on open sessions inside the period. The chip reads the title and the description; the rule book only the title.
* **Today line.** One grey line under the heading (`away-today-line`): `Away until Wed 6 Jan · no pool, no gym`; a tap opens the page; only while today is inside the period.
* **Rule-book trigger `.away` (code AW)**, exact words of the lane report: "Rule: trigger AW "away: the session cannot be done as planned" (after S5 and the came-in-breaking card, before T3). Looks at the first open, non-protected, non-strength session of today and the next 2 days that lies inside the period and needs something he lacks (swim: no pool and no open water; bike/brick: no bike). Menu in this order, only M2/M5/M1: (1) swap with a LATER EASY session of the same plan week (not Friday, not key) that he CAN do there, no longer and no harder (zone top) than the planned one: the planned session then keeps the easy session's day if he can do it there (or is back), otherwise it is dropped in the same choice; (2) move to the first day after he is back, same plan week, never a Friday; (3) rest (never for a key session). Nothing added, nothing longer/harder; every limit L1-L13 judges each choice, so an EASY WEEK gives chip but no card (easy-week sessions may not go/move); week caps, "missed sessions are not made up" and calm rules (one card a day, two a week, none open) all apply. After any answer for a session it is not asked about again. Strength without a gym never gets a card: chip + "No-gym version" (which changes nothing; the rule book cannot show a card with no change)."
* **Card words.** `Mon swim: no pool while away -> easy run 40 min (swim moves to Thu)`; `… -> easy run 40 min instead`; `… -> Thu, after you are back`; `… -> rest`. Why: `Why: you are away until 16 Jan without a pool; an easy run keeps the day aerobic.` (move: `…; it waits until you are back.`; rest: `…; missed sessions are not made up.`). The arrows are the app's own arrows in the card text. Input: `input.away` is part of the check key of `Suggestions.swift`.
* **No-gym version (20).** Strength session page: word button `No-gym version` (`nogym-open`), always; filled with `First choice while away without a gym` (`nogym-first-choice`) while away without a gym. Sheet `nogym-card`: head card in the strength colour (`NO-GYM VERSION`, N rounds, 8 moves, about X min planned), a warm-up line, 8 moves (6 when planned time is 25 minutes or less) with reps or seconds, `N rounds · 60 seconds rest between rounds`, a cool-down line, a calm note, `Done` (`nogym-done`). Text only; changes nothing. `NoGymCircuit.build(plannedMinutes:)` picks the number of rounds (1 to 8) that lands nearest the planned length.
* **Compatibility (changed after the safety review).** Away cards are written in `suggestions.json` under a separate key `later`, with their place in the list; builds without the trigger skip that key and read the rest, and this build puts every card back in its place (`SuggestionKeep`; tested with the old trigger list). The file lives on the iPhone only. Claude's menu prompt uses the generic text for this trigger and was not tried with the real service.
* **Switches.** `AMSWS_AWAY_PAGE=1`, `AMSWS_AWAY=nopool` (an invented period from yesterday to +5 days with only a bike; never stored), `AMSWS_NOGYM=1`.
* **Tests.** `AwayTests` (9): a swim without a pool swaps with the easy run; a swap with a drop when the swim would still be away; a swim he can do gives no card; a bike without a bike, and the easy week; strength without a gym gets no card; no card after he is back or before he leaves; away never adds or makes harder (and Keep my plan); today's line and the period's edges; the no-gym circuit at three lengths lands within five minutes. `swift test --filter "RuleBook|Away|Suggestion|Claude|Shelf"`: 120 tests, 0 failures. Screen: `AwayUITests` (3, compiled).

### D.7 Favourites and repeating (`Favourites.swift`, `FavouritesSettingsView.swift`, `RepeatSession.swift`, core `Favourites.swift`, `RepeatRule.swift`)

* **Favourites (18).** Session page, under the title: `Save as favourite` (`favourite-save`), then `In your favourites` (blue words, same id). A template holds sport, title, purpose text, length and zone; no day, nothing logged. Full (40): the red line `Your favourites are full (40). Remove one in Settings first.` Core: `isFavourite` = same sport and normalised title; add, rename, remove, move; text clipped small. New session page, top: `Your favourites` (`favourites-block`), tiles `favourite-tile-<n>` (mark, title, length); a tap fills sport, title, length, zone and purpose; the day and Key session stay; a caption says everything can still be changed. Settings → Your plan → `Favourite sessions` (`settings-favourites`): blue head card (`favourites-head`, `favourites-empty`), rows `favourite-row-<n>` with handle `favourite-handle-<n>` (three drawn lines, explained in words under the list), `Rename` (`favourite-rename-<n>`; a Cancel/Save alert) and `Remove` (`favourite-remove-<n>`; `Remove this favourite?`; on an iPhone the question shows the red action only and a tap beside it keeps things as they are), `Done` (Escape). Drag: own handle and `DragGesture`, no `onMove` (the same on iPhone, iPad and Mac); VoiceOver `Move up` and `Move down`. Shelf key `favourites`.
* **Repeat (19).** New session page: row `Repeat` (`repeat-row`): `Does not repeat` / `Every week until` with a date (`repeat-until`; default eight weeks, never past the plan's last day, not before next week). Below: `7 sessions: Thu 3 Dec, …` (`repeat-list`), left-out lines (`repeat-left-out`) `Thu 24 Dec left out — that day already has a Bike session with this title` / `— it is in race week` / `— it is outside your plan`, and the rule book's grey line if any (`repeat-note`, from `SuggestionKeeper.note(forChanging:)`, for the first six repeats, never blocking). Race week = a week whose tag says race week. Save adds the session and its repeats in one `store.addSessions` call with the reason `Repeated every week: <title> (N sessions) #<batch>`. An existing session: `Repeat…` (`session-repeat`) opens a small page (Cancel; full-colour `Add N sessions`, `repeat-add`).
* **Changes to the plan.** The sessions of one repeat show as one entry (`N sessions: title`, their days), `change-repeat-<n>`, with one Undo (`N sessions are taken out of the plan again`), which undoes each session that can still be undone and skips sessions logged, marked missed or waiting to be written since (the dialog says they stay). `Save` and `Add N` ignore a second tap; a repeat is one `addSessions` call (all or none). Thursday rides stay one entry each.
* **Switches.** `AMSWS_FAVOURITES_PAGE`, `AMSWS_ADD_WITH_FAVOURITES`, `AMSWS_REPEAT`.
* **Tests.** `FavouritesRepeatTests` (7): the list's rules; it stops at forty; a template holds no day; a repeat skips race week, the same session and the end; it skips a day that holds the same sport and title; it never goes past the plan; one batch mark runs through the reason line. Screen: `FavouritesUITests` (3, compiled).
* **Not proven.** A drag on a real screen (iPhone or Mac); auto-scroll while dragging a long list; the Settings row's count may not refresh until the page redraws.

### D.8 Notes beside a log (`LogExtras.swift`, `FuelNotes.swift`, `NigglesCard.swift`, `LogExtrasDebug.swift`, core `LogExtras.swift`)

Four extras (`LogSave.step`: the notes are kept first; if they cannot be kept nothing is logged and a `Not saved` alert says so; notes alone never call `store.log`; a second tap on Save does nothing), kept on the shelf (`session/<Workout.key>/brick|stomach|niggle|openwater`), written when the log is saved and removed again when cleared. The plan, the log's own fields and the way a session is saved are untouched; an extras-only save is allowed. The log form has a heading `Notes beside the log` (`LogExtrasSection`); a done session's page has `Your notes on this session` with tiles, a `Niggle?` or `Change niggle` button and a `Change notes` sheet (`Notes on this session`, Cancel/Save) writing the others.

* **Brick log (23).** Brick sessions only. Boxes `Bike time` (`brick-bike`, hint 1:10), `Change-over` (`brick-change`, 1:30), `Run time` (`brick-run`, 40). Bike and run as `parseDuration` reads them; the change-over as minutes:seconds (`parseMinutesSeconds`: `1:30`, `2`, `45s`). When all three are there and the sum differs from the length box, an outlined button (`brick-use-sum`) offers to use the sum as the length.
* **Stomach OK? (29).** Sessions of 90 minutes or longer (planned, or the logged length). Words `Fine`, `So-so`, `Upset` (`stomach-fine|soso|upset`; one more tap takes the answer away), a line `What did you eat and drink?` (`stomach-line`), and `Fuel notes` (`fuel-notes-open`): every answer, newest first, under a head card `12 long sessions · 9 fine · 2 so-so · 1 upset`.
* **Niggle (30).** Places Neck, Shoulder, Back, Hip, Thigh, Knee, Shin, Calf, Achilles, Foot, Other; a side (left, right, both) for the places where one makes sense (not Neck, Back, Other); a line. `Niggle?` page: Cancel, Save, Remove; the line "A note for yourself. Nothing here is advice or a diagnosis."; an error `Pick where it is first.`. Done line `Niggle: left calf — tight after the hills`. **Progress** gets a card `NIGGLES` (`NigglesCard`, at the end of the counts, purple head): `N noted on M places`, each place with how often and since when (`Left calf · 3 times since Mon 2 Nov`, left and right apart, most often first), every note by date, `… earlier ones are kept.`, and the grey line `If something hurts, the Stop sign page is under Not well?` (since 2.53: `If something hurts, the doctor list is under Not well, the button beside the title on Today.`). The suggestion called it "shows on the timeline"; the card on Progress is what was built.
* **Open-water notes (31).** Swim sessions only: switch `Open water`, `Wetsuit` Yes/No (`openwater-wetsuit`, `openwater-wetsuit-no`), `Water temperature` (°C), a line `Sighting and conditions`.
* **Chosen word.** A chosen word is a filled blue button (`ChoiceWord`, `Theme.plan`), with no tick; answers are uncoloured.
* **Tests.** `LogExtrasTests` (4): the brick sum only when all three are there; the stomach tally and tolerant decoding; niggle counting and words; open water and keys. Screen: `LogExtrasUITests` (compiled). Switch `AMSWS_DONE_EXTRAS`.

### D.9 From your watch on a done session (`GarminActivityReader.swift`, `DoneSessionGarmin.swift`, `GarminClient.swift`, core `GarminActivity.swift`)

Placed on a done session's page after "What you did" and the notes, before the photographs (one line in `SessionView`). Shown only; nothing is written to the plan or Garmin.

* **From your watch (26)** `watch-section`: the route as a line in the sport's colour (`watch-route`; hidden for indoor, pool or no track) and the pulse curve `Average 138 · Highest 156 beats` (`watch-pulse`).
* **Laps (27)** `watch-laps`: columns Lap, Distance, Time, Pulse, plus `km/h` (Garmin's own average speed) and `Watts` only when Garmin gives them; no pace is worked out. The first 12, then `Show all 27 laps` (`watch-laps-all`).
* **Last time (28)** `last-time-card`: `Last time · Wed 16 Sep`; Length, Distance, Average pulse and How hard, each as `now ← last time`; header `This session ← last time`. The same kind = same sport and same title, ignoring case, punctuation and spacing. Shown without a Garmin key (the plan only).
* **Time in zones (35)** on Progress, in the fitness group (`ZonesWeekCard`, `zones-card`): `Time in zones · this week`; Z1 to Z5 with the minutes beside the name (`zones-bar-1…5`), `· last week …` in words, five slim bars in Progress' purple; a grey plan line (`zones-plan-line`), `The plan asks for mostly Z1–Z2 this week`, only when this week's sessions name zones (`GarminZoneWeeks.planLine`: each planned session spreads its length over the zones its intensity names; the zones that together hold at least 60 percent of the planned time, taken from the heaviest down, give the range).
* **Garmin calls** (`GarminClient`): `/activitylist-service/activities/search/activities` (`startDate`, `endDate`, `limit=99`, `start=0`; the list, with `hrTimeInZone_1…5` read as pulse-zone seconds), `/download-service/files/activity/<id>` (the recorded file: route, pulse, laps) and, when the file holds no laps, `/activity-service/activity/<id>` (Garmin's own split list). All shapes are guessed; nothing was called against the real service; a missing piece does not show. Answers are kept per device in `Application Support/garmin-activities`; `GarminReader.keyChanged` forgets them.
* **Switches.** `AMSWS_FAKE_GARMIN` (with `AMSWS_SESSION=<key>` or `AMSWS_HURTS=1` on a done session), `AMSWS_ZONES_CARD=1` with `AMSWS_TAB=progress`.
* **Tests.** `GarminActivityTests` (6): two runs on one day are not mixed up and a swim is never a run; the list is read forgivingly; laps from the detail answer keep only Garmin's own numbers; the recorded file gives route, pulse and laps; the same kind and the last-time card; time in zones this week against last and the plan's words. Screen: `GarminActivityUITests`.

### D.10 Progress (`ProgressLook.swift`, `MonthReview.swift`, `PersonalBests.swift`, `TestHistory.swift`, `SteadyWeeks.swift`, `MonthReport.swift`; core `ProgressReviews.swift`)

One hook line (`ProgressRound28()`) puts the new cards under the cards that were there before (after the screen walks), in this order: Month in review, Steady weeks, Your bests, Tests; on a wide window side by side (`ProgTileGrid`, equal rows, 2 to 4 across by width). Nothing new is stored; morning answers already travel by the diary, tests by the plan. Local look: `ProgressLook.fill` (`0x7C3AED` by day, `0x6D28D9` at night, white words) and `.tile` (a light purple tint), the hue of `Theme.progress`.

* **Month in review (32).** `month-review`: purple head `MONTH IN REVIEW` / `November 2026` (`month-review-title`); tiles `HOURS` (done, `done of 16h 40m planned`, `month-hours`), `SESSIONS` (`month-sessions`), `PLAN FOLLOWED` (`PlanOverview.followed`, `7 of 8 sessions, as on the Plan page`, `month-followed`), `LONGEST SESSION` (`month-longest`); `HOURS PER SPORT` (`month-sports`; `2h 30m of 3h 00m` with a slim bar); `HOW YOU FELT` (`month-felt`; `Bad 0 Tired 1 OK 0 Good 2 Great 0`, or `No morning answers this month`); closing line (`month-closing`) `7 of 8 sessions done, 14h 20m of 16h 40m planned. Longest: Bike, Wed 9 Sep, 2h 30m.` Shown for the month before today (from the 1st); `Earlier months` (`month-review-earlier`, `month-review-earlier-<yyyy-mm>`) lists every finished month back to the plan's first. Extras are not in the hours.
* **Your bests (33).** `bests-card`: `LONGEST RIDE`/`RUN`/`SWIM` (`best-ride|run|swim`: time, the distance beside it when logged, the date; a grey `Farthest: …` only if another session went farther; a tap opens the session), `BIGGEST WEEK` (`best-week`; `Week of …`), `LONGEST ROW OF WEEKS` (`best-row`; `Ending the week of …`). Logged, not-missed plan sessions only; extras are not counted.
* **Tests (34).** `tests-card`, heading `Tests`; one tile each, `test-series-pulse|power|swim` (named Threshold pulse, Bike power (FTP) and Swim pace, shown in capitals; the unit beside the figure is bpm, W and "per 100 m"): the newest value big beside the name, a grey line (`Steady since Test 1`, `Was 200 at Test 1`, `First value, Test 1`), large purple dots, a faint line, the test's first day under each dot (`14 Sep`); equal values at the same height; the swim chart higher = more seconds (slower), no judging. Shown whenever at least one test has a number (`TestHistory.series`: a tile only for a measure with at least one value; no values at all, no card), whether the plan lives in the app or not.
* **Steady weeks (36).** `steady-weeks`: `WEEKS IN A ROW WITH THE PLAN FOLLOWED`, the count big with `weeks`, twelve squares (`steady-square-1…12`, oldest first; full purple = followed, outlined = not), `now` under this week; a key line under the squares (`steady-key`): full square = followed, outlined square = not followed. Followed = the Plan page's figure ≥ `SteadyWeeks.threshold` (90, one constant, tested). This week adds one when followed and never breaks the row; a week with nothing due counts as not followed.
* **Report as PDF (38).** A full-colour purple button `Report as PDF` with the share mark (`icon-share`) on the month card (`report-pdf`) → page `report-page` listing exactly what is in it, `Make the PDF` (`report-make`, purple) and `Cancel` (`report-cancel`, Escape) → an A4 PDF made with `ImageRenderer` and a `CGContext` PDF → the system share sheet (`ActivitySheet`; the Mac saves through it). Page 1: month facts, hours per sport, a week-by-week table (done of planned per sport), tests, zones. Page 2 (and more only beyond 40 sessions): morning words per day, the sessions list (day, sport, title, planned, done or Missed, how hard 1 to 10). The paper colours are fixed light.
* **Switches** (DEBUG; use `AMSWS_FILE`, `AMSWS_HOME=app`, `AMSWS_TODAY` such as 2026-10-02 with `UITests/Fixtures/plan.xlsx`): `AMSWS_MONTH_REVIEW`, `AMSWS_BESTS`, `AMSWS_TESTS_CARD`, `AMSWS_STEADY`, `AMSWS_REPORT`; they add invented mornings and tests when there are none and let the month card show today's month.
* **Tests.** `ProgressReviewsTests` (5): the month in review agrees with the plan followed; steady weeks use the threshold and the current week never breaks the row; bests come only from logged sessions and the biggest week; test history shows equal as equal and never judges; the report facts clip weeks to the month and list every session. Screen: `ProgressRoundUITests` (5, compiled).
* **Not proven.** The PDF was never rendered or opened (fonts, page fit); spacing and the fit of twelve squares; dot labels with many tests; light and night looks.

### D.11 Claude on the week and on a question (`ClaudeReviewView.swift`, `ClaudeAskView.swift`, `ClaudeClient.swift`, `ClaudeSettingsView.swift`, core `ClaudeReview.swift`, `ClaudeAsk.swift`, `ClaudeTrouble.swift`)

Shared plumbing: `ClaudeClient.run(...)` was added beside `pick()`: the same key, meter, 5-US-dollar cap, log, refused state and one 20-second try (until 2.73, see New in 2.74). Log rows have a kind and a label (`Wrote the week review`, `Answered a question` with the question); a paid-for answer that the app refuses is logged with its cost. `ClaudeTrouble.restLine` was added. Model and effort are the pick's (`claude-opus-5-5`, effort low, the same beta and route); `max_tokens` 1200 (until 2.73, see New in 2.74); the stop reason must be `end_turn`. The key, the meter and the log stay per device.

* **Your week with Claude (39)** (`ClaudeReviewCard` under the suggestion area; window Sunday 17:00 to the end of Monday by the device clock, `ClaudeReview.window`; one review for each week; only when the plan lives in the app, because the suggestion input must exist). Green head (`Theme.mainButton`, white words) `YOUR WEEK WITH CLAUDE`. Before: `Five short lines about the week, and one question to think about.`; the body `This week's training numbers and your answers to the two questions — no names, no notes. It counts toward the 5 US dollars a month.`; the full-colour `Write my week`. After: the question in the head, five lines, `Written by Claude from this week's numbers. Kept under Settings › Connections › Claude.` Not passed (until 2.73; since 2.74 the true reason): `Claude's answer did not pass the app's check — nothing shown.`; nothing came back: `No answer came back. Nothing was changed.`; refused: the calm line `Claude is resting: …` replaces the button. Kept per device (`UserDefaults` key `claude-reviews`, one for each week, the last 12), listed in Settings › Connections › Claude under the log as `Your weeks with Claude` (`claude-review-saved-row`). Identifiers: `claude-review-card`, `-write`, `-line-1…5`, `-question`, `-sent`, `-message`, `-trouble`.
  * **Sent, exactly:** the week's dates Monday to Sunday; minutes done and planned for each sport and in all; the five morning words for each day (or `no answer`); the effort 1 to 10 of done sessions beside the plan's own effort text (at most 8); the number of missed sessions (with day, sport and minutes), moved, changed or dropped; the extras (activity, minutes); the number of suggestions taken, kept or otherwise answered, and the headlines of those taken; next week's plan day by day (sport, minutes, effort text). **Not sent:** names, notes, session titles, photographs, tests, zones, weight, Health or Garmin numbers.
  * **System prompt in short** (the exact text is `ClaudeReview.system`): a calm look back at one week, only the week's numbers, a JSON answer `{"lines":[5],"question"}`; each line one plain sentence of at most 120 characters; no praise or blame; no medical talk; never sleep; only numbers that appear; one question of at most 140 characters; not advice.
  * **Check** (until 2.73; now New in 2.74): exactly 5 lines, each at most 140 characters; the question ends with `?` and is at most 160; no blocked words (doctor, sleep, heart, pain, …, the pick's list); no praise words; no links or marks; the rule book's word check (healthy, fit, safe, your heart); no number that was not in the sent facts.
* **Ask about your plan (40)** (`ClaudeAskButton`: small button `Ask about your plan` in the row of word buttons under the Sessions heading in `PlanTab`, under the heading row of the wide Plan page, and a row of the same name in Settings › Connections › Claude). Page: blue (plan) head card, what is sent (`claude-ask-sent`), the field (`claude-ask-field`; hint `Why is Thursday's ride only 45 minutes?`), three example chips (`claude-ask-example-1…3`; a tap fills the field), the full-colour `Ask` (`claude-ask-send`), the last five questions as tiles `YOU ASKED` with their answers (`claude-ask-answer`, older `-answer-2…`), `Clear` (`claude-ask-clear`, red, takes them away), `Done` (`claude-ask-done`, Escape), `claude-ask-message`, `claude-ask-trouble`. Last five kept per device (`UserDefaults` key `claude-ask-history`).
  * **Sent, exactly:** the question (at most 300 characters); today's date; the phase and the week number and tag; the rule book's limits in words (12 lines, the numbers from `RuleBookSettings`); the zone names only (no figures); this week and the next two, day by day: sport, minutes, effort text, `(done)` or `(missed)`. **Not sent:** titles, notes, tests, weight, Health or Garmin numbers.
  * **System prompt in short** (`ClaudeAsk.system`, 127 words): explain the plan and the rule book in plain British English in at most 120 words, only from what is given; never change the plan; point to Move, Change or the suggestion card; no medical advice (the doctor line); no race-time promises; say Zone 2, never heart rate, pulse or HRV; never sleep; JSON `{"answer"}`.
  * **Check:** at most 900 characters; the same word check (an answer holding doctor, sleep, heart, healthy … is not shown); no links or marks.
  * **Illness and pain words** in the question (ill, sick, fever, pain, hurt, injur, ache, chest, …): the app answers itself, `That is a question for a doctor. The app's Stop sign page is under Not well? at the foot of Today.` (since 2.53: `That is a question for a doctor. In the app, the doctor list is under Not well, the button beside the title on Today.`; in the Coach a plain illness word is now sent, see "New in 2.53") Nothing is sent, no cost, nothing in the log.
* **Switches.** `AMSWS_FAKE_CLAUDE` with `AMSWS_CLAUDE_REVIEW=1` (the answered card) or `=write` (the button; a fake answer on tap); `AMSWS_CLAUDE_ASK=1` (one question and answer) or `=empty`. The window uses the device clock, so a picture needs the switch.
* **Tests.** `ClaudeReviewTests` (12 new; with the old ones 39 pass in `--filter Claude`): the window is Sunday evening until Monday night; the facts hold numbers and words but no titles; five clean lines and a question pass; anything off is not shown; the answer is read only after an ordinary end; the request uses the pick's model and a small limit; one review for each week and twelve kept; illness and pain questions are never sent; the question request holds plan, rules and zone names only; question text is tidied; the answer passes the same word check; only the last five questions are kept. Screen: `ClaudeReviewUITests` (4, compiled).
* **Not proven.** The real service was never called (no key): the live JSON shape and how often Claude's lines pass the number check; if too many are refused the number check is the first rule to relax. Claude's menu prompt for the AW trigger (D.6).

### D.12 Mac, iPad, Spotlight and Siri (`KeyCommands.swift`, `SpotlightIndex.swift`, `AppIntents.swift`, `WideRoot.swift`; core `SystemWords.swift`, `KeyGuide.swift`)

* **Keys (45).** In the side list's foot the word `Keys` (`keys-open`); also `?` and Command-/. Plate `Keys` (`keys-plate`): a head card in Settings' slate and one tile for each key (`keys-row-0…7`, `keys-done`): Command 1 to 6 pages; Command N a new session on the day shown or today (only where the plan can change); the arrows the week or month on Plan (not while typing, not with a session page or a sheet open); Command T jumps to today; Space on an open session = Done as planned, only while no sheet, alert or dialog of the page is up (`spaceLogs`; before, a space typed in the Why? box of the missed question could log the session) (that button has no confirmation in the app, so none here: one tap is one press); Command F focuses the field `session-search` (does nothing when absent); Escape closes (Cancel on every edit page; Done on the Keys plate). Hooks: `WideRoot` (the word, hidden key buttons, two sheets, `systemLinks`), `SessionView` (Space on Done).
* **Spotlight (46).** The next 14 days still to do and the last 14 days done, `Tue 1 Dec · Swim · 40 min`, keywords sport, weekday and title words; rebuilt 1.5 s after any change of the plan; emptied when the plan is empty and rebuilt when the plan moves home (Go back to Excel changes the keys). Link `amsworkoutsync://session/<key>`, also from a Spotlight result.
* **Siri.** `What's my session today/tomorrow in Triathlon`, `Log today's <sport> as done in Triathlon`, `How is my week in Triathlon`. Logging uses `Store.logAsPlanned`; it refuses, changing nothing, for none, two, already done, missed, no length, or logging not allowed on this device. Plan not loaded: opens the app. All three intents need an unlocked device; there is exactly one `Store` (`IntentStore.shared`). The app uses `IntentStore.shared` as its store; `systemLinks` on the phone.
* **Stored.** Nothing new.
* **Safety of the readers.** The FIT reader uses `Int(exactly:)` and reads nothing over 32 MB; `GarminMorning.number` drops NaN, infinite and absurd numbers; weather figures are bounded; the weather request sends only coordinates rounded to 0.1. A cancelled re-plan of notices stops (identifiers fixed per day and session, old ones removed by prefix before each lay). Test class `Round28SafetyTests` (5): older-build read of away notes, `LogSave` never logs for notes, a repeat's Undo keeps a logged session, hostile FIT/zip/numbers, shelf key sizes.
* **Tests.** `SystemWordsTests` (6): the Spotlight window and words; the spoken day; the week sentence; log-today's-run picks only one open session; the session link round trip; the keys list and the new session's day. Screen: `KeysUITests` (compiled).
* **Not proven** without a signed build on real devices: the Siri phrases and speech; Spotlight results and opening; hardware keys (the arrows and Space without a modifier must not fire while typing); the hold-Command list's names; Command-F focusing the other lane's field.

### D.13 Race page and Shoes and bikes (`RacePage.swift`, `RaceEditViews.swift`, `GearView.swift`; core `RacePlan.swift`, `Gear.swift`)

* **Race page (25).** (Look after the screen walks: red is only the head card, the headings and the tile names; every action button is the plan's blue, full colour for `Type your times` and `Add a row`, outlined for `Arrange or change`, `Change the list` and `Add to …`; `Remove` and `Untick all` use the danger red; the link `Open your race page ›` is blue; on an iPad the page is 1000 wide with the five leg tiles in one row and the kit groups in two columns; tiles are top-aligned in equal rows.) From Settings → Race and kit → Race (`settings-race`), Progress → The race (expanded) → `Open your race page ›` (`race-page-link`), the Plan numbers card `To the race` → `Race page ›`, and the season flag (wide look). Over another page it is a sheet with Done. There is no race flag on Today.
  * **Head** in race red: `RACE`, the race's name from the plan, its date, and a big countdown (`race-countdown`): `228 days` with `32 weeks and 4 days`; race week `5 days`; `Today`; `Done · Sun 11 Jul`.
  * **Your plan for the day.** `Planned finish 5h 57m` (`race-finish`; with `So far … · 3 of 5 times typed` when not all are typed); five tiles Swim, T1, Bike, T2, Run (`race-leg-swim|t1|bike|t2|run`) with his time, distance words only when the race's title says half, 70.3, sprint, olympic or full, and his line (`pulse Z2`). `Type your times` (`race-edit-pacing`) → a page with Cancel/Save (`race-pacing-cancel`, `race-pacing-save`; fields `race-pacing-<leg>`, `race-pacing-note-<leg>`); legs as h:mm, changeovers as m:ss. No pace, speed or prediction anywhere.
  * **Fuel plan.** Tiles for Before, Bike and Run in grams; bike and run also `<n> g an hour` (worked from his leg time; with no time typed the tile says "Type your bike time for grams an hour") with `from your times`; his rows (`race-fuel-row-n`); `Add a row` (`race-fuel-add`); `Arrange or change` (`race-fuel-edit`) → drag handles (`race-fuel-handle-n`), a tap on a row changes it, `Remove`, Cancel/Save. A row's grams are the grams for that row over the whole part (said on the screen).
  * **Kit checklist.** `packed 7 of 22` (`race-checklist-count`), groups Before, Swim, Bike, Run, After, 21 starting items, ticks `race-check-n` (a green filled circle with a tick = packed), `Untick all` (`race-untick-all`; asks `Untick all N packed items?`), `Change the list` (`race-check-edit`) → rename, `Remove`, `Add to <group>`, drag within a group (`race-check-handle-n`), Cancel/Save.
  * **Dragging.** Own handle and `DragGesture` (iPhone, iPad, Mac; no `onMove`); the pure rule `RaceOrder.move` is tested.
  * **Shelf.** `race/<race day>/pacing`, `/fuel`, `/checklist`. The checklist is one key holding items and ticks: a tick on one device and a list change on another while both are offline lets the later one win whole.
  * **Switch.** `AMSWS_RACE_PAGE=1` (an invented race 228 days ahead if the plan has none; seeds targets, four fuel rows and eight ticks when the shelf is empty).
* **Shoes and bikes (37).** Settings → Race and kit → `Shoes and bikes` (`settings-gear`): a slate head card (`2 in use`), tiles `gear-tile-n`: `Blue runners · 412 km`, kind, `In use since Wed 16 Sep`, `14 runs, 3 without a distance`, a limit bar (a solid part and an outlined track) `412 of 700 km`; past the limit one grey line `Past the 700 km you set.`, no red. A put-aside item reads `Not in use now` (it was `Put aside`, the name of the button). On a tile: `Use from today` / `Put aside` (switching sets a date; the other of the same kind is put aside that day) and `Change`. `Add shoes or a bike` (`gear-add`) → a page with Cancel/Save (`gear-cancel`, `gear-save`), `Retire` and `Remove` (both ask; the question shows the red action only, a tap beside it keeps things; `Remove` in the change page is the danger red). The retired list (`gear-retired-n`) keeps the final figure. Kilometres = starting km + the logged distance (`Stats.actualsOf`) of done run (shoes) or bike (bike) sessions on the days in use; `Other` counts only the starting km; extras outside the plan and brick sessions are not counted. Shelf: `gear/<uuid>`. Switch `AMSWS_GEAR_PAGE=1` (Blue runners, Grey trainers past its limit, Road bike).
* **Tests.** `RacePlanTests` (7): the finish adds only what was typed; times are read from what he types; countdown words; fuel grams per leg and per hour from his times; the kit list starts full, ticks, unticks and moves; tolerant reading; distances in words only when the plan names the kind. `GearTests` (4): a shoe counts only its sport from its day and says what was left out; switching the shoe in use mid-month splits the runs; a retired shoe keeps its final figure; tolerant reading, and Other counts nothing. Screen: `RaceGearUITests` (2, compiled).
* **Not proven.** Pictures and screen tests; a drag with a real pointer; iCloud meeting of these keys.

### D.13b The today note for AMS Deck Mate and PARAGON (Triathlon side only; `Core/…/TodayNote.swift`, `App/Sources/TodayNote.swift`; contract `round-28/today-note-contract.md`; picks 48 and 49, this app's side)

Not in this version: Deck Mate's key and PARAGON's line themselves. Triathlon is the only writer; the other two apps only read, and may send one link. No server, no network, no health numbers, no new Apple capability. Team `D24ENP83QQ`.

* **Screen.** Settings, a new heading `Your two neighbour apps` above Reminders, with the row `Today's session is shared` (`settings-today-note`): "This app also tells Deck Mate and PARAGON today's session: its sport, length and whether it is done, and this week's hours. Nothing else. Deck Mate may log today's session as done, only as planned, and only when you press its key." No picture switch.
* **The note** (format 1, plain UTF-8 JSON, sorted keys, under 3 KB; `TodayNoteMaker`): `v` (1), `day` (`2026-12-01`), `dayWords` (`Tue 1 Dec`), `written` (UTC time), `sessions` (list; each: `key`, `sport`, `sportWord`, `title`, `minutes`, `length` (`45 min`; absent or empty when the plan gives none), `state` = `todo` | `done` | `missed` | `rest` (a rest day is one session with sport `rest` and no length), `canDone`, `open` (the session link) and, only when `canDone`, `done` (the done link)), `tomorrow` (`Bike, 1 h 10 min`; `Rest day` on a rest day; absent when nothing is planned), `week` (`40 min done of 3 h 35 min planned`), `weekDoneMinutes`, `weekPlannedMinutes`. `canDone` is true only when the done link would log right now on that phone (today, to do, has a length, logging allowed there, plan loaded). Readers ignore unknown fields; a `v` above what they know shows nothing.
* **Channels.** (1) Keychain, every device: generic password, service `ams.training.today`, account `v1` (item `ams.training.today/v1`), access group `D24ENP83QQ.com.schabbauer.AMSWorkoutSync`, accessible after first unlock, not synchronised (that device only); the same group as the neighbour notes (`ams.training.notes`) but a separate item, so no app rewrites another's data. (2) File, Mac only (Triathlon runs there as the iPad app): `today-note.json` in the app's own Application Support (container path `~/Library/Containers/com.schabbauer.AMSWorkoutSync/Data/Library/Application Support/today-note.json`), atomic replace. Not iCloud and not an App Group.
* **Refresh and stale rule.** Rewritten when the app opens or comes to the front and within about a second of any change to the plan or a log (only if the content changed); not written while the app is closed. A reader must show Open Triathlon when `day` is not its own local today or `written` is older than 36 hours, and never yesterday's session.
* **Links** (`amsworkoutsync://`): `session/<key>` (exists) opens the session's page; `done/<key>` (new; `SystemLink.doneURL`, `doneKey`) logs that session as planned through `store.logAsPlanned`, the function of the in-app Done button, but only when the guard in Core holds (`DoneFromOutside`): a session of TODAY, to do (not done, not missed), with a planned length, `canLog` true on this device, and the plan loaded (a cold start waits up to 6 seconds). Otherwise it only opens the session and changes nothing. The app always comes to the front on the session page. No link moves, edits or removes anything; pressing twice is harmless. Anything on the phone that can open URLs can send it; the worst it can do is log today's planned session as planned. Hook: `TodayNoteHook` in `SystemLinks` (`SpotlightIndex.swift`).
* **Per device.** Nothing travels. On the Mac `canLog` is false, so the note says `canDone: false` there and a press only opens the session; a real press for done works through the iPhone.
* **Tests.** `TodayNoteTests` (6). **Not proven:** the Keychain read across the three apps, the Mac container path and its permission prompt, the link from Deck Mate, and a cold-start done press; all need signed builds on real devices.

### D.14 What is per device and what follows him

* **Follows him between devices (shelf):** `favourites`, `away`, `session/…/brick|stomach|niggle|openwater`, `gear/<uuid>`, `race/<day>/pacing|fuel|checklist`.
* **Per device (`UserDefaults`):** `reminders.settings`, `reminders.closedCardWeek`; the weather switch; `claude-reviews`, `claude-ask-history`; the key, meter, log and refused state of Claude (as before).
* **Per device (files):** `Application Support/garmin-activities` (Garmin's answers for a session), the Body days kept (`BodyHistory`) and the held week, `shelf.json` (the device's copy of the shelf).
* **Computed, nothing stored:** search, print, the pool card, Why, Week so far, the way back, the month in review, bests, tests, steady weeks, the PDF, Spotlight (rebuilt on the device).

### D.15 Signs added, and the sign check

New signs, each with its one meaning: see the new paragraphs of "Signs in this app" in the guide. Checked against the existing signs (green = today and done, pale = still to do, hatched = missed, dotted = an extra, red = race, danger and taking away, the tick = done, a plain heart = Apple Health, a heart with a pulse line = Body). Near-clashes found, and what was done:

1. **Filled green row (The way back)** is "the step you are on" (since 2.43 a numbered row, steps to come are a number in a green ring), while green and the tick mean today and done. Kept as built; the guide says: the tick is still done and nothing else, and the green row means now, here only.
2. **Tick on the kit list** (green circle with a tick) means packed, not done. Kept; the guide says packed is done here.
3. ~~Race red on buttons~~ — gone after the screen walks: red on the race page is only the head card, the headings and the tile names; the buttons are the plan's blue; only `Remove` and `Untick all` use the danger red.
4. **Outlined purple square (Steady weeks)** means a week not followed, while a grey empty outline in the Year squares means a rest day. Kept; different colour and page; the card now has a word key under the squares (`steady-key`).
5. **Large purple dots in Tests** are one test each, while a dotted purple bar in Load means outside the plan. Different shapes (a dot on a chart, a dotted bar); noted.
6. **Chosen word as a full blue button** (Stomach OK?, wetsuit) while the Something hurts? answers are green outlined buttons. A real difference: one asks for an answer to a question, the other marks a chosen word; both are unchanged as built.
7. **Current row in swim blue (pool card)** while blue is also the plan's colour. Blue is the swim's colour wherever a sport is meant; the guide says so.
8. **Bold green name on the last week bar** (Body, longer views) means this week, which holds today; green is today. Noted.
9. **Grey chips and lines** (away chip, Why line, weather line) are words only, like other grey pills (photos count, Not well?). No new colour.
10. **Switches in Away** instead of ticks, so the tick keeps its meaning.

### D.16 Settings, top to bottom (changes in 2.8)

Under 12.1: Your plan gains rows `Favourite sessions` (after Thursday rides) and `Away` (after Suggestions); `Race and kit` (`Race`, `Shoes and bikes`) follows Extra workouts; `Your two neighbour apps` (row `Today's session is shared`) and `Reminders` stand above Calendar, with `Weather` directly under `Reminders`; `Your two neighbour apps` (row `Today's session is shared`) heads the Reminders group; `Weather` sits directly under `Reminders`; Settings › Connections › Claude has a row `Ask about your plan` and the list `Your weeks with Claude` under the log, and its explanation has a paragraph on the two new uses. The side list of an iPad and a Mac has the word `Keys` at its foot. Settings → Suggestions has a small `Away` button at the top. How this works has new parts, in the app's page order: Notes that travel beside the plan (after The same plan on all your devices); Reminders (after Today); Notes beside a log (after Logging a session); The pool card, From your watch on a done session and Favourite sessions and repeating (after The Sessions tab); Search and print, and Keys, Spotlight and Siri (after On iPad and Mac); Away (after Changing the plan); Your race page and Shoes and bikes (after Your zones); and Signs in this app has five new paragraphs and a longer Body paragraph. What's new has the entry `2.8 (84)`.

### D.17 Version history

* 2.8 (84), 25 November 2026: forty-one picks in thirteen lanes (D.1 to D.13); the shelf; new Settings rows (D.16). Not in this release: sleep stages (pick 4), widgets (9, 10), the morning nudge (12), the hot-day swap (44), and the four that come separately (the Mac menu bar app, the Deck Mate key, the line in PARAGON, the app tour). Of the Deck Mate key and PARAGON's line only this app's side is here (D.13b); the key and the line are not.

### D.18 Tests (summary)

Core data tests: `BodyMoreTests` 8, `TodayRound28Tests` 4, `RemindersTests` 5, `GarminActivityTests` 6, `ProgressReviewsTests` 5, `PlanToolsTests` 3, `ClaudeReviewTests` 12 new, `SystemWordsTests` 6, `ShelfTests` 10, `FavouritesRepeatTests` 7, `LogExtrasTests` 4, `AwayTests` 9, `RacePlanTests` 7, `GearTests` 4. Screen tests, found by identifier: `BodyUITests`, `TodayRound28UITests`, `RemindersUITests`, `GarminActivityUITests`, `ProgressRoundUITests`, `PlanToolsUITests`, `ClaudeReviewUITests`, `KeysUITests`, `FavouritesUITests`, `LogExtrasUITests`, `AwayUITests`, `RaceGearUITests`. Written and built (build-for-testing); the lane reports say they were not run locally; Apple's run after the push is the safety net.

### D.19 What could only be proven on real devices

Siri phrases and speech; Spotlight results and opening; the hardware keys on an iPad and a Mac; real notices and their three buttons and the cold-start opening of a session; the location question and live weather; Garmin's real answers for the route, laps, zones, steps, intensity minutes and the Body Battery week; dragging with a real finger and pointer (favourites, fuel rows, kit list, kit groups); two devices meeting through iCloud (the shelf); real printing and PDF output; Claude's real answers and how often they pass the check; every screen in light and night looks at a normal iPhone size (the lane reports saw no screen).


## New in 2.9 (85) — Body gets the Garmin Board's missing cards

Version shown: 2.9 (85), 26 November 2026. The base is the released 2.8 (84). The owner picked on 26 November 2026 the cards of his Garmin Board (a web dashboard on his Mac) that the Body page lacked, "only the missing cards, no doubles"; eight are built here, in four lanes (load, health, gym, workouts), plus two small fixes found by the new menu bar app AMS Tria Menu. Where an older section says the Body page ends with six tiles and Share, this section is the newer. Everything new is shown only; sleep never leads to a suggestion. All examples are invented.

### E.1 Order of the Body page now (`BodyView.swift`, `BodyMoreCards.swift`)

Heading; calm line; the top card; Body Battery · last 7 days; the range switch; six tiles; **the part Training**: Training load and Fitness (small, side by side), Gym sessions and Workouts this month (wide); **the part Health**: Sleep debt and Weight (wide), Energy and Water (small); Share; the foot. Each part has a small heading, `Training` and `Health`, in Body's raspberry. On the iPhone two SMALL cards (about 170 points wide each) share a row and a BIG card stands full width; on the iPad and Mac, pairs share a row. A card fills its slot on the tile's fill (`Theme.bodyTile`, corner 14), with the name in small capitals (`.caption2.weight(.bold)`, tracking 0.8, `Theme.body`), the figure (`.title2.weight(.bold)`) with its unit (`.footnote.weight(.semibold)`) right beside it, one grey `.caption` line, and slim round bars. `BodyMoreCards` calls each reader's `readIfDue(today:)` when the page appears or comes back and `read(today:)` on pull-down.

* **A card with nothing to show** keeps its name and has ONE calm grey line saying what is missing and how it fills; never a zero. Without a Garmin key the Garmin cards say `Add your Garmin key in Settings to fill this.`
* **A card that opens a sheet** is a Button (the whole card, `.accessibilityElement(children: .ignore)`, label, `.isButton`); the sheet has Done and Escape = Done. Cards with a sheet: Training load, Sleep debt, Weight, and (the month's list) Workouts this month. Fitness, Gym sessions, Energy and Water have none.
* **Numbers**: thousands with `BodyPage.grouped` (note: it writes a comma, `1,412`, so the gym compare line and the load figure do too); a year or an id as `String(n)`; times with `formatDuration`; days with `Dates.short`.
* **Readers and caches** (each in Application Support; numbers only; read only with a key; invented data when DEBUG `AMSWS_FAKE_GARMIN` is set; an empty answer never replaces held numbers; 30-minute rule through `mayRead`): `BodyLoadReader` (`garmin-load.json`), `BodyHealthReader` (`garmin-health.json`), the month's reader (`garmin-month.json`). Garmin calls go through `GarminClient.tolerant(_:_:)`. Nothing is written to Garmin, the plan, Dropbox or iCloud.
* **Picture switches (DEBUG)**: `AMSWS_FAKE_GARMIN=1`, `AMSWS_TAB=body`; `AMSWS_BODY_SHEET=load|sleep-debt|weight|month`; `AMSWS_BODY_NO_WATER=1`; `AMSWS_GYM_NO_FOLDER=1`.

### E.2 Training

* **Training load** (`BodyLoadCards.swift`, rule `Core/Sources/WorkoutCore/BodyLoad.swift`; button `body-training-load`). The Board's way: load = the sum of each workout's `activityTrainingLoad` over 7 days; the 4-week average = 28 days divided by 4; ratio = 7 days over that average. Figure e.g. `412` with `7 days`; grey `4-week average 365 · ratio 1.13`; a word line; a slim raspberry scale 0 to 2 with a darker steady stretch (0.8 to 1.3) and a round marker. The word is the Board's own rule, not Garmin's (Garmin gives none): under 0.8 `Recovery`, up to 1.0 `Maintaining`, up to 1.3 `Productive`, above `Overreaching`. Only above 1.3 the words turn red: `Overreaching · well above your usual`. Empty: `No load yet` / `Fills from Garmin once workouts have a load. Tap for 12 weeks.` Sheet `body-training-load-sheet` (Done `body-training-load-done`): `Training load`, 12 slim weekly bars (the last is this week, full colour), the word and ratio, three calm sentences (steady 0.8 to 1.3; lighter; close; well above, building fast); no advice. Garmin: `GET /activitylist-service/activities/search/activities` (84 days, pages of 99; `startTimeLocal`, `activityTrainingLoad`, `vO2MaxValue`).
* **Fitness** (`body-fitness`). Figure e.g. `52` with `fitness age`; grey `Real age 58 · 6 years younger` (older, the same); then `51 VO2 max` when a workout holds a `vO2MaxValue`, else `VO2 max: Garmin does not share it yet` (it is not in the fitness-age answer). No sheet. Empty: `No fitness age yet` / `Fills from Garmin when it has worked one out.` Garmin: `GET /fitnessage-service/fitnessage/v2/{day}` (`fitnessAge`, `chronologicalAge`; the real age comes with it, no profile call).
* **Gym sessions** (2.19 (95) changed kg to time: the figure `body-gym-time`, rows, compare and gym block show the time, see "New in 2.19" B) (`BodyGymCard.swift`, rules `Core/Sources/WorkoutCore/GymSessions.swift`; `body-gym-card`). Source: not Garmin. The file `iCloud Drive/Documents/03 Home/02 IT/01 SW/AMS Triathlon Training/AMS Workout Companion app to Garmin/Workout Companion sessions.json` written by AMS Workout Companion (fields `date`, `start`, `minutes`, `gym`, `feel`, `machines`, `sets`, `liftedKg`, `bests`, `entries[name, muscle, sets, setCount, topKg, pain]`). Rules as the Board's: a valid day, newest first, at most 60, fields checked, the feels list, the compare, the best set (heaviest weight, then most repeats); it parses `32 × 15, 35 × 12 kg`, `50 kg × 12, 10`, bodyweight and cardio lines. Card (until 2.18): figure = the shown session's kilograms (`body-gym-kg`) with `kg`; `body-gym-head` `Mon 9 Mar · City Gym · 55m`; `body-gym-counts` `4 machines · 11 sets · felt good · 3 days ago`; for the latest only `body-gym-compare` `vs the one before: +2 sets · −17 min · +640 kg`; each machine `body-gym-machine-N` `Leg press · best 90 kg × 10` with grey ` · new best` / ` · pain noted`; up to 6 recent sessions as rows `body-gym-row-<id>` (day, place · length, kilograms, a slim bar relative to the biggest of the six; the shown one on a pale raspberry background); foot `Tap a session to see it here.`; a tap on a row shows it in the card and `body-gym-back` `Back to the latest` returns. No sheet. No folder: `body-gym-empty` `Choose the folder once in Settings › Garmin to see your gym sessions here.` with a small `body-gym-choose` `Choose folder` (the same picker); a folder without the file: a grey line saying none found yet. Reader `GymReader`: reads when the page appears (5-minute rule) and on pull-down, through `NSFileCoordinator` (which fetches the iCloud file); it never writes.
* **Settings › Garmin, Gym sessions** (`GymFolderSection`, one line in `GarminSettingsView.swift`; `garmin-gym-section`). Heading `Gym sessions`, `From the Workout Companion app, as on your Garmin Board.`, a full-colour slate button `Choose the folder` (`garmin-gym-choose`; `.fileImporter` for a folder; a security-scoped bookmark in `UserDefaults`, per device). Once chosen: `garmin-gym-folder` the folder's name, `garmin-gym-newest` `Newest session: Mon 9 Mar` and a small `garmin-gym-change` `Change`. On a Mac the iPad app gets read access to a folder picked in the document picker; no entitlement was added.
* **The gym block on a strength session** (`GymDayBlock(day:today:)`, one line in `SessionView.swift` after `NoGymEntry`; `body-gym-session-block`). Strength sessions only: a small raspberry-tile block `GYM` with the day's place, length, counts and kilograms and the machines with their best sets. Absent when the file has no session that day.
* **Workouts this month** (`BodyMonthWorkouts.swift`, rule `MonthWorkouts.swift`; `body-month-card`). Name `WORKOUTS · NOVEMBER` (the month of today); figure e.g. `28` with `this month`; `body-month-totals` `18h 20m · 142.5 km` (km left out when no workout has a distance); the newest 6 as rows `body-month-row-<activityId>`: a pill tag (the sport word in the sport's colour from `Theme.sport`; walk, hike, breathing and yoga a grey tag), `Wed 25 · 07:45`, the name, the length (`formatDuration`), `12.4 km` and `142 bpm` when present; foot `Tap a workout to open it.` With more than 6, `body-month-all` `All 17 workouts` opens the sheet `body-month-sheet` (`Workouts · November`, Done `body-month-done`, Escape = Done) with the whole month, newest first; a tap there closes the sheet and, 0.4 s later, opens the workout. Empty `body-month-empty`: `No workouts from Garmin yet this month. They fill in once Garmin is connected and the watch has synced.` A tap calls the page's open closure with a `BodyDay.Workout` (id, name, Garmin sport key, start, end = start + length, no drain), that day's workouts earliest first and the day key: the rule of "New in 2.7" (the plan's session, else an extra, else the facts plate). Garmin: `GET /activitylist-service/activities/search/activities` (`startDate` the 1st of the month, `endDate` today, limit 99, start 0; `activityId`, `activityName`, `activityType.typeKey`, `startTimeLocal`, `startTimeGMT`, `duration`, `distance`, `averageHR`). Only Garmin's first 99 workouts of the month count.

### E.3 Health

* **Sleep debt** (`BodyHealthCards.swift`, big; `body-sleep-debt`). Figure `−6h 40m` or `+1h 05m` with `7 nights`; grey `Need about 8h a night · 1 night without the watch. Tap for each night.` (until 2.18; since 2.19 the need is the Settings › Garmin › Sleep need choice, default 6h, and the line reads `Need 6h a night (your setting)`, see "New in 2.19" C); seven slim bars, each with a thin grey outline behind it that is that night's need; a night without the watch is a grey dash; today's weekday letter is green. No red, no advice. Naps count, as on the Board; where Garmin gives no need, 8 hours. No nights: `No nights recorded this week. The watch fills this once it has slept with you.` Sheet `Sleep debt · last 7 nights` (rows `body-sleep-debt-sheet-row-N` like `6h 48m of 8h`; Done `body-sleep-debt-sheet-done`). Garmin: `/sleep-service/sleep/dailySleepSummariesByDate` (`calendarDate`, `sleepTimeSeconds`, `napTimeSeconds`, `sleepNeed.actual|baseline` in minutes); its own 7-night read because the page's nights hold hours only.
* **Weight** (big; `body-weight`). The latest weight with `kg`; grey `Weighed Mon 2 Mar · +0.6 kg in 90 days · goal 78.0 kg` (the goal only when Garmin has one; the change is the first weigh-in of the 90 days against the last; the goal is not drawn as a line); a slim line over the 90 days with a dot on the latest. Empty: `No weigh-ins in 90 days. Weigh in with a Garmin scale or log it in Garmin Connect.` Sheet `Weight · last 90 days` (rows `body-weight-sheet-row-N`, Done `body-weight-sheet-done`). Garmin: `/weight-service/weight/range/{from}/{to}?includeAll=true` (`dailyWeightSummaries[].summaryDate`, `latestWeight.weight` in grams, else `previousDateWeight`) and `/goal-service/goal/user/effective/weightgoal/{from}/{to}` (`userGoals` of type `WEIGHT_GRAMS`, `goalValue`).
* **Energy** (small; `body-energy`). Total with `kcal`; `Active N · resting N`. None: `No calories yet today. The watch sends them when it syncs.` No sheet. Garmin: `/usersummary-service/v2/dailysummaries` (day − 1 to day; `calories.burnedTotal`, `burnedActive`, `burnedResting`).
* **Water** (small; `body-water`). Millilitres with `ml`, a slim bar, `Goal N ml · N%`. None logged: the name and `No water logged today. Log it in Garmin Connect.` No sheet. Same daily summary (`hydration.consumedInMl`, `goalInMl`); no separate path. Water is shown in ml only; today's summary can be absent early in the day, then the cards show their calm line.

### E.4 Two fixes found by AMS Tria Menu

* **The today note after midnight** (`TodayNote.swift`). `TodayNoteHook` rewrites the note at midnight (`NSCalendarDayChanged`) and on a five-minute check when the day has turned (`TodayNotePublisher.publishIfNewDay`). Before: only when the app came to the front, so after midnight the readers (AMS Tria Menu, AMS Deck Mate, PARAGON) found yesterday's note or none. Content and format are unchanged (see "New in 2.8").
* **Body numbers kept from yesterday.** Before: the Body numbers were read only when the Body page was shown, so an app started in the background (on a Mac, at login) left the menu bar with yesterday's Body Battery. Now `GarminReader.readBodyIfDue` reads them at the start, at midnight and on that five-minute check, and the first try of a new day skips the half-hour rule once (`GarminMorning.bodyReadDue`; data test `BodyReadDue29Tests`).

### E.5 Signs added

A slim raspberry bar in Training load with a darker steady stretch (0.8 to 1.3) and a round marker (a range, not a goal); red words only for `Overreaching` (red keeps its meaning, worse than normal; sleep debt and weight are never red); a thin grey outline behind a sleep bar (that night's need, the same idea as `normal` behind HRV); a thin line with a dot in Weight (weigh-ins over 90 days, the dot the latest); a sport-coloured tag in front of a month workout (grey for a sport with no plan colour); a pale raspberry background on the gym row shown; the Training and Health headings; the grey line for a missing thing. A slim capsule bar in Water is water against goal. No new symbol-only button.

### E.6 Tests and what is unproven

* **Data tests** (`Core/Tests/WorkoutCoreTests`): `Load29Tests` (3), `Health29Tests` (3), `Gym29Tests` (4), `Workouts29Tests` (2), `BodyReadDue29Tests`. **Screen tests** (compiled, not run locally): `Body29LoadUITests`, `Body29HealthUITests` (2), `Body29GymUITests` (2), `Body29WorkoutsUITests`.
* **Unproven**: no screen of any new card was seen by the lanes; Garmin's real answers were checked by shape with a read-only tool, not read inside the app (84 days of workouts, sleep needs, weigh-ins); the real folder picker, the bookmark and a real gym file never ran (and on a real Mac the read access of the iPad app); the gym block on a strength session on screen; the tap on a month workout without a plan session; the two fixes across a real midnight and a real Mac login. Known: the 12-week bars count back "11 … 1, now" weeks; the month counts only the first 99 workouts; the gym and load figures write thousands with a comma.

## New in 2.10 (86) — A comment with How do you feel?, and a colour for every Body card

Version shown: 2.10 (86), 26 November 2026. The base is the released 2.9 (85). The owner asked on 26 November 2026 for three things: a comment beside the morning answer, "a multitude of colours" on the Body page ("I hate this boring colour"), and clearer words on the gym card. Where an older section says every Body card is raspberry, this section is the newer. All examples are invented.

### F.1 Today: a comment with How do you feel?

* **Before.** One tap on a face saved the answer and the card was gone. **Now.** The tap saves the answer at once, and the card stays with the question `Anything to add?`, a text field with the prompt `A few words, like slept badly or sore legs` (`feel-note-field`), and two buttons: `Save` (green, full colour; `feel-note-save`) and `Skip` (`feel-note-skip`; Escape on a Mac). Either button closes the card for the day.
* **The comment line.** When a comment exists it shows under the morning line, grey, in quotes (`feel-note-line`). A tap on it opens the card again to change it; saving an empty field removes the comment.
* **Where it is kept.** In the app's diary with the answer, and through the diary to the owner's own iCloud, so the iPad and the Mac show it. Core: `DiaryDoc.notes` maps a day to its comment; the mark is `note:<day>` and the newest write wins. It is never written into the plan or the Excel file, and no rule of the rule book reads it: it leads to no advice.
* **Neighbour apps.** An answer taken over from Magic Morning or Workouts has no comment here, and the card is not shown for it.
* **Switch (DEBUG).** `AMSWS_FEEL_NOTE=1` shows the comment step for a picture.

### F.2 Body: a colour of its own for every card (`App/Sources/BodyHues.swift`)

* **Before.** Every tile and card on the Body page used Body's raspberry (`Theme.body`). **Now.** Each card has its own hue: the card's name, the marks and bars of its figures and its pale ground (`Theme.bodyTile` tinted) use it, and so does the page the card opens.
* **Code.** `BodyHue` holds one hue for each card (light and dark values); the card's view receives it through the environment as `.bodyHue(…)`, so inner marks and bars read the same value.
* **Palette** (light first, then dark; hex):

| Card | Colour | Light | Dark |
|---|---|---|---|
| Sleep, Sleep debt | indigo | 4F46E5 | A5B4FC |
| HRV | teal | 0D9488 | 5EEAD4 |
| Resting pulse | fuchsia | C026D3 | F0ABFC |
| Stress | amber | D97706 | FCD34D |
| Steps | lime | 65A30D | BEF264 |
| Intensity minutes | blue | 2563EB | 93C5FD |
| Training load | violet | 7C3AED | C4B5FD |
| Fitness | cyan | 0891B2 | 67E8F9 |
| Gym sessions | orange | EA580C | FDBA74 |
| Workouts this month | pink | DB2777 | F9A8D4 |
| Weight | purple | 9333EA | D8B4FE |
| Energy | gold | CA8A04 | FDE047 |
| Water | sky blue | 0EA5E9 | 7DD3FC |

* **Unchanged, still raspberry.** Body Battery (the big card and the 7 days of curves), the page heading, the headings `Training` and `Health`, the range buttons (7 days, 4 weeks, 12 weeks) and Share. Today's weekday letter stays bold green and the `normal` band stays grey. No card uses the green of today and done, or the red of a warning (red still appears only for `Overreaching` and the like).

### F.3 Body: clearer words on the Gym sessions card

Before the folder is chosen the card says `Your gym sessions come from the Workout Companion app. Tap Choose folder and pick AMS Workout Companion app to Garmin — it is in iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training. Once.` The button `Choose folder` opens the folder choice directly. Settings › Garmin › Gym sessions still has the same choice.

### F.4 Signs added

On the Body page each card's own colour only tells the cards apart; it means nothing else, raspberry is still Body, and no card takes the green of today and done or the red of a warning. On Today, grey words in quotes under the morning line are the owner's own comment for the day. No new symbol-only button.

### F.5 Not changed

The plan, logging, suggestions by the rule book, the Stop sign and I'm ill, the neighbour apps' notes and the Excel file.

## New in 2.11 (87) — a link to every page

Version shown: 2.11 (87), 26 November 2026. The base is the released 2.10 (86). The owner asked for AMS Deck Mate (his Stream Deck app, Mac 0.24) to open Triathlon's pages, which needs a link for each page. Nothing on any screen changed. All examples are invented.

### G.1 The links

* **Before.** One page link existed, `amsworkoutsync://today`, besides `amsworkoutsync://session/<id>`. Deck Mate's keys Plan, Body, Progress and Settings only brought Triathlon to the front.
* **Now.** Five more host names are known: `plan`, `sessions`, `body`, `progress`, `settings`. With `today` there are six page links: `amsworkoutsync://today`, `://plan`, `://sessions`, `://body`, `://progress`, `://settings`.
* **Core (`SystemWords.swift`).** `SystemLink.pages` lists the five names. `SystemLink.page(host:)` returns the page for a host name, or nothing when the name is not one of them. `SystemTarget.page(String)` is the new target that carries the name. The `today` link and the `session/<id>` link are unchanged, and so is their handling.
* **iPhone.** The tab is chosen by name: the tab whose name equals the host opens. The iPhone has no Sessions tab, so `sessions` is mapped to `plan` and the Plan tab opens.
* **iPad and Mac.** The side list row is chosen with `SideRow(rawValue:)` from the name, so `plan`, `sessions`, `body`, `progress` and `settings` each open their own row.
* **Unknown names.** A host that is not in the list opens nothing and changes nothing.
* **Other apps.** The links work from any app that can open a link: Shortcuts, Raycast, PARAGON, Safari and Deck Mate. A link only opens a page; it never changes the plan or logs anything.

### G.2 Why: Deck Mate's page group Triathlon (Mac 0.24, in AMS Deck Mate)

The group shows whenever Triathlon is in front on the Mac. Keys: Training today, Today (green), Plan (blue), Body (pink), Progress (purple), Body Battery, Sleep, Resting pulse, Stress, Steps (these five from the Garmin Board), the Ironman plan, Workouts, Workouts 7 days, Settings (slate) and a key back to AMS Deck. The colours are Triathlon's own page colours. Its keys Plan, Body, Progress and Settings use the links above. Deck Mate's side is described in Deck Mate's own specification.

### G.3 Signs and colours

No new mark, button or colour in this app. How this works has a short part, Open Triathlon from other apps, inside Keys, Spotlight and Siri, and a paragraph in Signs in this app.

### G.4 Not changed

The screens, the plan, logging, Spotlight (its session links), Siri and Shortcuts phrases, the neighbour apps' notes, the Excel file.

## New in 2.12 (88) — the gym folder's new name (26 Nov 2026)

His ask: "Dont call it gym app - call it Workout Companion app. Dont call the folder AMS Garmin, rename it to AMS Workout Companion app to Garmin."

* **The folder** in iCloud Drive was renamed on the Mac from `AMS Garmin` to `AMS Workout Companion app to Garmin` (same folder, so the Workout Companion app's saved folder choice follows it); the Garmin Board's weekly reports (`Week NN · ….json/.md`, `latest-week.json`) were moved back into a new `AMS Garmin` folder, where the Board's `scripts/report.sh` writes them. The Garmin Board's setting `gymFile` now points at `~/Library/Mobile Documents/com~apple~CloudDocs/AMS Workout Companion app to Garmin/Workout Companion sessions.json`.
* **Gym sessions card** (`body-gym-empty`): `Your gym sessions come from the Workout Companion app. Tap Choose folder and pick AMS Workout Companion app to Garmin — it is in iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training. Once.`; an empty folder: `No gym sessions found in that folder yet. They appear once the Workout Companion app has saved one there.`
* **Settings → Garmin → Gym sessions** (`garmin-gym-section`): `From the Workout Companion app, as on your Garmin Board.`, new line `Where: iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training › AMS Workout Companion app to Garmin` (2.13; in 2.12 `In iCloud Drive: AMS Workout Companion app to Garmin`) (`garmin-gym-where`, only before a folder is chosen), button `Choose the folder` (`garmin-gym-choose`). The invented sample folder name (DEBUG) is the new name.
* The app reads whatever folder he picks (security-scoped bookmark); the name is only in the words.

## New in 2.13 (89) — the gym folder moved into his AMS Triathlon Training folder (26 Nov 2026)

His words: "The file should not live directly in iCloud Drive … '~/Documents/03 Home/02 IT/01 SW/AMS Triathlon Training'. You have to fix everything. All links in all apps."

* **The folder** `AMS Workout Companion app to Garmin` was moved on the Mac from the top of iCloud Drive into `~/Documents/03 Home/02 IT/01 SW/AMS Triathlon Training/` (Documents is part of iCloud Drive, so on the iPhone: Files › iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training). It holds `Workout Companion sessions.json`. A move inside iCloud Drive keeps the folder itself, so the Workout Companion app's saved folder choice should follow it (unproven until its next session).
* **Garmin Board:** setting `gymFile` = `~/Documents/03 Home/02 IT/01 SW/AMS Triathlon Training/AMS Workout Companion app to Garmin/Workout Companion sessions.json` (checked: the gym panel reads it).
* **Gym sessions card** (`body-gym-empty`): `Your gym sessions come from the Workout Companion app. Tap Choose folder and pick AMS Workout Companion app to Garmin — it is in iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training. Once.`
* **Settings → Garmin → Gym sessions:** the line `garmin-gym-where` reads `Where: iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training › AMS Workout Companion app to Garmin`. A folder chosen in 2.12 (the old place) must be chosen again once per device.

## New in 2.14 (90) — Mobility and strength (26 Nov 2026)

His ask: 30 minutes of mobility every Monday, Wednesday and Friday, and 30 minutes of strength every Tuesday and Thursday.

* **Row.** Settings → Your plan, right under "Thursday rides" (until 2.18; since 2.19 the Thursday rides row is gone and this is the first of those rows): `plan-mobility-strength`, title "Mobility and strength", sub-line "Mobility Mon · Wed · Fri, strength Tue · Thu, 30 min each". Shown only once the plan lives in the app (`canChangePlan`).
* **Page and Core.** Page `MobilityStrengthView`; the rule lives in Core `MobilityStrength` (no UI in it), tested by one small data test.
* **Range.** From tomorrow to the race. Nothing after the race.
* **Mobility.** Every Monday, Wednesday and Friday: 30 min, easy, not a key session, sport mobility (existing violet colour and icon). Friday stays the rest day; mobility is easy and counts as restorative. Name: "Mobility: hips, hamstrings, calves, upper back".
* **Fixed names.** Each mobility day has the fixed key `App!mob-<day>`; each added strength session `App!str-<day>` (same idea as `App!thu-<Monday>` for the rides): `PlanBook.add(_:why:fixedKey:)` returns the session already there, so two devices make one; a key this rule added once (an add change not undone) is never offered again, even after he took the session out — only an Undo frees it.
* **Strength moves.** The plan's own strength sessions move from Monday to Tuesday and from Wednesday to Thursday, keep their own exercises, and are each set to 30 min.
* **Strength added.** A week where the plan had only one strength session gets a second one on Thursday, copied from the plan's own second strength session of an earlier week; in a light week, the same light session again.
* **No strength.** Weeks without strength in the plan (race week, after the race) get none.
* **Race week.** Keeps mobility only.
* **Never touched.** A day already logged or marked missed is never changed. A day already holding mobility gets no second one.
* **Week rows** (`ms-week`): "Week 13 · Mon 30 Nov" (example), then "Mobility Mon · Wed · Fri", then "Strength Mon → Tue · Wed → Thu" (or "Strength Mon → Tue · + Thu"), and the week's minutes before → after.
* **Page ids.** Title `ms-title`; main button `ms-change` ("Change N weeks", full colour, N = real count); `ms-cancel` (Cancel, Escape on the Mac); `ms-done` (the green result line); `ms-already`; `ms-none`; `ms-problem` (red line, nothing changed).
* **Nothing changes until `ms-change` is tapped.** After the change the button goes and the top button says Done (Cancel before).
* **Result line** (`ms-done`): "Done: N mobility sessions added, N strength sessions moved, N added. Undo it all under Changes to the plan."
* **Opening again** once done: `ms-already` says "These days are already in your plan." When nothing would change, `ms-none` says so.
* **Failure.** `ms-problem` shows a red line; nothing is changed.
* **Changes to the plan.** The whole change is ONE entry (`change-ms-<index>`): "CHANGED", "Mobility and strength days" (the reason line), with the number of sessions, and ONE Undo (it asks first). Undo takes out the mobility sessions and the added strength sessions and puts the moved strength sessions back on their days; anything logged since stays.
* **iCloud.** The change is made on one device and reaches the iPhone, iPad and Mac like every change to the plan.
* **Signs.** No new marks. "→" keeps its one meaning (before → after, moves to); "+" means added. Mobility uses the existing violet.
* **Picture switch** (DEBUG, see 14.6): `AMSWS_MOBILITY=1` opens the page.
* **Words.** What's new has "2.14 (90)"; How this works changed in Changing the plan and Signs in this app.
* **Writing.** `MobilityStrength.plan(weeks:sessions:changes:mapping:from:)` says what would change (nothing written); `MobilityStrength.apply(_:to:why:now:)` writes the moves (as `edit` changes, with a `MoveRecord` at the same moment so an Undo clears it) and the adds into a copy of the book, all or none; `Store.applyMobilityStrength` saves once. Reason line `Mobility and strength days #<batch>` (8 letters), one batch per tap; `MobilityStrength.batch(of:)` groups a round in Changes to the plan.
* **Undo.** `MobilityStrength.undo(batch:in:)` takes back, newest first and in one save (`Store.undoMobilityStrength`), every change of the round that is not undone, is still the newest change to its session, and whose session holds no log, no Missed and no waiting log.
* **Start.** Tomorrow (`store.today + 1`): today is never changed.
* **Details of the strength rule.** Per week: the strength sessions on Tue/Thu stay; a session before the start, logged, missed or waiting stays where it is and counts as one of the two; a session this rule moved before and he put back himself is not moved again. The rest move to the free days of Tue/Thu, earliest first, as many as are still needed for two. When one more is needed beside a session that stays, it goes on the later free day (Thursday), so the two are apart. A moved session's name loses the words "(single weekly session)". The copied second session: the week's own when its name holds "light", else the plan's last earlier week's second strength session, else the week's first.
* **Before → after minutes** on a week row: the week's planned minutes without rest days, then + 30 per mobility and per added strength session, and + (30 − old length) per moved one.
* **Tests.** Data: `MobilityStrengthTests` (2: the whole rule on an invented five-week plan incl. apply + one Undo back to the start; mid-week start and a logged session). Screen: `MobilityStrengthUITests` (the page says one honest thing; one tap changes and says so; the button goes; Cancel becomes Done).

## New in 2.15 (91) — Mobility ticked from Magic Morning (26 Nov 2026)

His ask: when he stretched in Magic Morning, the planned mobility session should tick itself.

* **Source.** The `stretch` items of the neighbour note (Magic Morning leaves one when the morning routine's stretching steps took a minute or more, with the minutes and the time it ended). Nothing new is written by Magic Morning.
* **When.** When Triathlon opens on the iPhone (the app's foreground hook, after `cameToFront`) and when Today appears (Today's `.task`): `Neighbours.tickMobility(store:)`.
* **What.** A planned mobility session still to do, on a day with a stretch note, is logged as done through the ordinary logging (`Store.log`). Duration = the note's minutes, or the planned length when the note has none. No tap.
* **Which days.** Today and earlier days only, up to 14 days back (as long as the notes are kept); never a day ahead.
* **Left alone.** A session already logged, marked missed or waiting to be sent. A morning without stretching ticks nothing.
* **Once.** Each stretch note ticks one session once; a day with two mobility sessions gets only the first ticked. The note id is kept in `loggedFrom` (UserDefaults `neighbour.loggedFrom`, per device) so a note never ticks twice, also after an undo.
* **Core.** `NeighbourRules.mobilityTicks(todo:notes:used:today:)` (pure): gives the first unused stretch note of the session's day; days <= today; each note and each day once.
* **Words.** `NeighbourRules.doneLine` now names the app from the note's `from` ("morning" gives Magic Morning, else Workouts). `NeighbourDoneLine` shows the grey line "Ticked from Magic Morning" for a mobility session (on Today and on the session's page). The strength line stays "Logged from Workouts" (unchanged) and strength sessions still need his tap on "Log it" (unchanged).
* **Devices.** Works on the iPhone, where the notes live; the tick reaches the iPad and the Mac through iCloud like any log.
* **Undo.** Open the session and change or clear the log, as with any logged session.
* **Unchanged.** "Stretching: N of the last 7 mornings" (`stretch-line`) on Progress.
* **Signs.** No new marks. The tick (done) keeps its one meaning: the session is done.
* **Words in the app.** What's new has "2.15 (91)"; How this works changed in Your two neighbour apps, Mobility and strength and Signs in this app.
* **Tests.** Data: `MobilityTickTests` (only today and earlier, 14 days back; first session of a day; each note once; logged, missed or waiting left alone; no stretch note ticks nothing; minutes or planned length).

## New in 2.16 (92) — Strength ticked from Workout Companion, the tick's origin in iCloud, the mobility count (26 Nov 2026)

His asks: strength ticks itself like mobility; the origin line on every device; a count of mobility by source; the neighbour called by its real name.

* **A. Strength ticked.** `Neighbours.tickFromNeighbours(store:)` (replaces `tickMobility`) runs when Triathlon opens on the iPhone (foreground hook, after `cameToFront`) and when Today appears (Today's `.task`). A planned strength session still to do, on a day Workout Companion noted a finished workout (a finished Sets & reps workout or a gym visit; the `strength` items of the neighbour note), is logged as done through the ordinary logging (`Store.log`). Duration = the note's minutes, or the planned length when the note has none; effort (1-10) goes in when the note holds one. No tap.
* **Which days.** Today and earlier days only, up to 14 days back (as long as the notes are kept); never a day ahead.
* **Left alone.** A session already logged, marked missed or waiting to be sent.
* **Once.** Each note ticks one session once; on a day with two strength sessions only the first still to do is ticked, a second note that day ticks the next one. Note ids are kept in `loggedFrom` (`neighbour.loggedFrom`, per device), also after an undo.
* **Core.** `NeighbourRules.ticks(kind:todo:notes:used:today:)` (pure) with `mobilityTicks` (kind "stretch") and `strengthTicks` (kind "strength"); gives the first unused note of the session's day; days <= today; each note and each day once.
* **Words.** The session shows the grey line "Ticked from Workout Companion" (`NeighbourRules.tickedLine(from:)`; "morning" gives "Ticked from Magic Morning", "workouts" gives "Ticked from Workout Companion") on Today and on the session's page (`NeighbourDoneLine`). Before 2.16: "Done in Workouts at 07:40 · 35 min" and the green "Log it", needing his tap.
* **Fallback.** "Log it" remains only when the tick cannot happen by itself (the note has no minutes and the session has no planned length): then the grey "Done in Workout Companion at 07:40 · 35 min" and the small green "Log it" (`neighbour-log`) show as before (the old paragraph in the strength section).
* **Undo.** Open the session and change or clear the log, as with any logged session.
* **B. Origin in iCloud.** `LogEntry.tickedFrom` ("morning" or "workouts") is stored in the session's results under `tickedFrom` (`PlanBook.tickedFromField`), so it travels with the log through iCloud: "Ticked from Magic Morning" (since 2.15) and "Ticked from Workout Companion" now show on the iPad and the Mac too (before, only the iPhone). The ticking itself stays on the iPhone. The field is kept out of the Excel copy and out of the copy check (the Done box still says Yes). Answering "How hard was it?" or changing the minutes keeps the mark; clearing the log (the session no longer logged) removes it.
* **C. Mobility count.** In the Load card on Progress, directly under "Stretching: n of the last 7 mornings", one grey line "Mobility: 3 from Magic Morning · 1 by hand" (invented numbers), identifier `mobility-sources`, computed by `NeighbourRules.mobilitySources(_:)`. It counts every logged mobility session of the plan: those with `tickedFrom` "morning" and those logged any other way ("by hand"); missed sessions are not counted. Shown once at least one mobility session is logged; iPhone, iPad and Mac. A count, never a judgement; nothing reacts to it.
* **D. The name.** The neighbour is called Workout Companion everywhere it was called "Workouts": "Done in Workout Companion", "Ticked from Workout Companion", the small grey button "Open Workout Companion" (`open-workouts`, was "Open Workouts"), the morning line "Feeling good — from Workout Companion" (was "— from Workouts"). Magic Morning is unchanged. The identifiers did not change.
* **Signs.** New grey lines: "Ticked from Workout Companion" and the "Mobility: n from … · n by hand" count; both are notes, not judgements. The tick (done) keeps its one meaning.
* **Identifiers.** `mobility-sources` (new); `neighbour-done`, `neighbour-log`, `open-workouts`, `stretch-line` unchanged.
* **Words in the app.** What's new has "2.16 (92)"; How this works changed in Your two neighbour apps (Strength ticked from Workout Companion, Mobility count, Mobility ticked from Magic Morning) and Signs in this app.
* **Tests.** Data: `Tick216Tests` (strength ticks: only today and earlier, 14 days back; first session of a day; each note once; logged, missed or waiting left alone; minutes or planned length; effort; fallback when neither; origin stored and cleared; mobility count by source).

## New in 2.17 (93) — Strength ticked from Garmin, the strength count (26 Nov 2026)

Version shown: 2.17 (93), 26 November 2026. The base is the released 2.16 (92). His asks: strength ticks itself from the Garmin watch too, on any device with a key; Progress counts the month's strength.

* **A. Strength count on Progress.** In the Load card, directly under "Mobility: 3 from Magic Morning · 1 by hand" (`mobility-sources`), a new grey line "Strength: 3 of 4 this month" (invented numbers), identifier `strength-month`, computed by `NeighbourRules.strengthMonth(_:today:)` giving (done, planned). It counts the plan's strength sessions in this calendar month from the 1st up to and including today: done = logged as done; planned = all of them in that span. A missed session counts as not done (it is in planned only). Sessions later this month are not counted yet. Shown once this month has at least one planned strength session up to today (on the 1st of a month with no strength that day it is hidden). iPhone, iPad and Mac. A count, never a judgement; nothing reacts to it.
* **B. Strength ticked from Garmin.** `GarminStrengthTick.run(store:)` (app) runs when the app comes to the front (foreground hook) and when Today appears (Today's `.task`), after `Neighbours.tickFromNeighbours` (so Workout Companion comes first on the iPhone). It runs on any device where the Garmin key is saved (iPhone, iPad or Mac; the key is per device, Settings → Garmin); without a key it does nothing and nothing changes.
* **What is asked.** Garmin's activities of the last 14 days (the same activity list as the done-session reader, read only). Nothing is written to Garmin.
* **How often.** At most once every 10 minutes (the last try is kept in UserDefaults `garmin.strengthTick.lastTried`, per device), and only when a strength session is still to do in those 14 days (otherwise Garmin is not asked at all).
* **What ticks.** A Garmin strength activity of 600 seconds or more ticks a planned strength session still to do on the same day. The session is logged as done through the ordinary logging (`Store.log`) with the activity's minutes as its time. No effort goes in (Garmin does not hold the 1-10), so How hard was it? can still be asked.
* **Which days.** Today and the 13 days before; never a day ahead. Only the first strength session still to do on a day; one session per activity.
* **Left alone.** A session marked missed or waiting to be sent. A session that already had a log, even one he cleared, is never ticked from Garmin (a session with a `log:` stamp in the book is skipped), so clearing a Garmin tick sticks, on every device.
* **Once, on every device.** Each Garmin activity ticks one session once. The activity is remembered in the log itself: `LogEntry.tickedFrom` is "garmin:<activity id>" and travels with the log through iCloud (like "morning" and "workouts" since 2.16), so another device sees the activity as used.
* **Workout Companion first.** On the iPhone a Workout Companion note ticks the session before Garmin is asked; Garmin then finds the session done and leaves it.
* **Core.** `NeighbourRules.garminStrengthTicks(todo:activities:used:today:)` (pure): one per day, the first unused strength activity of 600 seconds or more on that day, by start time; days <= today. `NeighbourRules.garminIdsUsed(_:)`: the activity ids from logs whose `tickedFrom` is "garmin:<activity id>". `NeighbourRules.tickedLine(from:)` now also gives "Ticked from Garmin" for "garmin:…" (and still "Ticked from Magic Morning" for "morning", "Ticked from Workout Companion" for "workouts").
* **Words.** The session shows the grey line "Ticked from Garmin" on Today and on its page (`NeighbourDoneLine`), on iPhone, iPad and Mac.
* **Excel copy.** Unchanged: the field is kept out of the Excel copy and the copy check; the Done box still says Yes.
* **Undo.** Open the session and change or clear the log; clearing removes the mark and the session is never ticked from Garmin again.
* **C. Unchanged.** Mobility is still ticked from Magic Morning only; the Mobility count is as in 2.16. Strength from Workout Companion is as in 2.16.
* **Garmin and the plan.** The earlier statements that Garmin data never reaches the plan or the log now carry the exception: the strength tick (a Garmin strength activity ticks a planned strength session). Garmin's numbers (morning line, Body) still reach no plan, no rule and no suggestion.
* **Signs.** New grey lines: "Ticked from Garmin" and "Strength: n of n this month"; both are notes, not judgements. The tick (done) keeps its one meaning.
* **Identifiers.** `strength-month` (new); `mobility-sources`, `neighbour-done`, `stretch-line` unchanged.
* **DEBUG switch.** `AMSWS_FAKE_GARMIN=1` (see 14.6) now also gives an invented 40-minute strength activity today, for pictures and screen tests.
* **Words in the app.** What's new has "2.17 (93)"; How this works changed in Strength ticked from Garmin (new), Mobility count and Strength count, Strength ticked from Workout Companion, the Garmin parts and Signs in this app.
* **Tests.** Data: `Tick217Tests` (one per day, first unused activity of 10 minutes or more; under 10 minutes ticks nothing; only today and the 13 days before; each activity once; logged, cleared, missed or waiting left alone; the "garmin:" mark stored, read and cleared; the tick line; the strength count). Screen: `GarminTick217UITests` (the fake activity ticks the session and the grey line "Ticked from Garmin" and the `strength-month` line show).

## New in 2.18 (94) — Fifteen things for the half Ironman: plan maker, week shape, next week tuned, zones that keep up, session score, fitter at the same pulse, race-day forecast, course pacing, where you would gain most, tune-up race, race week, race report, drill cards, swim video check, block intros (27 Nov 2026)

Version shown: 2.18 (94), 27 November 2026. The base is the released 2.17 (93). Fifteen of the ideas the owner picked on 27 November 2026 are built here, in six lanes (planmaker, tuning, score, raceplan, raceweek, coach). Not built, by his choice: sessions on the Garmin watch (waits until March). All numbers in code, tests and fixtures are invented; the Jönköping course facts are public. Where an older section is now out of date: 2.8's race page statement "no pace, no speed and no forecast" (the typed times still stay his; forecast and pacing are separate cards, H and I below); the guide's statement that the app never works a zone out itself (zones that keep up offers, he taps); section 9's statement that Garmin numbers reach no plan and no rule (now also the offered zones, the tuned next week and the score are read from Garmin, each changing the plan only by his tap, see P).

Shared rules of the release. (a) His plan changes only by his own tap, only through `Store` paths (`applySuggestion`/`undoSuggestion` for next week, the tune-up and zones; `applyPlanBatch` for the plan maker's switch and the week-shape lay-out, one save, all or none); every batch has ONE Undo. Never changed: a done, logged, missed, waiting or past session, a test day, the race day. (b) What must follow him between devices is on the shelf (D.1 of 2.8); per-device things are in `UserDefaults` or `Application Support`. (c) Sleep is never read by any new rule. (d) Words describe a session or a number, never him. (e) No new icons.

### A. Plan maker (`PlanMaker*.swift`, Core `PlanMaker*`)

* **Where.** Wide Plan page under "Ask about your plan" and the Sessions tab's word-button row on iPhone: full-colour amber button "Make a new plan" (once a draft exists: "Your new plan (draft)"; identifier `plan-maker-open`). Hooks: `PlanPage` `PlanMakerButton()`, `PlanTab` `PlanMakerButton(small: true)`. **Moved in 2.21 (101): it is now a row in Settings → Your plan; see "New in 2.21 (101)".**
* **Plan maker page** (`pm-form`; Cancel `pm-cancel`, Save `pm-save`, "Make the draft" `pm-make`). THE RACE: name (`pm-race-name`), date (`pm-race-date`), Sprint / Olympic / Half (70.3) / Full (`pm-distance-<raw>`). THE WEEKS: first day, always a Monday, default the Monday after his plan's last session (`pm-start`), line "N weeks to the race" (`pm-week-count`). HOURS A WEEK: Lowest and Highest in steps of 0.5 h (`pm-hours-low`, `pm-hours-high`), "Every 3rd week" / "Every 4th week" easy (`pm-easy-3`, `pm-easy-4`), the line that tests come about every 8 weeks. MY WEEK SHAPE: summary and "Change my week shape" (`pm-shape`). Problems in red (`pm-problems`).
* **Rules (Core, tested).** Fewest weeks 6 (sprint), 8 (Olympic), 12 (half), 16 (full); at most 52. Blocks: Base about 55 % and Build about 45 % of what is left after Peak, Taper and Race week and the Post-season (parts "Base 1–3", "Build 1–2"); Peak 1 / 2 / 2 / 3 weeks (1 under 12 weeks); Taper 1 week plus race week (the full distance 2); Post-season 2 / 2 / 4 / 4. Hours climb evenly from Lowest to Highest. Easy week = 0.67 × the week before, every 3rd or 4th Base or Build week. Tests: the first easy week, then the easy week nearest 8 weeks later (never fewer than 6): swim CSS 40 min, bike FTP 60, run 50. Long ride and long run never more than 10 % above the longest before (whole fives, else whole minutes), with caps per distance; other rides and runs never longer than the long one. Strength: Base and Build 30 min RPE 7–8 plus 20 min RPE 5; one light in easy weeks, Peak, the first taper week and post-season; none in race week. Mobility 30 min on the week shape's mobility days (at most 3). Each session's purpose from `SessionPurpose` kind, as a short phrase.
* **Draft page** (`pm-draft-head`, `pm-draft-title`): amber head card "Draft — your plan is not changed" (race · distance · date; weeks · hours); THE SEASON bar (Base, Build, Peak, Taper, Race week, Post-season, each its own amber shade with "17 wk", `pm-season`); tiles WEEKS, SESSIONS, LONGEST WEEK (`pm-tile-weeks`, `-sessions`, `-hours`); the Claude card (below); THE WEEKS list (`pm-week-<n>`: "Week 4 · Mon 12 Oct · 5h 55m", block, "Easy week" or "Test week", a slim bar for the hours, "Swim 2 · Bike 2 · …"); a week page (`pm-week-page`, `pm-week-session`: sport badge, minutes · zone, purpose); "Switch to this plan" (`pm-switch-open`), "Change the settings" (`pm-edit`), "Remove draft" (`pm-delete`, Delete draft before 2.51.1; confirmation "Remove this draft?" `pm-delete-confirm`: "The draft goes on all your devices. Your plan is not changed.").
* **Claude's look** (`pm-claude-card`, `pm-claude-ask` "Ask Claude to look it over", `pm-claude-line-1…3`, `pm-claude-use` "Use these changes", `pm-claude-keep` "Keep the draft as it is", `pm-claude-taken`, `pm-claude-off`, `pm-claude-trouble`, `pm-claude-message`). Claude may pick 0–2 tweaks from the rules' menu (the long ride or long run on another weekday; Base, Build or Peak 10 % more or less; never two with one aim) and writes exactly 3 lines (at most 120 letters, word check, no number outside the facts). "Use these changes" remakes the draft through the rules. Off, no key, no credit or no network: one grey line. No names are sent.
* **Switch** (`pm-switch-page`, `pm-switch-day`, `pm-switch-words`, `pm-switch-go`, `pm-switch-cancel`, `pm-switch-problem`, `pm-switch-failed`). "From [Monday menu]": only Mondays after today and after every done, missed, test and race session. Words: "From Mon 9 Aug 2027: 312 sessions added. Nothing before that day changes." plus, when so, "N sessions of your current plan from that day on are taken out (none of them done)" and "The draft's N sessions before that day are left out". "Switch from …": a safety copy first (title "…, 13:15 — your plan just before you switched to a new plan"; no copy, no switch), then ONE save through `Store.applyPlanBatch`. Done: "Done: …" with "Undo the switch" (`pm-switched`, `pm-switched-undo`, confirm; sessions logged since stay). Also ONE entry "NEW PLAN" with Undo in Changes to the plan (`change-planmaker-<i>`; the ~500 added sessions are not listed one by one, to stay under the 400-change cap) and an "IN YOUR PLAN" card on the draft page. Undo finds the sessions by their fixed names `App!np<batch>-<n>`.
* **Storage.** Shelf `planmaker/draft/meta`, `planmaker/draft/week/<n>` (about 3 KB each, all tagged with the draft's id, never shown half-written), `planmaker/switch` (the Undo record). Garmin: nothing read.
* **Tests.** `PlanMaker30Tests` (13). Screen: `PlanMaker30UITests` (5, compiled, not run).

### B. My week shape (`WeekShape*.swift`)

* **Where.** Settings → Your plan → "My week shape" (`ws-row`; hook `SettingsView` `WeekShapeSettingsRow()` after the Away row). Page `ws-page`, Cancel `ws-cancel`, Save `ws-save`.
* **Page.** Slate head card "Long ride Sat · long run Sun · rest Fri" (`ws-summary`); THE DAYS: Monday to Sunday (`ws-day-0…6`) with word chips Swim, Bike, Run, Strength, Mobility (`ws-chip-<d>-<sport>`; filled in the card's colour = chosen, outlined = not; no tick; a greyed chip on the rest day = not allowed there, said on the card; the rest day allows only mobility); THE LONG DAYS AND THE REST DAY: three day menus (`ws-long-ride`, `ws-long-run`, `ws-rest`); YOUR COMING WEEKS: "Lay out my coming weeks this way" (`ws-layout-open`) or "Save first…" (`ws-save-first`). Problems `ws-problems`. Before he saves one, the shape is learned from his plan.
* **Lay out my weeks** (`lo-page`): "24 sessions move in 9 weeks" (`lo-count`), the first two weeks spelled out ("Tue swim → Mon", `lo-week-1`, `lo-week-2`), "And N more weeks…", the never-moved list, "Take it" (`lo-take`) and "Keep my plan" (`lo-keep`); then "Done: … One Undo …" (`lo-done`) with Undo (`lo-undo`, confirm). Nothing to move: `lo-nothing`; problems `lo-problem`; `lo-cancel`.
* **Rule.** Only future sessions that are not done, missed or waiting, not tests, races or simulations, not in easy, test or race weeks, not on away days; each moves to the nearest day that fits in the same week, written exactly as `moveSession` writes (`PlanBook.change`, day only, plus the move log), all in ONE save through `applyPlanBatch`; ONE entry "CHANGED · Laid out to my week shape" with Undo in Changes to the plan.
* **Storage.** Shelf `weekshape`.

### C. Next week, tuned (`Tuning*.swift`, Core `NextWeekTune`)

* **Where.** Today, directly under the Sunday card (hook `TodayView` `TuningTodayCards()`). Shown from Sunday once that day's sessions are logged or marked missed, or from 17:00, and all Monday, until he answers. None during a pause, an illness step or race week.
* **Card** (`tuned-card`): indigo head "NEXT WEEK, TUNED" with "3 changes to next week"; on a pale indigo ground up to 3 lines (`tuned-line-0…2`: "Tue run: 60 → 50 min", "Wed run → easy", "Sun bike: 100 → 110 min"); "Why: …" (`tuned-why`); two equal blue outlined buttons "Take it" (`tuned-take`) and "Keep my plan" (`tuned-keep`). "Take it": all changes in one save (`Store.applySuggestion`, why-line "Suggestion: next week, tuned: …"); then "Changed — Undo" (`tuned-changed-card`, `tuned-changed`, `tuned-undo`) until that day ends; Undo (`Store.undoSuggestion`, one) takes everything back and the card returns. "Keep my plan" puts it away. Nothing to change: one grey line "Next week stays as planned" (`tuned-stays`). Notice `tuned-notice`.
* **Signs read.** Two or more sessions that felt harder (effort at least the plan's +2); two or more mornings answered 1–2; Garmin load 7 against 28 days above 1.3 ("Overreaching", `BodyLoad`).
* **Changes.** One sign: 2 sessions −10 %. Two signs, or three or more hard sessions: the interval session (run quality first, no ★ first) becomes easy and 2 sessions −20 %. Three or more missed or not logged: 2 sessions −10 %. Lengthen only when every session was done, at least 2 effort answers all at most the plan's +1, at least 3 morning answers none at 1–2, load not Overreaching, and next week a normal week (not easy, test or taper): the long ride and long run +10 % (down to 5 minutes). Cuts in 5-minute steps, always 10–20 %; sessions in the rule book's drop order (B8), swim, bike and run only; the week never more than +10 %. Never: tests, simulations, the race, race week, done, missed or past sessions, an illness or pause stretch, a session a taken card changed in the last 7 days; no day moves. Rule-book limits L1, L2, L4, L5, L6, L8, L10 apply.
* **Claude.** When on: picks one of the menu (the rule's pick plus up to 2 alternatives) and words the Why ("Picked by Claude from the rule book's choices", `tuned-claude`); trouble: the grey `ClaudeTrouble` line (`tuned-claude-trouble`).
* **Storage.** Shelf `tuning/week/<monday>` (answer, change ids) and `tuning/week/<monday>/claude` (menu, pick, why; asked once per menu).
* **Tests.** `Tuning30Tests` (20 with D). Screen: `Tuning30UITests` (5, compiled, not run). Picture switches: `AMSWS_TUNED=card|stays|changed` (add `AMSWS_FAKE_CLAUDE=1`), base `AMSWS_FILE=UITests/Fixtures/plan.xlsx AMSWS_HOME=app AMSWS_TODAY=2026-09-16 AMSWS_RESET=1`.

### D. Zones that keep up (`Tuning*.swift`, Core `SessionZones`)

* **Where.** Today under the tuned card and at the top of Settings → Your zones (hook `ZonesView` `ZonesFromSessionsSection()`). Card `zones-sessions-card`: fuchsia head "ZONES FROM YOUR SESSIONS / Your sessions point to stronger zones", a pale tile for each measure (`zones-row-pulse`, `-runPower`, `-swim`: "THRESHOLD PULSE 160 → 164 bpm", "RUN POWER none yet → 258 W", "SWIM PACE 1:52 → 1:49 per 100 m"), a source line ("From Tue 3 Nov run · Sat 14 Nov ride"), a grey line saying what Use does, two equal fuchsia-outlined buttons "Use the new zones" (`zones-use`) and "Keep mine" (`zones-keep`).
* **Rule.** Last 42 days. Per session the best steady stretch of whole laps lasting 20–30 minutes (lap pulse spread at most 15 bpm; power maximum at most 1.25 × minimum) gives a pulse × 0.95 (run and bike pooled against the one threshold pulse); run power × 0.95 only from a stretch whose pulse is at least 96 % of the threshold pulse; pool: fastest lap of at least 400 m plus 3 s per 100 m. Offer when at least 2 sessions are at least 3 bpm / 2 % power / 2 % pace better; the offer is the second best; never lowers. Laps summing above 110 % of the activity are ignored.
* **Use.** Adds a test entry "Your sessions" (notes "From your sessions · run power 258 W") right after the last test with numbers, so the plan's own coming tests still fill in (`Store.replaceTests(_:)`); zones recalculated; the Test history shows its dot; run power set. "Changed — Undo" (`zones-changed-card`, `zones-changed`, `zones-undo`) until the day ends; Undo removes the entry on every device (shelf list `tuning/zones-undone`) and restores run power. "Keep mine" hides the offer until sessions show clearly more again, or 6 weeks. Notice `zones-notice`; card title `zones-sessions-title`. A run-power-only offer adds no test entry.
* **Run power zones.** Coggan-style bands with Jim Vance's percentages of run threshold power: Z1 at most 80, Z2 81–88, Z3 89–95, Z4 96–105, Z5 at least 106. A gold card "RUN POWER ZONES" on Your zones (`run-power-card`, `run-power-row`); a pill "Power 203–220 W" beside the zone pill on run sessions (`run-power-pill`; hook `SessionView` `RunPowerPill(workout: w)`); RUN POWER rows in the zone sheet (`run-power-sheet`, hook `RunPowerSheetRows`). Bike power (FTP) is not estimated.
* **Garmin.** Existing `GarminClient` calls: `/activitylist-service/activities/search/activities` (activityId, activityType.typeKey, startTimeLocal, duration); `/download-service/files/activity/{id}` (FIT laps: timer time, distance, average heart rate, average power); fallback `/activity-service/activity/{id}` (splitSummaries / lapDTOs: duration, distance, averageHR, averagePower); reuses `garmin-activities/<id>.json` when held. At most 8 recordings per read, at most one read per 30 minutes; cache `Application Support/tuning-zones.json` (estimates only).
* **Storage.** Shelf `tuning/run-power`, `tuning/zones-taken`, `tuning/zones-kept`, `tuning/zones-undone`.
* **Picture switches.** `AMSWS_ZONES_SESSIONS=card|changed` (Today), `AMSWS_ZONES=1 AMSWS_ZONES_SESSIONS=card|power` (Your zones), `AMSWS_PLANNED=run AMSWS_ZONES_SESSIONS=power` (the pill).

### E. Session score (`Score30.swift`, Core `Score30.swift`)

* **Where.** A done run, ride or swim: under the session's pills, in plan blue, one word `session-score-word` ("On target", "A bit hard", "Too hard") and a grey line `session-score-line` ("38 of 45 min in zone 2", plus " · most of it below zone 2" when true); container `session-score`. Hook `SessionView` `SessionScoreBlock` when done. No tap.
* **Rule.** Share of the session's time above the planned zone: at most 15 % On target; at most 35 % A bit hard; more Too hard. Time below the zone never counts against. Fewer than 5 minutes in zones: no score. No score for a zone range ("Z4–Z5"), RPE-only sessions, brick, strength, mobility, rest. "Z2 + strides" counts as zone 2. The list line (a mark on every row) is not built (a Garmin read per row).
* **Progress.** In the Time in zones area, a line "On target: 9 of 11 sessions this week" (`score-week-line`): sessions with a score. Hook `ProgressView` `ScoreProgressCards()` after `ZonesWeekCard()`.
* **Garmin.** `/activitylist-service/activities/search/activities`: `activityType.typeKey`, `startTimeLocal`, `duration`, `hrTimeInZone_1…5`; matched by `GarminActivity.match`. Cache `garmin-score.json` (numbers only, by session key), forgotten on a key change (`GarminReader.keyChanged`).
* **Pictures.** `AMSWS_FILE=UITests/Fixtures/plan-done.xlsx AMSWS_TODAY=2026-09-16 AMSWS_RESET=1 AMSWS_FAKE_GARMIN=1 AMSWS_DONE=run AMSWS_SCORE=on|hard|too` (add `AMSWS_FAKE_DONE=1` if there are no done sessions).
* **Tests.** `Score30Tests` (5 with F), `Score30UITests`.

### F. Fitter at the same pulse

* **Where.** Progress, under Time in zones: a rose card, filled, white words (`fitter-card`): "FITTER AT THE SAME PULSE"; "Run: 5:58 /km in Sep → 5:41 /km in Nov at the same pulse" (`fitter-line-run`), a ride line in km/h (`fitter-line-ride`), slim month bars with the figure beside the month (`fitter-month-run-2026-09`, `fitter-month-ride-…`), foot "Tap for run and ride side by side". Tap: page (push, `fitter-page`, `fitter-title`): RUN pace and power (`fitter-tile-run`), RIDE speed per month (`fitter-tile-ride`), "How it is worked out" (`fitter-how`). A slower month is said plainly. Fewer than 2 steady sessions in a month: "—" and "too few steady runs/rides". No zones: one line.
* **Rule.** Runs and rides of at least 20 minutes whose average pulse is in the zone 2 band (the heart table's Z2 row of the zones in use, else threshold pulse × 81–89 %); the monthly median speed; run power median needs at least 2 sessions with power; from September to now; the bar scale starts from 75 % of the quickest month.
* **Garmin.** Same list path, at most 8 pages of 99 (`GarminClient.seasonSteadyWorkouts`); fields `activityType.typeKey`, `startTimeLocal`, `duration`, `averageHR`, `averageSpeed`, `avgPower`; at most once per 30 minutes; cache `garmin-fitter.json`. Picture: `AMSWS_TAB=progress AMSWS_FAKE_GARMIN=1` (+ `AMSWS_FITTER_PAGE=1`).

### G. Shared race-page hooks (`RacePage.swift`, `RaceplanViews.swift`, `RaceplanReader.swift`, Core `RaceCourses`, `RaceForecast`, `RaceSections`, `RaceAgeGroup`)

On the race page, under the red head card: `RaceplanSection(race:)` (forecast, course pacing, where you would gain most) and `RaceExtras()` (tune-up races, race week card, race report card). Today gets `RaceTodayCards()` after `SuggestionArea` (hook `TodayView`). The week board gets `TuneUpDayMark` in `DayColumn`. Course facts (public): swim 1.9 km; bike 90 km, one loop, about 820 m of climbing, sections split at aid stations 21 / 39 / 58 / 79 km, first climb in 0–21; run 21.1 km, two loops, about 150 m; July high 22 °C; T1 7m 30s and T2 5m are estimates (the sources give T1 + T2 only). Any other race: a flat 70.3 default, no past results.

### H. Race-day forecast

* **Card** (indigo): "RACE-DAY FORECAST", total range ("5h 30m – 5h 55m"), "Your likely finish time, from your fitness, the course and July weather.", tiles Swim, T1, Bike, T2, Run (each a range with "likely"), a bar row "THE MIDDLE, WEEK BY WEEK", grey "Narrows as the race gets closer · worked out Mon 30 Nov". A part that cannot be worked out: "Not enough yet" and what is missing.
* **Rules.** Swim = (CSS + 4 s per 100 m) × 1900 m. Bike = median speed of steady rides × (1 + 0.3 % per metre climbed per km) × (1 + 0.4 % per °C above 20). Run = median steady-run speed × 1.04 fade × (1 + 0.4 % per m per km) × (1 + 0.5 % per °C above 15). Steady = pulse 81–95 % of threshold pulse; bike at least 60 min, not indoors; run at least 30 min. T1 and T2 from the course table. Range half-width = (2.5 % + 9.5 % × min(1, days ÷ 300)) of each part; swim × 0.6, run × 1.1, plus 3 % if fewer than 3 steady sessions; T1 and T2 ±20 % (at least 20 s); rounded outward (the total to 5 minutes). No run test exists, so the run comes from steady runs.
* **Garmin.** `/activitylist-service/activities/search/activities` over 56 days: `activityType.typeKey`, `duration`, `distance`, `averageHR`, `avgPower`. At most one read per 12 hours. Device keys `raceplan.efforts.v1`, `raceplan.garminBracket.v1`, `raceplan.lastTried.v1`. Shelf `raceplan/forecast/<yyyy-ww>` (the weekly snapshot).

### I. Course pacing and where you would gain most

* **Course pacing.** Full-colour "Course pacing" button, page of the bike and the run in sections: km from–to, kind, note, pulse range, power; a slim bar as long as the section's km in the kind's colour, always beside its word: Flat blue, Rolling indigo, Climb orange, Downhill purple, Turns amber. Bike pulse % of threshold pulse: flat 85–90, rolling 84–89, turns 83–88, climb 81–87, downhill under 85. Bike power % FTP: flat 75–82, rolling 74–80, turns 70–78, climb 72–78, downhill at most 60. Run pulse: first lap 82–88, middle 85–90, last 87–93, climb 3 points lower; run power the same shape as a share of steady-run foot-pod power. Grey: "Sections are approximate." and "Run power appears once your steady runs carry foot-pod power."
* **Where you would gain most** (orange card): per part "Bike: 14 min behind the middle of your age group — the biggest gain", a slim bar, grey "N min from the fastest quarter"; a "Changeovers" row (never named the biggest gain); the row "Age group 45–49 · from Garmin" with "Change" (page, Cancel and Save, Escape = Cancel, a "From Garmin" option). Garmin `/fitnessage-service/fitnessage/v2/{day}` `chronologicalAge` → a five-year group at the race year; the age itself is never kept. Men's results only (2019, 2022 and 2023 mean; median and 25th percentile = "fastest quarter"). Shelf `raceplan/agegroup`.
* **Pictures.** `AMSWS_RACE_PAGE=1 AMSWS_RACEPLAN_FAKE=1` (+ `AMSWS_FILE=<fixture> AMSWS_TODAY=2026-09-16 AMSWS_RESET=1`); `AMSWS_RACEPLAN_OPEN=pacing|agegroup`. **Tests.** `Raceplan30Tests` (8); `Raceplan30UITests` (3, not run).

### J. Tune-up race (`Raceweek*.swift`)

* **Where.** Race page under the countdown: "Tune-up races", tiles "TUNE-UP RACE" with name, date, start, distance, place (red = race; `tuneup-tile-<day>`) and the button "Add a tune-up race" (`tuneup-add`). Page: Name, Date, Distance Sprint / Olympic / Other with km, Place, Start time (`tuneup-name`, `-date`, `-size`, `-km`, `-place`, `-start`), Cancel and Save (`tuneup-cancel`, `tuneup-save`); a saved one can be taken out (`tuneup-remove`). After Save: "Make room for the tune-up: Thu and Fri shorter and easy, Sat rest, Mon and Tue easy" (`tuneup-room-card`, `-headline`, `-line-N`), "Take it" (`tuneup-take`), "Keep my plan" (`tuneup-keep`), then "Changed for the tune-up — Undo" (`tuneup-changed`, `tuneup-undo`; ONE Undo for all). Also on Today until answered, and as a small red "Tune-up race" chip on its day in the week board (`tuneup-day-<day>`).
* **Rules.** Day −3 and −2: shorter (60 %, in 5-minute steps, at least 15 minutes, never longer) and Easy, not a key session. Day −1: sessions taken out (mobility stays). Day +1 and +2: Easy, at most 60 minutes. Never: done, logged, missed or waiting sessions, tests, races, days gone. Grey line, nothing changed (`tuneup-grey`): a tune-up less than 21 days from the main race, a test in the tune-up days, a day already past, or nothing to change. Written by `Store.writeBatch` (one batch, one save).
* **Shelf.** `raceweek/tuneups`, `raceweek/room/<id>`.

### K. Race week

* **Card** "Race week · 5 days to go" (`raceweek-card`) on Today and the race page, 0–7 days before the main race or a tune-up. Page (`raceweek-page`, `raceweek-head`): a card for each day, 7 before to the day before, each its own colour (`raceweek-day-N`), with tickable things (`raceweek-item-<id>`; the tick means done); a "RACE MORNING" timeline worked back from the start (`raceweek-morning`, `raceweek-morning-HH:MM`): wake up −3 h, breakfast −2h 45m, leave −2 h, transition set-up −1h 45m, wetsuit −25 m, start; "Change the start time" (main race; `raceweek-start-edit`, `raceweek-start-field`; Cancel and Save; 08:00 is said to be assumed); full-colour "Open your kit list" (`raceweek-kit`; opens the race page); `raceweek-morning-note`, `raceweek-done`. Sprint, Olympic and Other: a list 7 items shorter.
* **Shelf.** `raceweek/<day>/ticks`, `raceweek/<day>/start`.

### L. Race report

* **Card** "Race report" (`race-report-card`): race page for any past race; Today for 7 days after. Page (`race-report-page`): total (`race-report-total`), a tile for each leg "Bike 3h 02m · planned 3h 00m" (`race-report-leg-<leg>`) with a slim bar and a dark mark for the plan, distance, Garmin's own speed (swim per 100 m, bike km/h, run per km; units only), pulse; "What to keep" (`race-report-keep`, `-keep-N`: steadiest leg, leg that drifted most, changeovers; no judging); full-colour "Share as PDF" (`race-report-share`; A4, `ImageRenderer` as `PlanPrint`). `race-report-none`, `race-report-done`. For a tune-up too (the plan only if typed under that day).
* **Garmin.** `/activitylist-service/activities/search/activities` (`typeKey` "multi_sport"), `/activity-service/activity/{parent}` → `metadataDTO.childIds`, `/activity-service/activity/{child}` → `activityTypeDTO.typeKey` (open_water_swimming, transition_v2, road_biking, running), `summaryDTO.startTimeGMT`, `duration`, `distance`, `averageSpeed`, `averageHR`. Read once for each race day (30-minute limit), kept on the shelf `raceweek/<day>/report`.
* **Pictures** (base `AMSWS_FILE=…/plan.xlsx AMSWS_TODAY=2026-09-16 AMSWS_RESET=1`): `AMSWS_TUNEUP_EDIT=1`, `AMSWS_TUNEUP_ROOM=1`, `AMSWS_RACEWEEK=1`, `AMSWS_RACEWEEK_CARD=1`, `AMSWS_RACE_REPORT=1`, `AMSWS_RACE_REPORT_CARD=1` (+ `AMSWS_RACE_REPORT_PDF=1`); `AMSWS_RACE_PAGE=1` with the tune-up switches; `AMSWS_RACEWEEK_OPEN`, `AMSWS_RACE_REPORT_OPEN`. **Tests.** `Raceweek30Tests` (8); `Raceweek30UITests` (5, compiled only).

### M. Drill cards (`Coach*.swift`, Core `Coach30`)

* **Where.** Settings → Your plan → "Drill cards" (24 cards; hook `SettingsView`, one row). Page `drill-cards-page`: plan-blue head card, full-colour "Swim video check" (`drill-cards-swim-check`), grids "Swim drills" (10), "Strength" (11), "Mobility" (3), each tile its own colour (`drill-tile-<id>`; blue, purple, amber, magenta, orange, indigo, raspberry, brown, slate; never green, red or teal). A card (`drill-card-<id>`): head SWIM DRILL, STRENGTH or MOBILITY, a line drawing (`drill-drawing`; Canvas paths, stroke 1.9 on a 36 × 24 box), steps 1–3 in numbered circles (`drill-step-1…3`), "WHAT IT TRAINS" (`drill-trains`), `drill-name`. On a session's page a row "Drill cards: Catch-up, Fist" (`session-drill-cards`; hook `CoachSessionRows(workout: w)`) opens the cards on a sheet (Done or Escape, `drill-sheet-done`); a swim session with only the general word "drill" gets "Drill cards: swim drills".
* **Rule.** Matching by whole words, plural s ignored, longest phrase first (side plank never also plank); swim sessions find swim cards, strength and mobility sessions the rest, other sports none.

### N. Swim video check

* **Flow** (`swim-check-page`, `swim-check-title`): "Choose a video" (`swim-check-choose`; `PhotosPicker`, videos) → 6 stills (`AVAssetImageGenerator`, the middles of sixths, at most 768 px, JPEG 0.6; `swim-check-frame-1…6`) → line "Six still pictures go to Anthropic; the video stays on your device." (`swim-check-sent`) → "Send to Claude · about 3 cents" (`swim-check-send`) → 3 tip cards (each its own colour, at most 140 letters, `swim-tip-1…3`) each with a link "Drill card: X" (`swim-tip-drill-n`). Earlier checks by day, tips only (`swim-check-past-row`); `swim-check-done`. From the Drill cards page and from a swim session (`session-swim-check`).
* **Claude.** `ClaudeClient.run` (his own key, the meter, the log label "Looked at six pictures of a swim length"); the request body with image blocks is built in Core (`SwimCheck.body`), no client change. Tips are refused (nothing shown) if not exactly 3, too long, failing `ClaudeWords`, or mentioning body, weight, health or age. No key, credit or cap: one grey line (`swim-check-trouble`, `swim-check-message`: `ClaudeTrouble.restLine`, or "Claude is resting: it is not switched on. Settings › Connections › Claude."). The temporary video copy is deleted after the stills; no picture is kept.
* **Shelf.** `coach/swimcheck/<day>` = `{checks:[{time, tips:[{text, drill}]}]}`.
* **Pictures.** `AMSWS_DRILL_CARDS=1`, `AMSWS_DRILL_CARD=<id>`, `AMSWS_SWIM_CHECK=1` (6 invented frames) or `=tips` (with `AMSWS_FAKE_CLAUDE=1` the Send button gives invented tips; nothing is kept), base `AMSWS_FILE=…/plan.xlsx AMSWS_HOME=app AMSWS_TODAY=2026-09-16 AMSWS_RESET=1`.

### O. Block intro

* **Core table** for Base, Build, Peak, Taper, Race week, Post-season and Easy week: "WHAT IT IS FOR / WHAT WILL FEEL DIFFERENT / ONE THING TO WATCH" (at most 100 letters each). Blocks are read from the plan's phase names (the short name before a dash; prefix base, build, peak, taper, race, post), a lone easy week that does not start a phase, and the race week (the week holding the race day replaces its phase for those days).
* **Today** (hook `TodayView` `BlockIntroCard()`): green-head card "New block: Build 1" (`block-intro-card`, `block-intro-title`, `block-intro-for`, `-different`, `-watch`) for days 1–3 of the block, full-colour "Got it" (`block-intro-got-it`). Seen state: shelf `coach/blockintro/<block's first Monday>` (Bool). Read again: tap the block name under the season bars on the wide Plan page (`season-block-<name>`; the line "Tap a block name to read what it is for"; hook `SeasonView` `.coachBlockTap`) or the row "This block: Build 1 — what it is for" on any session page (`session-block-intro`), so iPhone has it too (`block-intro-sheet`, `block-sheet-done`). Pictures `AMSWS_BLOCK_CARD=<build|base|peak|taper|raceWeek|postSeason|easyWeek>`, `AMSWS_BLOCK_INTRO=<kind>`. **Tests.** `Coach30Tests` (13), `Coach30UITests` (4, not run).

### P. Garmin, Claude, shelf, signs, hooks

* **Garmin reads added** (all only read; nothing written; each in its own file): activity list, FIT laps and lap lists (D); time in zones `hrTimeInZone_1…5` (E); steady rides and runs (F, H); `fitnessage` (I); multisport parent and children (L). The earlier statements that Garmin's numbers reach no plan now carry the exceptions: Garmin numbers feed the offers and cards listed above, which change the plan only by his tap.
* **Claude.** Three uses (the look at a draft plan, the pick and Why of next week, the swim video check), all through the existing client, key, meter and cap; the app checks every answer; with `AMSWS_FAKE_CLAUDE` an invented answer in DEBUG.
* **Shelf keys added:** `weekshape`; `planmaker/draft/meta`, `planmaker/draft/week/<n>`, `planmaker/switch`; `tuning/week/<monday>`, `tuning/week/<monday>/claude`, `tuning/run-power`, `tuning/zones-taken`, `tuning/zones-kept`, `tuning/zones-undone`; `raceplan/forecast/<yyyy-ww>`, `raceplan/agegroup`; `raceweek/tuneups`, `raceweek/room/<id>`, `raceweek/<day>/ticks|start|report`; `coach/swimcheck/<day>`, `coach/blockintro/<monday>`. Per device: the caches `garmin-score.json`, `garmin-fitter.json`, `tuning-zones.json` and the `raceplan.*` UserDefaults keys.
* **Signs added.** Score words On target, A bit hard, Too hard (plan blue, words only, no mark; never green or red); course section colours Flat blue, Rolling indigo, Climb orange, Downhill purple, Turns amber, always beside their word; card colours that only tell cards apart (indigo, fuchsia, gold, rose, orange, amber shades, per-tile colours on Drill cards); the plan maker's filled and outlined chips (filled = chosen, outlined = not, greyed = not allowed; no tick); numbered circles 1–3 (steps, tips, frames); the red "Tune-up race" chip (red = race). The tick keeps its one meaning (done). Near-clashes checked: a blue score word against the blue buttons of other cards (the word is plain text, never a button); orange on Course pacing's Climb against orange strength (the section colour always stands beside its word); amber on Turns against amber season and block colours (the block colour is only on plan-maker pages and sheets).
* **Hooks in shared files.** `Store.swift`: `applyPlanBatch`, `replaceTests(_:)`, `writeBatch`. `TodayView`: `TuningTodayCards()`, `RaceTodayCards()`, `BlockIntroCard()`. `SessionView`: `SessionScoreBlock`, `RunPowerPill`, `CoachSessionRows`. `ProgressView`: `ScoreProgressCards()`. `RacePage`: `RaceplanSection`, `RaceExtras()`. `PlanPage`, `PlanTab`: `PlanMakerButton`. `SettingsView`: Drill cards row, `WeekShapeSettingsRow()`. `ZonesView`: `ZonesFromSessionsSection()`, `RunPowerSheetRows`. `SeasonView`: `.coachBlockTap`. `PlanChangesView`: one branch for the plan-maker batch. `SafetyCopiesView`: one line in `rowTitle`. `WeekBoard` `DayColumn`: `TuneUpDayMark`. `GarminReader.keyChanged`. `AMSWorkoutSyncApp`: the debug-screen hooks of each lane.
* **Words in the app.** What's new has "2.18 (94)". How this works changed in Today, On a session's page, Changing the plan, Your zones, Your race page, Progress, Claude built in, What this app does not do and Signs in this app (four new paragraphs).
* **Tests.** Data: `PlanMaker30Tests` (13), `Tuning30Tests` (20), `Score30Tests` (5), `Raceplan30Tests` (8), `Raceweek30Tests` (8), `Coach30Tests` (13). Screen tests were written and compile (`PlanMaker30UITests` 5, `Tuning30UITests` 5, `Score30UITests`, `Raceplan30UITests` 3, `Raceweek30UITests` 5, `Coach30UITests` 4); none was run by the lanes.
* **Known risks and unproven.** Nothing was seen on a screen by the lanes; the looks, the line drawings and the sizes are unproven. Real Garmin answers are unproven for: `avgPower` on runs, pool lap shapes, treadmill power, `hrTimeInZone` for every sport, the multisport child list (the run child is assumed to be "running"), the age field. Real Claude image answers and the cost "about 3 cents" (frames at 768 px; the price was not checked). The forecast's sensible times on real data, and the bike sections. Plan maker: the switch's speed with a 500-session plan and about 40 shelf writes on a draft save; the rule book treats app-made bikes as the third-ride slot and has no week caps for new weeks, so suggestions on a switched plan are untested; the draft's tests are sessions only (no new test-result blocks). Zones: `BookMerge` joins test lists by name, so Undo on other devices relies on the shelf list `tuning/zones-undone`; the tuned card does not count toward the daily cards' 2-a-week. Race week: a test week is known only from the plan's weeks' test flag and sessions titled "test"; a tune-up has no pacing page of its own and no month-grid mark. Block intro: the plan's real phase names are assumed to start with Base, Build, Peak, Taper or Post; an easy-week intro shows only when a week is tagged easy and does not start a phase; the fixture has no phases.

## New in 2.24 (104) — Home Screen actions (29 Nov 2026)

- **Before.** Pressing and holding the app's icon on the Home Screen showed only the system's own items (Edit Home Screen, Share App, Remove App). **Now.** A menu of up to four actions of the app opens above them, on iPhone and iPad, in this order.
- **1. Today's session.** Title "Today's run": the sport of today's first session still to do, lower case (swim, bike, run, strength, mobility and so on). Grey second line "45 min · Easy run": the length, a dot, the session's title. When today's session is done the second line reads "Done"; when marked missed, "Missed". On a rest day the title is "Today" and the second line "Rest day". With nothing planned, "Today" and "Nothing planned". Mark: the sport's own hand-drawn mark (`qa-swim`, `qa-bike`, `qa-run`, `qa-strength`, `qa-mobility`), else the Today mark `qa-today`. Tap: `amsworkoutsync://session/<key>` opens that session's page, or `amsworkoutsync://today` when there is no session.
- **Which session is picked.** The first of today's sessions still to do; if none is still to do, the first that is not a rest day; if none, the rest day.
- **2. Mark run done.** Title "Mark <sport> done" (like "Mark run done"). Shown only when the app could log today's session as planned right now: it is today, not done, not missed, not a rest day, has a planned length, and this device may log. Second line "45 min, as planned". Mark: the tick `qa-check`. Tap: `amsworkoutsync://done/<key>` logs the session as planned, by the same safe rule as Deck Mate's key, and opens its page, where it can be undone as usual.
- **3. Sessions.** Second line "Tomorrow: Run, 45 min" or "Tomorrow: Rest day"; no second line when nothing is planned tomorrow. Mark: the plan mark `qa-plan`. Tap: `amsworkoutsync://sessions` opens the Sessions tab (on iPad, the Sessions row).
- **4. Body.** Second line "Body Battery and sleep from Garmin". Mark: the Body heart with the pulse line `qa-body`. Tap: `amsworkoutsync://body` opens the Body page.
- **Marks.** Nine template images in the asset catalogue (`qa-today`, `qa-swim`, `qa-bike`, `qa-run`, `qa-strength`, `qa-mobility`, `qa-check`, `qa-plan`, `qa-body`), made from the tri marks of the AMS Icon Library, so the system colours them.
- **Where it is built.** Core `HomeActions.items(note:)` builds the items from the same TodayNote the app writes for Deck Mate and PARAGON. The items are set whenever that note is written: when the app opens, the plan changes, a session is logged, and at midnight. The actions appear after the app has been opened once after the update.
- **Mac.** The Mac has no Home Screen, so nothing changes there.
- **Words in the app.** What's new has "2.24 (104)". How this works: one new lines-only part, "Home Screen actions" (id `home-actions`), placed after "Keys, Siri, calendar and sharing". Signs in this app: the line for the green tick now says that on Mark done, in the Home Screen menu too, it is the action that makes it done; the tick still means done and nothing else.
- **Current state, in short.** Everything else is as in 2.23 (103).

## New in 2.23 (103) — where the new year starts (29 Nov 2026)

- Asked on 29 Nov 2026: "Could we somehow indicate where the new year starts?" The owner picked two of three options from a picture. Chosen: a year strip under the season bars, and year headings on Year. Not chosen, so not built: a dashed line through the bars.
- **Season bars, before.** Nothing showed where the year changed; only the titles of the month cards on Year carried the year. **Now.** Under the block names (`names(data)`) sits a thin year strip whenever the season crosses a new year: at the left the first year (like 2026) in grey, a thin line running along, and at the exact place of 1 January a short tick (white by night, dark by day) with the new year (like 2027) beside it in bold. It shows on Week, Month and Year (iPad and Mac). A season inside one year, or one that starts on 1 January, shows no strip.
- **Core.** `PlanOverview.newYears(barMondays:)` returns, for each 1 January inside the bars, (bar index, day inside the week with 0 = Monday, year). It returns none when the season starts on 1 January.
- **SeasonView.** `yearStrip` (accessibility identifier `season-years`) is drawn under `names(data)` only when there is at least one new year. The tick's x = bar index × (bar width + gap) + bar width × day ÷ 7.
- **Year view, before.** All month cards ran on in one grid. **Now.** `YearView` groups the months by year, with a heading per year ("2026", "2027"; identifier `year-heading-<yyyy>`) in the plan's blue, bold; January starts on a new row under its year's heading. The headings show only when the months span more than one year; a season inside one year shows none and looks as before.
- **Test.** Data test `testTheNewYearStartsInsideTheWeekThatHoldsFirstJanuary`.
- **Words in the app.** What's new has "2.23 (103)". How this works: one new line in Plan: Week (the year strip) and one in Plan: Year (the headings); no circle or picture mark moved. Signs in this app: one new sign, the tick with a year in the strip under the bars (a new year starts here, on 1 January).
- **Current state, in short.** The season bars (Week, Month, Year) carry the year strip when the season crosses a new year; Year groups its month cards under a heading per year in that case. Everything else in the Plan page is as in 2.22 (102) and 2.21 (101).

## New in 2.22 (102) — How this works as pictures and short lines (28 Nov 2026)

- Before: 38 parts of long paragraphs (375 paragraphs). Now: 31 parts — 25 with one picture of the real screen and 6 with lines only (What this app is, Your two neighbour apps, Keys/Siri/calendar and sharing, Where your things are kept, What this app does not do, Signs in this app). Each part: a title, one picture, 3–7 lines of one sentence each. The parts, in order: What this app is · Today · Today, further down · Suggestions and away · Stop sign, I'm ill, Something hurts · A session's page · Logging the details · A done session · After a session: from your watch · The Sessions tab · Extra workouts · Plan on iPad and Mac: Week · Plan: Month · Plan: Year · Body · Progress · Your zones · Your race page · Shoes and bikes · Settings · Garmin · Claude · The same plan on all your devices · How your plan is kept safe · Plan maker · Reminders · Your two neighbour apps · Keys, Siri, calendar and sharing · Where your things are kept · What this app does not do · Signs in this app.
- Pictures are the real screens with the invented plan (`UITests/Fixtures/plan.xlsx`, the day 2026-09-16) and the DEBUG picture switches, never real data. They come in day and night; the guide shows the one that matches the device's look.
- Made by `tools/guide-pictures.py` on its own simulators (iPhone 17e, iPad Pro 13-inch (M5)), cut to the part, saved as `App/Resources/Guide/guide-<name>-day.jpg` and `-night.jpg` at 2 pixels a point. Run it again after a screen changes.
- Busy pictures carry numbered circles (dark circle with a white ring by day, white circle with a dark ring by night); the lines start with the same number. Circles are placed in points of the picture (`GuideMark(n, x, y)` in `App/Sources/GuideContent.swift`; the pieces are in `App/Sources/GuideKit.swift`; `AMSWS_GUIDE=1` opens the page, `AMSWS_GUIDE=<part>` opens it with that part big).
- Under each picture sits a small capsule "Tap to see it bigger". A tap on the picture or the capsule opens a sheet: the part's title, the picture as wide as the sheet allows (up to 1.5 × its real size), pinch or double-tap to zoom in, the circles stay on their places, the lines under it, and Done (Escape with a keyboard).
- Signs in this app: before 30 groups sorted by version, now 12 groups sorted by part of the app (Fixed meanings · Pages · Colours of the sports · Buttons · Today · Suggestions · A session · Plan on iPad and Mac · The sync dot · Body · Progress · Race, plan maker and other cards), each line "sign: meaning". New sign: the numbered circle on a guide picture. Every mark and colour kept; signs that are only words on the screen (grey lines like "Waiting to sync", "Claude is resting…") are in the old text below.
- Bigger view: on iPhone (compact width) a sheet at full height; on iPad and Mac (regular width) a full-screen cover, because a form sheet there is no bigger than the picture on the page. A phone picture leaves its lines beside it when the screen has 340 points to spare, and is then sized to the screen's height.
- The "Tap to see it bigger" pill is the part's colour on a pale fill of the same colour (like the app's other small pills), never full colour, so it is not mistaken for a main button. Part headings take the colour of their part of the app (Today green, sessions and plan blue, Body raspberry, Progress and Signs purple, race red, plan maker amber, settings slate).
- Plan pictures (Week, Month, Year) use an invented 30-week season that the picture tool makes on the fly (`make_season` in `tools/guide-pictures.py`: phases Base, Build, Peak, Taper, Race, Post-season; an easy week every fourth; race Sun 14 Mar 2027), because the fixture plan is two weeks long. Every picture is started fresh for each look (day, night) with a fresh iCloud stand-in folder: a page opened by day did not always redraw when the look changed (the iCloud page stayed light), and a second start on the same folder showed "Two different plans". Invented weather (`AMSWS_FAKE_WEATHER=1`) keeps the location question off the pictures; on a new simulator grant location before the first start.
- Identifiers for tests: Settings row `settings-how-it-works`, the page `guide-page`, a picture `guidePicture-<name>`, the sheet `guideViewer`, its Done `guideViewerDone`.
- Every paragraph of the old guide moved word for word into the section below, so nothing is lost.

## How this works — every detail (the guide text up to 2.21 (101), moved here word for word in 2.22)

### What this app is

This app is called AMS Triathlon Training; under its icon on the home screen it reads Triathlon. It used to be called Workout Sync. It is the same app with the same data, and there is nothing to set up again.

Your training plan lives in this app, on your iPhone, iPad and Mac. It used to live in an Excel workbook in Dropbox. Where the plan lives says how it moved in, and what is left of Excel.

Five tabs along the bottom: Today, Sessions, Body, Progress, Settings (before 2.6 four, without Body). Each has its own colour and a fifth of the bar to itself: the one you are on is that whole fifth in its colour. Swipe between them or tap one. Tapping the tab you are already on comes back to that tab's first screen, whatever you had opened.

That is the iPhone. On an iPad, and on a Mac, the bar along the bottom is a list down the left side instead: Today, Plan, Sessions, Body, Progress, Settings. The part On iPad and Mac, further down, says what is different there. The same plan shows on all three; The same plan on all your devices tells how.

Every page under Settings (Garmin, Claude, The plan moves in and the others) has the same small centred title. On this page, each part's name is a real heading: larger, bold and green.

### Where the plan lives

Your plan lives in this app. Until 2.0 it lived in an Excel file in Dropbox. An iPhone that still reads that file shows Move the plan into this app in Settings → Your plan; the rest of this part is for that case.

To move it: Settings → Your plan → Move the plan into this app → Start. Then tap Take the plan in and count. The app reads your Excel file afresh and counts the plan twice: as Excel has it, and as the app holds it.

Excel and the app, side by side shows both counts for sessions, training, rest days, done, missed, still to come, extra workouts and minutes. Green same means they agree. Red differs means they do not. Month by month shows the same for each month.

Looked odd in the file lists strange things, such as a pace that cannot be or a session on a rest day. They are taken in as written. Correct them later with the pen.

When all is the same, the page says Everything matches. and shows the button Make this app the plan's home. Nothing is saved until you tap it. Entries still waiting for Dropbox must be sent first.

After the switch, logging, Missed, Move, Swap, extra workouts and How hard was it? are saved in the app at once, also without internet. Nothing is written into your Excel file any more. It stays as it was, and whatever you change there, the app does not see.

Settings → Your plan then says Lives in this app, with the day you moved it. On an iPad or a Mac with iCloud off it says Lives in this app — iCloud is off.

Safety copies: the plan as it was at the start of each day the plan changed, kept for 30 days. Settings › Your plan is safe › Safety copies lists them and puts one back; see How your plan is kept safe.

Spreadsheet copy: Save a copy now makes a spreadsheet of the plan as it is today, to keep or send. The app also makes one about once a week, in Files → On My iPhone → Triathlon, and keeps the newest eight. It checks each copy against the plan first. A copy does not change after it is made.

Copy in Dropbox: while Dropbox is connected, your iPhone also saves the plan there as a spreadsheet named Triathlon plan from the app, beside your Excel file. It is written a little after each change and never read back. Only the iPhone writes it: an iPad or a Mac never does, so three devices cannot overwrite one another's copy. Settings → Your plan → Copy in Dropbox says when.

Going back: for three weeks, the red button Go back to Excel writes the plan as it is now into your Excel file in Dropbox. Excel is then the plan's home again. If that file changed in the meantime, the app refuses and does nothing. Going back is offered only once iCloud has checked whether an iPad or a Mac uses the plan too; until then a grey line says so. If the plan changed while the spreadsheet was being prepared, nothing is written and the app says so; try again. After three weeks the button is gone; the spreadsheet copies stay.

From 2.2 the plan can be on your iPad and your Mac too. The plan has to live in the app on your iPhone first: until you have moved it in, there is nothing to share. Once it has, it goes to your own iCloud by itself and your iPad and Mac fetch it. Going back to Excel stays possible for three weeks, but not once an iPad or a Mac is using the plan, and not until iCloud has checked whether one is; then the way out is a spreadsheet copy. See The same plan on all your devices.

Once your iCloud holds a plan that was moved in on another device, the page The plan moves in, on an iPhone that is still on Excel, says so and shows the green button Use the plan from iCloud instead of a second import. It brings that plan here, so the iPhone shows the same plan as your other devices, and anything still waiting on the iPhone is written into it. Your Excel file is not changed.

### The same plan on all your devices

Your iPhone, your iPad and your Mac can show the same plan, everything you log and change, and your answers to How do you feel? and How hard was it? It goes through your own iCloud, in a folder that belongs to this app. Nothing is sent anywhere else, and nobody else can see it.

An iPad or Mac that once opened the old Excel file (before the plan moved into the app) takes the plan from iCloud by itself as soon as it is there, and stops showing the old file (since 2.4.1). You do nothing for it. An iPhone that is still on Excel is asked first, on the page Move the plan into this app.

Each device keeps its own full copy of the plan and works without internet. When a device has iCloud, it meets the copy there: it puts up what is new here and takes down what is new elsewhere. This happens when you open the app, a moment after you change something, and about every half minute while the app is open.

When two devices changed things while they were apart, they are joined, and nothing you logged is lost. A session has two sides: the plan side (the day, the sport, the words, the length) and the log side (what you recorded). Each side comes from the device that changed it last, so a change of plan on the iPad and a log on the iPhone both stay. A session is taken out only when somebody took it out on purpose. Even then a session you logged comes back: when you logged it after it was taken out, or when you logged it on a device that had not yet heard that it was taken out. Changes to the plan then has a line that starts with Came back, and says which of the two it was: logged after it was taken out, or logged on another device before it was taken out. A file that is missing, or still on its way from iCloud, is never read as an empty plan.

A device waits before it meets the others for the first time. It asks iCloud what is in the folder and waits for the answer, up to 20 seconds, because a plan that is on its way can look as if it were not there, and a device with an old plan of its own must not put that plan beside the real one by mistake. If no answer has come after 20 seconds, the dot says On its way and nothing is sent. The same happens when your other devices already use a plan that has not reached this device yet: Settings → iCloud says Your plan from your iPhone has not reached this iPad yet. Nothing is sent from here until it has.

Before this device takes in anything from the others, it keeps a copy of its own plan as it was. These copies are listed in Settings › Your plan is safe › Safety copies, newest first, each with the day and the time and the words before your Mac's changes came in (or your iPad's, your iPhone's, or your other devices'). The newest 20 are kept. The copies made when a meeting took something out of this device's plan are counted apart, so a run of quiet meetings cannot push them out. If there is no room for the copy, nothing is taken in and the dot says so.

When a meeting took something out of the plan on this device, the dot stays green but its words change from Same on all devices to what happened, like 2 things were taken out by your Mac — see Safety copies (1 thing was taken out by your iPhone when it is one). The words stay until you have looked: opening Settings → iCloud or Settings › Your plan is safe › Safety copies is enough. Then the dot goes back to Same on all devices.

Your iPad or Mac opens the app for the first time: it has no Excel and no Dropbox, and nothing to choose. Today says in one line, beside a coloured dot, what it is waiting for, and when the plan has arrived it says Plan from your iPhone and a count of sessions (rest days are not counted, as on the Sessions tab), then opens by itself. An iPad or Mac that still shows the old Excel plan never logs into it; Today there says, in grey, The plan is on its way from iCloud, and the device takes iCloud's plan by itself. If the plan on your iPhone is still in Excel, it says so and tells you where to move it in. If you have not opened the app on your iPhone yet, it says that.

Settings → iCloud is the first row under Your plan. It shows the dot with its words, when the devices last met, Sync now (not shown while iCloud is off), Your devices (each iPhone, iPad and Mac with when it was last seen and its version, in a box as wide as the cards around it), What is shared, and Copy from before iCloud. The same dot, with its words, sits at the foot of the side list on iPad and Mac.

The dot always comes with its words, and the words say which: green, Same on all devices; amber, On its way; grey, iCloud is off (or this device is not signed in to iCloud); red, a problem, and the words say what. Nothing is ever changed on a device because of a problem.

If your iCloud holds a plan from a second, separate move into the app, the app does not join them. Settings → iCloud shows both side by side, On this iPad and In iCloud, from your iPhone, each with its number of sessions (rest days not counted), what is done and the last change, and under each the button Use this one. Choosing the plan on this device keeps it, and the plan from iCloud is put aside. Choosing the plan from iCloud first asks Use that plan here? and says in words what each plan holds and that the plan on this device will be replaced. Cancel changes nothing; the red button Use that plan here takes it. Either way, the plan that is not kept is listed in Settings › Your plan is safe › Safety copies, where it can be put back. Putting one back makes iCloud ask again which plan to keep.

If a device's clock is behind, the iCloud page says so in red. Set it to the right time, so that the newest change always wins.

What stays on the iPhone: Dropbox and its copy of the plan, the Training calendar (it appears in Calendar on your iPad and Mac through iCloud). Apple Health starts on the iPhone: a Mac has none, and an iPad shows Connect in Settings → Apple Health as well. Health's numbers from your iPhone are shown on iPad and Mac with where they came from, in grey, like from iPhone, as of 07:12. Photographs, the Garmin key and the safety copies stay on the device they were made on. The spreadsheet copy in Dropbox is written by the iPhone only.

Getting back: every device keeps the plan it had before it first met iCloud, for good. Settings → iCloud → Copy from before iCloud has a Share button for it. Safety copies, on each device, also list the copies kept around iCloud (see How your plan is kept safe), and spreadsheet copies still work as before.

If a device runs an older Triathlon than the plan in iCloud, it says Update Triathlon on this device and changes nothing. Update the app in TestFlight, then open it again.

From 2.3, what stays on each device and is not shared through iCloud: the notes about suggestions (the cards and your answers to them), the Claude key, its switch, its month count and its log, and the notes passed to and from Workout Companion and Magic Morning. A change you take from a suggestion is a change to the plan, and that is shared like any change. Stop sign and I'm ill are shared too, in a small note of their own beside the plan: a Stop sign tapped on your iPad pauses your iPhone as well, as soon as both have met iCloud.

### Notes that travel beside the plan

From 2.8 the app keeps a second small file, kept apart from the plan, for things that are not the plan: your favourite sessions, your away period, the notes beside a log, the gear you run and ride on, and your race page. Before, a thing like that would have stayed on one device.

How it travels. This file lives in your own iCloud, beside the plan, the diary and the pause. Every device meets it whenever it meets the plan: when the app opens or comes to the front, every half minute, after a change and when it goes to the background. Where iCloud is off, it stays on that device. Each thing is its own entry, and when two devices change the same entry the newer one wins whole, so edit one thing on one device at a time. A thing you take away is taken away everywhere. An entry a newer version of the app wrote is kept as it was, never mended or thrown away.

The plan comes first. It is met after the plan, so it can never hold the plan back, and nothing on it changes your plan.

What follows you between devices: favourite sessions, away, the notes beside a log (brick times, Stomach OK?, niggles, open water), shoes and bikes, and the race page (your times, fuel plan, kit list). What stays on one device: the reminders and their times, the weather switch, your weeks with Claude and your last questions, the key and the cost count of Claude, and the lists of Spotlight. Each part below says which it is.

If this file cannot be read on a device, it is put aside under a new name, the file starts empty and the app opens as usual. A file that merely cannot be read right now (for example on a locked device) is not put aside: nothing is written and the read is tried again. When a change cannot be kept, an alert says Not saved. It is not in the safety copies and not in Go back to Excel. Real iCloud meetings of two devices could not be tried before this release.

### Today

The week strip is one column a day, one bar a session. A solid block is recorded, a lighter block of the same colour is still to do (a little brighter at night, so the sports can be told apart; the sign is the same), hatched is marked missed, dotted is an extra outside the plan. The rest day is a flat line. Tap the card for the key. The small Key button on the card, and Settings → Colours and shapes, show the same key.

A done session carries a small green tick in the corner of its bar. An extra carries the same tick in a paler green: it is something you did, and it is not part of the plan.

The hours stand directly under the title This week, on the left (3h 00m of 4h 00m, or 4h 00m planned), and the bar keeps the right side. Beside the hours, a hairline: how much of the week's planned time is recorded, and a faint notch marking where the week stands once tonight is done.

Under it, one block for every quarter hour of extra activity that counts as training, every fourth in amber: each amber block is one hour. Extras are never counted in the week's hours.

From the top of Today: the morning line, How do you feel?, a suggestion card when there is one (see Suggestions by the rule book) or one grey line if suggestions are paused, the This week card, today's sessions, today's extras, anything behind you that was never recorded, tomorrow on its own pale blue ground, and last, tomorrow (from 2.35 (115) no Not well? pill at the foot; Unwell is the first face of How do you feel? and opens the plate). The plate is a small plate with Stop sign and I'm ill, each with one line saying what it does. Tap a session to open it. On a first run with no plan there is no week card and no session, only one grey line: No plan yet — Settings → Your plan brings it in.

A rest day carries a small moon. The green tick means done and nothing else.

Each morning, under the green heading, a small card asks How do you feel? Five faces, a word under each: Bad, Tired, OK, Good, Great. One tap, once a day. Your face is kept at once. Since 2.10 the card then stays for a moment with Anything to add?, a field (A few words, like slept badly or sore legs) and two buttons, Save in green and Skip (Escape on a Mac); once you tap either, the card is gone until tomorrow. The morning line shows Feeling good (or the word you chose), and your comment, if you wrote one, shows under it in grey, in quotes. A tap on the comment opens the card again to change it. The comment is kept in the diary and goes to your own iCloud with the answer, so your iPad and your Mac show it; it is never written into the plan or your Excel file, and it leads to no advice. An answer given in Magic Morning or Workouts has no comment here. Tap that word to change it, if you gave the answer here. The answer is never written into the plan. It is kept in the app's diary and goes to your own iCloud, so your other devices show it. If you already answered in Magic Morning or Workouts, the card is not shown and a line says Feeling good — from Magic Morning, with a grey line under it: Answered in Magic Morning — change it there. Since 2.4 your iPad and your Mac say the same, because the answer now carries where it came from (see Your two neighbour apps). That grey line has a line of its own: when Garmin's numbers show as well, they stand on the line below it, never under it or on top of it. With suggestions on, the rule book reads your answers: two poor mornings in a row (Bad or Tired) can bring a card. Nothing else on Today reacts to it: no score.

With a Garmin key saved (Settings → Garmin), a second line sits under the morning line, with Garmin's numbers. See Morning numbers from Garmin. When the figures do not fit one line, the line breaks between two figures, never after a dot. On an iPad or a Mac, when the Health numbers are your iPhone's, a small grey line under the morning line says so, like from iPhone, as of 07:12.

New in 2.8, from the top: when you are away, one grey line under the heading (see Away). Then the morning and the suggestion card as before, and then today's session cards. Directly under them, so that today's session stays near the top: on Sunday evening a blue card for next week (see Reminders); The way back, when a stair is shown (see below); and on Sunday evening and Monday your week with Claude (see Claude built in). Under an outdoor session of today, a grey line with the weather. Above Tomorrow, the Week so far strip.

Weather and daylight. Under today's session, when it is outdoors, one grey line, like 11° · feels 7° · breezy 5 m/s · rain likely 15–16 · Light until 16:12 (invented). Before sunrise it says Light from 08:05; after sunset the daylight part goes. When the line does not fit on one row it breaks into two lines, with no dot left at the start of the second. Outdoors means run, bike, brick, race, an open-water swim, a hike or a walk; a pool swim, strength, mobility, rest and anything with indoor, turbo or treadmill in its words get no line. The hours it speaks of are the plan's start time when a column called Time, Start or Uhrzeit holds one (and the plan's length after it), otherwise the daylight hours. It is only a line: it changes nothing and suggests nothing.

Where it comes from. The weather is asked from Open-Meteo, the same free service AMS Packing uses, with no key. The place is your phone's, rounded to a tenth of a degree, asked with the reduced accuracy of iOS and only while the app is open. The first time Today shows an outdoor session with the switch on, iOS asks Allow while using the app. Said no, or no network: the line is simply not there. The answer is kept for an hour. Settings → Weather → Weather and daylight on Today switches it off (it is on by default; the switch is kept on this device). Daylight is worked out for the phone's own time zone. Garmin is not used for this.

Week so far. A card above Tomorrow: for each sport the plan has this week, its mark and name, and beside it the time done of the time planned, like 1h 20m of 2h 30m, with one slim bar. The done part is the sport's full colour, the rest pale. The figures are those of the Plan page; extras that count as training add to what is done, never to what is planned, and only for a sport the plan has that week.

Extra workout pill (moved in 2.19). The small + Extra workout pill sits on a line of its own directly above the Week so far card, at the right. Before 2.19 it sat at the end of the Tomorrow line, so it was missing on a day with no Tomorrow line. Now it shows on every day. It is the same pill and opens the same page: Add one, then Extra workouts says more.

The way back. After an illness the rule book already brings you back in steps. Now they are shown as a small staircase, The way back: Rest, Two easy days, Week 1 back (half, all easy), Week 2 back (three quarters) and Back on your plan; after a cold, easy and shorter first, then the weeks (only when you were out seven days or more). The step you are on is filled green, steps behind you carry a tick, steps ahead are pale. The words are the rule book's own sentences; the rule book gives no minutes, so none are shown. While you are still ill, the stairs ahead show their lengths, not dates. It shows on Today while the grey ladder line shows and in the week after, and on the I'm ill page. It only shows what the rule book does: it changes nothing.

A line on every session. On a session's card for today and on its page, under the title, one grey line starting Why:, with the purpose of that kind of session in one sentence. See On a session's page.

New in 2.18, Next week, tuned. From Sunday, once Sunday's sessions are logged or marked missed (or from 17:00), and through Monday until you answer, an indigo card sits directly under the Sunday card: NEXT WEEK, TUNED, 3 changes to next week, up to three lines (Tue run: 60 → 50 min, Wed run → easy, Sun bike: 100 → 110 min), a Why: line, and two equal blue outlined buttons, Take it and Keep my plan. Take it changes next week in one save; Changed — Undo stays for the rest of the day and one Undo takes everything back. Keep my plan puts the card away. When nothing needs changing, one grey line says Next week stays as planned. The rule looks at sessions that felt harder than planned, mornings you answered Bad or Tired, and Garmin's load of 7 days against 28 days. Sleep is never read. It cuts by 10 or 20 percent in 5 minute steps, or lets the long ride and long run grow by 10 percent when everything went as planned; it never touches tests, simulations, the race, anything done, missed or past, and never moves a day. No card in a pause, an illness step or race week.

New in 2.18, Zones that keep up. Under that card a fuchsia card, ZONES FROM YOUR SESSIONS, offers new numbers between tests. The same card is at the top of Settings → Your zones. Your zones, below, tells how.

New in 2.18, a new block. On the first three days of a block a green card, New block: Build 1, says WHAT IT IS FOR, WHAT WILL FEEL DIFFERENT and ONE THING TO WATCH, in a few words each, written into the app from the rule book. Got it puts it away for good. To read it again, tap the block's name under the season bars on the wide Plan page, or open This block on any session's page.

New in 2.18, race cards. A red Tune-up race card (until you answer it, see Your race page), the card Race week · 5 days to go in the last 7 days before the main race or a tune-up, and the card Race report for 7 days after a race. Each opens its page. The Garmin numbers for the score and the fitter card are on a session's page and on Progress.

### Reminders

Settings → Reminders has three notices, all worked out on your phone from your plan, with no server and nothing sent anywhere. All three are off until you switch one on; iOS asks for permission the first time. Each has its own time. Nothing is sent while the Stop sign or I'm ill is on, and the notices are laid again whenever the plan or a pause changes and whenever the app comes to the front.

Evening reminder (default 20:00). Says what tomorrow holds: Tomorrow: Run · 45 min easy, or Tomorrow: Swim 40 min · Strength 30 min, or Tomorrow: rest day. Seven evenings are laid ahead. A tap opens Today.

Sunday card (default 18:00, its own switch). A notice, Next week: 7 sessions · 8h 40m (invented), and on Today, directly under today's session cards, from that time until Monday 08:00, a blue card, NEXT WEEK, with the count, the total, the phase's name and the letter E (easy week) or T (test week) where it applies, and a row for each session: weekday, sport badge, title and length. The small Close button puts it away until next Sunday. The card shows only while the Sunday switch is on.

Missed session (default 08:00, its own switch). Asks Yesterday's Run was not logged, with three buttons: Skip it (marks it missed), Move to today (left out when the app cannot change the plan here or the rule book has a grey remark on it) and It is done (opens that session with its log form). Up to three sessions are asked each morning, one notice each. Only yesterday is asked about.

The three buttons open the app first, so that the plan is loaded; if the plan is not there within about eight seconds, or the session was logged or marked in between, the app opens on that session instead and changes nothing.

The page has a Send a test now button (full green), a short line for what each notice sends, and, when iOS has refused, a calm line with Open iOS settings. Cancel and Save, Escape is Cancel.

On this device only. The switches, the times and the closed Sunday card are kept on each device by itself, so the iPad can stay quiet while the iPhone speaks. Not tried on a real phone before this release: a real notice, its three buttons, and opening a session from a cold start. A tap on a notice opens a session on the iPhone layout; on an iPad or a Mac it only opens the app (Skip it and Move to today still work).

### Logging a session

The green Done button carries the planned length — Done · 1h 05m — and writes that length and the done mark, nothing else, for a session that went as planned. It sits in one row with Log details, Missed and Move, all the same size; Done is full green and the three beside it are outlined (before 2.5 all four looked equally light).

On a session you marked done with one tap, a small Fill from Garmin stays until your watch's numbers are in. It fills them from Apple Health, where Garmin puts them.

Once a session is done, the place where the Done button was holds a row of numbers, 1 to 10: How hard was it? 1 is very easy, 7 is hard, 10 is all out. One tap saves it into the plan's Effort box. That is the same box as Effort in Log details, so there is no new box and, in Excel, no new column. If you do not answer, it simply waits on that session: no reminder, no badge.

Log details opens the form: duration, distance, pace or speed, heart rate, effort, notes. A bare number in Duration means minutes; 1:15, 1h20 and 90min work too. A decimal comma is fine. The average heart rate box shows a grey example, like the other boxes.

On a session already recorded, a small round pen opens the form filled in — on the session itself, beside the figures, and on its row in the Sessions list, so a typo is mended without opening anything. Only the boxes you change are written — the button counts them. A session you have already recorded keeps its own record: Change (see Changing the plan) alters what was planned, the pen alters what you did. Missed and Move are gone by then; they no longer apply. What you wrote in Notes is shown under the session's figures, above the photographs.

From Apple Health: every workout Health holds for that day is offered at the top of the form, the one matching the session's sport first — whatever Garmin filed it as, it is there to use. Use (an outlined button, so that Save stays the one full-colour button) fills the time, the distance and the heart rate; the pace is yours to type from Garmin Connect, because Garmin does not pass it to Health. Nothing is saved until you press Save.

Settings → Apple Health says what Health is handing over today and yesterday. Both lists empty while your watch has something means the app is not being given it: open Health → your picture → Apps → Triathlon and switch the rows on. Stop switches the whole thing off.

Apple Health is read for two things: to fill the log form, and, on Progress, to find workouts that are in neither the plan nor your extras (a hike, the gym). It is only read. Nothing is ever written to Health.

### Notes beside a log

Four small extras can sit beside a session's log. They are notes: the plan, the log's own boxes and the way a session is saved are untouched. They are kept in that extra file, so they follow you between devices. They are written when you press Save on the log form, before the log itself, and taken away again if you clear them. If a note cannot be kept, nothing is logged and the app says Not saved. A second tap on Save does nothing, and notes alone never log the session.

Brick log. On a brick session the log form has three boxes under Notes beside the log: Bike time, Change-over and Run time. Bike and run take minutes or 1:10 for an hour and ten; Change-over takes minutes:seconds. When all three are filled and their sum differs from the length box, an outlined button offers to use the sum as the length. A done brick shows the three as tiles.

Stomach OK? On a session of 90 minutes or longer (planned, or as logged) three words, Fine, So-so and Upset, tap one again to take it away, and a line, What did you eat and drink?. The small button Fuel notes opens every answer, newest first, under a head card such as 12 long sessions · 9 fine · 2 so-so · 1 upset (invented). It only lists; nothing is advised.

Niggle?. On the log form and on a done session's page: where (Neck, Shoulder, Back, Hip, Thigh, Knee, Shin, Calf, Achilles, Foot, Other), which side (left, right, both, where a side makes sense) and one line in your own words, with Cancel and Save, and Remove when one exists. The page says: a note for yourself, not advice or a diagnosis. Progress counts them (see Progress). If something hurts, the Stop sign page is under Not well, the button beside the title on Today (2.53).

Open water. On a swim the switch Open water, then Wetsuit Yes or No, Water temperature in degrees and one line, Sighting and conditions.

On a done session's page the notes stand together under Your notes on this session, with a small Change notes button (and Niggle? or Change niggle). A chosen word is a full blue button; unchosen words are plain. Blue is the plan's colour; here it only shows which word you chose.

### On a session's page

A session of more than 90 minutes that is still to do carries one grey line under its figures: Over 90 minutes: eat and drink as you go — about 30–60 g of carbohydrate an hour. A strength session, to do or done, carries one grey line: After strength: a meal or snack with 20–30 g of protein within an hour or two. They are general habits of sport, written for everyone alike, and not medical advice. They are only text: they change nothing, ask nothing and are never counted.

A run or ride made of repeats, like 3 × 8 min at Z3, carries the Garmin card while it is still to do. Swims, strength, finished sessions and texts the app cannot read into steps have none.

Folded, the card is one line, Build it like this in Garmin Connect, with a small green button Show the steps (Hide the steps when it is open). The steps: open Garmin Connect, then More → Training & Planning → Workouts → Create a Workout; choose the sport; add a warm-up, a repeat with its effort and its recovery, and a cool-down; give it a name and save it. Copy the steps copies them as text, to paste into a note or a message.

Saved there, it stays in your Workouts list: copy it for next week and send it to your watch. The app itself sends nothing to the watch.

The lines and the card show whether the plan is in Excel or in the app.

New in 2.3 on a session's page: once a session is logged, Something hurts? may be asked once under How hard was it? (Calf, Achilles, Knee, Other, Nothing hurts). A strength session may carry the grey line Ticked from Workout Companion (from 2.16; the small green Log it and the line Done in Workout Companion at 07:40 · 35 min only show when the tick cannot happen by itself), and the small button Open Workout Companion. At the foot, the small pill Not well? (still there in 2.35 (115)). While you are paused or resting after an illness, the session says Paused or Rest — not until 48 h symptom-free. See Suggestions by the rule book, Stop sign, I'm ill and Something hurts, and Your two neighbour apps.

New in 2.8, on a session's page: under the title, on every session except a rest day, a grey footnote Why: with what the session is for, in one sentence (it comes from the kind of session, its sport, its length against the sport's usual, the phase and an easy-week tag; a kind the app does not know gets no line). Then, beside it, the word buttons Save as favourite and, on a swim, Pool card; on a strength session No-gym version; Repeat…; and, once done, the cards of From your watch on a done session and your notes. The parts below tell each.

Space is Done as planned on an iPad or Mac keyboard; see Search and print and Keys, Spotlight and Siri.

New in 2.18, the score. On a done run, ride or swim, with a Garmin key, one of three words in plan blue under the session's pills: On target, A bit hard or Too hard, and a grey line like 38 of 45 min in zone 2 (invented). It is the share of the session's time above the planned zone: up to 15 percent is On target, up to 35 percent A bit hard, more is Too hard. Time below the zone never counts against it. Less than 5 minutes in zones, a zone range (Z4–Z5), an effort-only session, a brick, strength, mobility and rest days get no score. It describes the session, not you, and changes nothing.

New in 2.18, run power. A run session shows a pill beside its zone pill, like Power 203–220 W, once a run power threshold is known (see Your zones). The zone sheet gets run power rows.

New in 2.18, drill cards. A row, Drill cards: Catch-up, Fist, under the session's words opens the matching cards on a sheet (Done or Escape closes). A swim that only says drill gets Drill cards: swim drills. Strength and mobility sessions find strength and mobility cards. The whole set is under Settings → Your plan → Drill cards.

New in 2.18, Swim video check. On a swim session and on the Drill cards page: choose a video, the app takes six still pictures, and, when you tap Send to Claude · about 3 cents, Claude writes three short tips, each with a link to a drill card. It needs your own Claude key (Claude built in). The video never leaves your device; only six stills go to Anthropic; the stills and the video copy are not kept. Earlier checks are listed by day, tips only.

New in 2.18, This block. A row, This block: Build 1 — what it is for, opens the block intro again (see Today).

### The Sessions tab

Four lists — Upcoming, Done, Missed, All — each with the number of things in it, and under them one bar for the whole plan: solid recorded, hatched missed, light still to come. The words and the bar stay at the top while the list scrolls under them, so choosing another list never means scrolling back.

Sessions and extra workouts are listed together under Done and All, each on the day it happened.

No number here counts rest days (since 2.4; before, Upcoming and All counted them). A rest day is not a session to do. The lists still show rest days, without an empty pill. All is Done plus Missed plus Upcoming, and the bar above shows the same three.

### The pool card

On a swim session's page, the button Pool card opens your set in large type for reading at the pool side. At the top, Whole set 1,500 m (invented); under it one row for each step, like 4 × 100 m · rest 20 s · Z3, with the section's heading (Warm-up, Main set, Cool-down, Technique) above. The row you are on is filled in swim blue. Large Back and Next buttons move along, Done closes it, and the screen is kept awake while it is open and freed again when you leave.

The app reads the usual ways a set is written: 4x100, 4 × 100m, 200 easy, rest 20s, Z3, steps joined by +, then, commas or new lines. What it cannot read stays as a row of its own, unchanged, so nothing is lost; a distance written like 1.5 km also stays as an unread row. The steps come from the session's sections, and from its title when the sections hold no distance. The card only reads; it changes nothing. Nothing is stored.

### From your watch on a done session

With a Garmin key saved, a done session's page may show three more cards, between what you did (and your notes) and the photographs. All three are read from Garmin and only shown; nothing is written to your plan or to Garmin.

From your watch. The route as a line in the sport's colour (not for a pool, an indoor session or one without a track) and the pulse curve with Average 138 · Highest 156 beats (invented).

Laps. A table: Lap, Distance, Time, Pulse, and km/h (Garmin's own average speed) and Watts only when Garmin gave them. No pace is worked out here. The first twelve laps show, then a button, Show all 27 laps.

Last time. A card, Last time · Wed 16 Sep, setting this session beside the last time you did the same kind: Length, Distance, Average pulse and How hard, each as now ← last time. The same kind means the same sport and the same title, ignoring capitals, punctuation and spacing. This card needs no Garmin key: it uses your plan only. The arrow ← means last time, and the card says so.

Garmin's answers are kept on this device only, under the app's files, and forgotten when you change the key. The three Garmin answers (the list of activities, the recorded file, and the lap list) are guessed in shape from Garmin's own service and could not be tried against Garmin before this release; a missing piece simply does not show.

### Favourite sessions and repeating

Favourites. On a session's page, under its title, the word button Save as favourite keeps its sport, title, purpose, length and zone, with no day and nothing logged. Once kept, the place reads In your favourites. The list holds 40; when it is full a red line says so and asks you to remove one in Settings first.

On the New session page, at the top, a block Your favourites with one tile each (sport mark, title, length). A tap fills sport, title, length, zone and purpose; the day and Key session stay as they were, and everything can still be changed.

Settings → Your plan → Favourite sessions lists them with a handle of three lines at the left of each: put your finger or pointer on it and drag to arrange (there are no arrows). Rename opens a small Cancel/Save box; Remove asks Remove this favourite?; on an iPhone the question shows the red Remove only, and a tap beside it keeps things as they are. Done closes the page (Escape on a Mac). VoiceOver has Move up and Move down. Favourites follow you between devices.

Repeat a session. On the New session page the row Repeat reads Does not repeat or Every week until, with a date (eight weeks by default, never past the plan's last day). Under it the page lists every day it will add, like 7 sessions: Thu 3 Dec, …, and what it leaves out in grey words: a day that already holds a session of that sport and title, race week, or a day outside the plan. The rule book's grey remark appears if there is one; it never blocks. Save adds the session and its repeats in one go. On an existing session, Repeat… opens a small page with Add N sessions.

In Changes to the plan the repeats of one go are one entry, N sessions: title, with one Undo that takes each of them out again. Sessions you have logged, marked missed or that wait to be written since then stay, and the question says so. A second tap on Save adds nothing twice. Thursday rides are untouched.

Not tried with a real finger or pointer before this release: the drag in Favourites.

### On iPad and Mac

On an iPad, and on a Mac (where the app is installed from TestFlight and runs as the iPad app), the tabs are a list down the left side: Today, Plan, Sessions, Body, Progress, Settings (before 2.6 without Body), each word in its own colour. The app opens on Today. Tap a row to go there; tap the row you are already on to come back to its first screen. On a Mac, Command and 1 to 6 choose a row, and Escape is Cancel on every page that has Cancel, the Move page too (before 2.5 not there). At the foot of the list the sync dot says, in words, whether the plan is the same on all devices.

Today, Sessions, Body, Progress and Settings are the pages you know from the iPhone, in a comfortable width; on a wide window Progress puts its cards in two columns. Plan is new, and only on iPad and Mac. There is no separate Week page and no separate Season page: the week and the season are both on Plan.

Plan is one page with four parts. At the top, always, the season: one bar for every week of the plan up to the race. Under it, on one line, a switch with three words, Week, Month and Year, and at the right the buttons to move along. On a line of its own under them, always in the same place, what is shown (like Week 12 · Build · Easy week, or November 2026, or Season 2026–27) and its time, like 9h 30m planned · 4h 00m done; and three small green buttons to move along: Previous week, This week, Next week, or Previous month, This month, Next month (Year has none). Under that, the view you chose. And your numbers in a column: on the right of the view when the window is wide enough, and under the view when it is narrower.

The season bars: a taller bar is more planned time. The colour is the phase, cool early in the season and warm near the race, as on Progress, and each phase's name stands under its weeks in its colour. Every bar has its phase's full colour. An easy week carries a small letter E above its bar and a test week a small letter T; where the bars are wide enough, in a wide window, the whole words Easy and Test stand there instead. A clear outline stands round what you are looking at, its letter too: the week, or the weeks of the month, or on Year every bar of the season. When your plan goes on after the race, the outline on Year has no right side: it stays open, because the year goes on past the bars. A thin green line with the word Today stands where today is; it stops short of the week's letter E or T and goes on under it, so it never runs through the letter. The race's flag, with its name and date, stands at the right; the badge of a race day shows the same flag (before 2.4 it showed the general other mark), so the flag means the race everywhere. Tap a bar to open that week: the page switches to Week and shows it. The small line under the bars says so. With letters it reads E = easy week · T = test week · Tap a bar to see its week (it names only the letters that occur in your plan); with the whole words it reads just Tap a bar to see its week.

Week: the whole week in seven columns, Monday to Sunday, today's column a little different in colour. When the page is too narrow for seven readable columns, fewer show, the line above says swipe sideways for the other days, and the board starts where today can be seen. On an iPad held upright, where four columns fit but not seven, the week stands in two rows instead, Mon–Thu over Fri–Sun, so all seven days are in view with no sideways swipe. Each day's heading is on its own line, and Monday and the 1st of a month carry the month: Mon 22 Mar; the days between say Tue 23. A range like 95–105 rpm never breaks in the middle. Each session is a card: its sport's colour down the left edge, its name, its length, the green tick when it is done, the red word Missed when you marked it so. Tap a card to open the session. An extra you did sits under a thin line in its column, dotted, with the paler tick; tap it to open it.

Drag a session to another day, on Week and on Month: once the plan lives in the app, a session still to do can be picked up and dropped on another day. A rest day, a done session and a missed one stay where they are. While a session is over a day, that day gets a blue frame. The line Drag a session to another day says it is possible. For eight seconds the page then says what happened, like Long ride moved to Fri 27 Nov, with the button Undo. It is the same change as Change on the session's page with only the day new, so it is in Settings → Changes to the plan, where it can also be undone later. Nothing is dropped by accident: there are no arrow buttons, only the drag.

+ Add at the foot of each day on Week makes a new session on that day (the page New session, with the day already chosen). It needs the plan in the app, like + Session.

Month: the month as a calendar, one row for every week. At the left of a row: Week 12, Easy week or Test week where that is so, the planned time and, once something is done, the time done. Then seven day cells, Monday to Sunday. Today's cell says its number and Today in green; days of the months before and after are paler. Each session is a small chip like a week card: its sport's colour at the left, a short name, its length, the green tick, or the red word Missed. In a narrow cell, or when the weeks with full titles would not fit the height of the window, the chip says only the sport (Run, Swim); then the month opens with today's week in view. An extra's name has the chip's whole width and is not cut. A cell shows at most three chips; with more, the last line says +2 more, and a tap on it opens that day's week. Extras are dotted, with the paler tick.

Year: every month of the plan, first to last, as a small block with the month's name, its planned time and the time done, and a little calendar in which every day is a square in the colour of the day's main sport. Solid: recorded. Pale: still to do. Hatched: missed. An empty outline: a rest day. Race red: race day. A dark outline: today (2.4 to 2.52: a green outline; green round a thing now means Done). The key under the blocks says so in words, with the dark outline beside Today. Every month block has its hours on the line under its name, and all blocks are the same height, so they line up. At night the pale squares are brighter, so the sports can be told apart; pale still means still to do. Tap a month to open it in Month. Under the key, Phases lists each phase in two columns: its colour and name, and under the name its first and last day, how many weeks and how many hours.

Your numbers: four small cards that follow what you are looking at (this week, the month, or the whole season). By sport: the time for each sport, a pale bar for what is planned and a solid part for what is done, like 3h 00m done of 4h 00m, or 4h 00m planned while nothing is done. Load · last 12 weeks, up to today: always the twelve weeks up to today, whatever week or month you chose; twelve small purple bars, one for each week, this week the strongest, with This week so far and usual week beside them and the line Load = minutes × how hard (1–10). It is the same load, in the same words and numbers (1,671), as on Progress. Plan followed: how many of the sessions that were due by today you have done, like 12 of 15 sessions due so far · 80 % (a session is due once its day is over, or today once it is recorded), or Nothing due yet. A session recorded before its day is not due yet: a grey line names it, like 1 more done ahead of its day. It counts in the hours done, not here. To the race: the weeks left and the date. They are shown, never judged.

Plan only shows and moves. It changes a session's day when you drag it, and nothing else, and it suggests nothing.

Suggestions on iPad and Mac. From 2.3 only your iPhone makes suggestion cards, so your iPad and Mac show none. Stop sign and I'm ill are there and count everywhere: what you tap on the iPad or Mac goes through your iCloud to your iPhone, and the iPhone stops suggesting too. When you drag a session to another day on the week board or in the month, the same calm grey line as on the Move page may appear under the words that say it moved; the move is made all the same. Claude and the neighbour apps are only used by the iPhone for now.

### Search and print

Search. On the Sessions page (the Sessions tab on the iPhone, the Sessions row on an iPad or Mac) the field Search sessions stands under the heading, with Clear when something is typed. It finds sessions and extras by every word you type, anywhere in the title, the notes, the sport, the date (a weekday, month, year, day or 2026-11-25) and the free text of what you logged, ignoring capitals and accents. The results are grouped To come and Done (and Missed only when a missed session matches), newest first, each with a grey line saying where the word was found, like Notes: …calf… or Found in the title and date. Nothing found says Nothing found for xyz. While you search, the four filters are hidden. On an iPad or a Mac, Command and F puts the cursor in the field.

Print. On the Sessions page the heading stands alone, and under it is one row of small word buttons: Print, + Session and Ask about your plan. Print is also in the button row of the wide Plan page. The sheet Print the plan offers This week, Next week or This month, shows an A4 preview, and has Cancel (Escape), Save as PDF (the share sheet) and Print (the main button, the system print panel). A week is landscape, one column for each day; a month is portrait, a calendar grid; black on white, each session with a small bar in its sport's colour and the sport's word in capitals, its length and zone words, and the week's or month's total and each sport's total. It prints sessions only: no extras and no done marks. Not tried on a real printer or PDF before this release.

### Keys, Spotlight and Siri

Keys on an iPad with a keyboard and on a Mac. At the foot of the side list stands the word Keys (also ? and Command and /): a page with one row for each key. Command 1 to 6 choose a page; Command N makes a new session on the day shown, or today (only where the plan can change); the arrows go to the week or month before and after on Plan (not while you are typing, and not with a session or a sheet open); Command T jumps to today; Space, on an open session, is Done as planned, the same as tapping the button (that button asks nothing, so neither does the key); it works only while no box, question or sheet of the page is open, so a space typed in a note never logs a session; Command F puts the cursor in the search field; Escape closes, and is Cancel on every page that has Cancel. Holding Command shows the list on an iPad.

Spotlight. The sessions of the next 14 days that are still to do and of the last 14 days that are done are put in Spotlight, each as, for example, Tue 1 Dec · Swim · 40 min, findable by sport, weekday or a word of the title. A tap opens that session. The list is rebuilt a moment after any change to the plan, and emptied when there is no plan. The links look like amsworkoutsync://session/… and open the same session from anywhere.

Open Triathlon from other apps (2.11). Every page has a link: amsworkoutsync://today, amsworkoutsync://plan, amsworkoutsync://sessions, amsworkoutsync://body, amsworkoutsync://progress and amsworkoutsync://settings. On an iPad and a Mac the page is chosen in the side list. On an iPhone the tab opens; Sessions opens the Plan tab there, because the iPhone has no Sessions tab. The links work from Shortcuts, Raycast, PARAGON and Safari. AMS Deck Mate (Mac 0.24) uses them in its page group Triathlon, shown whenever Triathlon is in front on your Mac: Training today, Today, Plan, Body, Progress, Body Battery, Sleep, Resting pulse, Stress, Steps, the Ironman plan, Workouts, Workouts 7 days, Settings and a key back to AMS Deck. Nothing on the screens changed.

Siri and Shortcuts. Three phrases: What is my session today (or tomorrow) in Triathlon; Log today's run as done in Triathlon (any sport); How is my week in Triathlon. Logging does what the green Done button does for a session as planned. The phone must be unlocked for any of the three phrases. It refuses, and changes nothing, when there is no session, two sessions, the session is already done or missed, it has no length, or this device may not change the plan. When the plan is not loaded yet it opens the app.

Not proven before this release, because they need a signed build on real devices: the Siri phrases and how Siri speaks them, how Spotlight shows and opens its results, and the hardware keys (Space and the arrows without a modifier must not fire while you type; the list shown by holding Command; Command F focusing the field).

### Missed, Move, Swap

Missed writes the missed mark and an optional note. You can still log the session later if you did it after all.

Move changes only the day. +1 day, beside the heading, puts it on tomorrow in one tap (before 2.4 the button said only +1). In Excel the plan totals by week number and sport, never by date, so a moved session keeps its place in every figure; in the app it keeps its place, its photographs and its move history.

Swap exchanges two sessions' days. Only sessions still to do are offered, nearest first — a done session is never swapped by accident.

### Changing the plan

You can change the plan only once it lives in this app. Until then, change it in Excel.

To change a session: open it, tap More, then Change. The page Change session has Day, Sport, What you do, Length in minutes, Zone or effort, Purpose and Key session, with Cancel and Save. The session keeps its photographs, its place in the Training calendar and its move history.

To make a new one: Sessions tab → + Session. It opens the page New session.

To take one out: Change → the red button Take out of the plan.

Settings → Changes to the plan lists every change, newest first, with Before and Now. Tap Undo to undo one; it asks first. What you logged since stays. A change that is undone stays in the list, marked Undone. Only the newest change to a session can be undone; an older one says Changed again since.

Thursday rides (the row is gone in 2.19). Until 2.18 Settings → Your plan had a row Thursday rides, one easy ride every Thursday from the next Monday to your race. In 2.19 the row is removed, because it had done its work: its 29 rides (Thursday 3 December to Thursday 1 July, 30 to 60 minutes, easy) are in your plan and stay there. Each is an ordinary session now: change it, move it or take it out like any other. Their one Undo is still in Settings → Changes to the plan, an entry named for the rides, N sessions. Why the rides exist: on 24 November you said yes to one easy ride a week, because the bike is the longest part of a 70.3 and the plan had little easy bike time. How long: 45 minutes in Base 2; growing from 50 to 60 minutes through Base 3; 60 in Build; 45 in Peak. In an easy week, a test week and the taper it is a 30-minute easy spin. There is none in the race-practice weeks and none in race week. Each ride has one fixed name for its week, the same on every device, so two devices never made two rides on one Thursday.

Mobility and strength: Settings → Mobility and strength, now the first row in the list of rows that change the plan (the Thursday rides row above it is gone since 2.19), puts 30 minutes of easy mobility on every Monday, Wednesday and Friday and 30 minutes of strength on every Tuesday and Thursday, from tomorrow to the race. Mobility is called Mobility: hips, hamstrings, calves, upper back. The plan's own strength sessions move from Monday to Tuesday and from Wednesday to Thursday, keep their exercises and are set to 30 minutes; a week with only one strength session gets a second one on Thursday, copied from an earlier week. Friday stays a rest day. Race week keeps mobility only; weeks without strength and the time after the race get none. A day you logged or marked missed is never touched, and a day that already holds mobility gets no second one. The page lists every week, for example Week 13 · Mon 30 Nov, with Mobility Mon · Wed · Fri, Strength Mon → Tue · Wed → Thu and the minutes before → after. Nothing changes until you tap Change N weeks; Cancel closes the page. Afterwards a green line says how many mobility sessions were added and how many strength sessions were moved or added, and the top button says Done. In Changes to the plan the whole change is one entry, Mobility and strength days, with one Undo: mobility and added strength sessions are taken out, moved strength sessions go back to their days, and what you logged since stays. From 2.15 a mobility session also ticks itself on a day you stretched in Magic Morning (see Your two neighbour apps). Opening the page again says These days are already in your plan. It reaches your other devices through iCloud like any change. The page can only be opened once the plan lives in this app.

On iPad and Mac, dragging a session to another day on Plan (in Week or Month) is a change too, with Undo for eight seconds and a line in Changes to the plan.

The app changes the plan only when you tell it to.

New in 2.18, Plan maker. Make a new plan (a row in Settings → Your plan, right under My week shape, on iPhone, iPad and Mac) makes a draft of a whole season beside your plan. The page Plan maker asks for the race (name, date, Sprint, Olympic, Half (70.3) or Full), the first day (a Monday; it starts at the Monday after your plan's last session), the hours a week (Lowest and Highest in half hours) and shows My week shape. Cancel closes, Save keeps the settings and Make the draft builds it. The fewest weeks are 6 for a sprint, 8 for an Olympic, 12 for a half and 16 for a full, at most 52.

The draft. Nothing in it is in your plan: Today, Sessions and Progress go on showing your own plan. The Draft page has the season bar, the tiles Weeks, Sessions and Longest week, and the list The weeks; tap a week for its days. The draft is kept in your extra file and follows you between devices; Remove draft asks first. How it is built: Base about 55 percent and Build about 45 percent of the weeks left after Peak (1 to 3 weeks), Taper (1 week) and Race week, and the post-season (2 to 4 weeks); hours climb evenly from your lowest to your highest; every 3rd or 4th Base or Build week is an easy week at two thirds of the week before; a test week is the easy week nearest 8 weeks after the last (never fewer than 6): swim 40 minutes, bike 60, run 50; the long ride and long run never grow more than 10 percent above the longest before; strength 30 and 20 minutes in Base and Build, a light one in easy weeks, Peak and the post-season, none in race week; mobility on your week shape's mobility days.

Ask Claude to look it over. Optional and with your key: up to two tweaks picked from the rules' menu (the long ride or long run on another weekday, Base, Build or Peak ten percent more or less; never two for one aim) and three short lines. Use these changes remakes the draft through the rules; Keep the draft as it is leaves it. No names are sent. Without Claude one grey line says so.

Switch to this plan. You choose a Monday (after today and after every done, missed, test or race session). The page says how many sessions are added, how many of your current plan's sessions from that day are taken out (none of them done) and how many of the draft's sessions before that day are left out. Switch from … makes a safety copy first (without a copy there is no switch), then changes it all in one save. Done, Undo the switch undoes it; sessions you logged since stay. The switch is one NEW PLAN entry in Changes to the plan and your safety copy is named your plan just before you switched to a new plan. Your rule book's suggestions on a switched plan are not yet tried on real weeks.

My week shape. Settings → Your plan → My week shape: a grid of Monday to Sunday with Swim, Bike, Run, Strength and Mobility (filled word = chosen, outlined = not; the rest day allows only mobility), the long ride day, the long run day and the rest day, with Cancel and Save. Before you save one, the shape is learned from your plan. Lay out my coming weeks this way (after saving) opens Lay out my weeks: how many sessions move in how many weeks, the first two weeks spelled out, and Take it or Keep my plan. Take it moves each session to the nearest day that fits in the same week, in one save with one Undo, and one Laid out to my week shape entry in Changes to the plan. Never moved: done, missed or waiting sessions, past days, tests, races, simulations, easy, test and race weeks, your away days.

Tune-up race. Added on the race page (see Your race page). When you save one, a card offers to make room: two and three days before shorter (60 percent, 5 minute steps, at least 15 minutes) and easy, the day before taken out (mobility stays), the day after and the day after that easy and at most 60 minutes. Take it makes them in one save with one Undo; Keep my plan changes nothing. Never touched: done, logged, missed or waiting sessions, tests, races, days gone.

### Away

Away is for a trip: say what you will have there, and the rule book will tell you which sessions cannot be done as planned. Settings → Your plan → Away (the row reads Off - for a trip: say what you will have there, or Until Wed 6 Jan - sessions you cannot do there are marked). A small word button, Away, also stands at the top of Settings → Suggestions.

The page. A slate card (AWAY, Away until Wed 6 Jan or Not away, no pool, no gym), the switch I am away, From, Until (the last day away) and, under WHAT I HAVE THERE, four switches: Pool, Bike (or turbo), Gym, Open water. They are switches, not ticks, because the tick already means done. Cancel and Save (Escape is Cancel). Switch off and Save takes it away. It follows you between devices.

What it shows. A grey chip on a session still to do inside the period that needs what you lack: No pool while away, No bike while away, No gym while away, and No open water while away on a swim whose words say open water. The chip stands on the session's card everywhere and on its page. On Today, one grey line under the heading, Away until Wed 6 Jan · no pool, no gym; a tap opens the page; it shows only while today is inside the period.

What the rule book does: trigger AW. Away: the session cannot be done as planned. It looks at the first open session of today and the next two days that is inside the period, is not protected and is not strength, and needs something you lack (a swim: no pool and no open water; a bike or brick: no bike). It offers, in this order, only the rule book's own kinds of change: first, a swap with a later easy session of the same plan week, not on a Friday and not a key session, that you can do there, no longer and no harder than the planned one (the planned session then takes the easy session's day if you can do it there or are back, otherwise it is dropped in the same choice); second, a move to the first day after you are back, in the same plan week and never a Friday; third, rest, never for a key session. Nothing is added and nothing is made longer or harder. Every limit of the rule book judges each choice, so in an easy week the chip shows but no card comes; the weekly caps, missed sessions are not made up and the calm rules (one card a day, two a week, none while one is open) all apply. A session that has been answered is not asked about again.

The card reads like Mon swim: no pool while away → easy run 40 min (swim moves to Thu), with the reason Why: you are away until 16 Jan without a pool; an easy run keeps the day aerobic. You tap Take it or Keep my plan, as with any card. The chip reads the title and the description of a session, the rule book only the title: a swim called open water only in its description can have a chip and no card.

Strength without a gym never gets a card. It gets the chip, and the button No-gym version on its page: a sheet that shows a circuit of body weight, N rounds of 8 moves (6 when planned time is 25 minutes or less), each with its reps or seconds, a warm-up line, 60 seconds rest between rounds and a cool-down line, in about the planned time. It is text only and changes nothing. While you are away without a gym it is the first choice, filled, with the words First choice while away without a gym. The button is there all the time, away or not.

A note on older versions. An away card in the suggestions' notes is written under its own key, with its place in the list, so a 2.7 or older build skips it and still reads the rest; this build puts every card back in its place. Claude's menu words for this trigger use the generic text and were not tried with the real service.

### Suggestions by the rule book

From 2.3 the app can suggest a change to your plan. It does it by a fixed rule book, written from your own training guide and the same every time. It is not a coach and not a doctor, and a suggestion is never medical advice. Every card says so at its foot: Training suggestion — not medical advice. (In a reason, your guide means your own training guide, not this page.)

The app suggests, you decide. Nothing in your plan changes until you tap Take it. Not even a small change is made by itself. A card you leave alone closes at the end of the day of the first session it would change, and counts as Keep my plan.

What a card looks like. On Today, under the morning question: one line with the change, such as Thu run: 40 → 30 min, easy (invented numbers); one grey line with the reason, starting Why:; and two buttons of the same size with the same blue outline, Take it and Keep my plan. Neither is filled and neither is bigger. Keep my plan weighs exactly as much as Take it: it is an answer, it is written down, and the rule book remembers it.

After Keep my plan the app leaves that subject alone for a while: four days after a tired-signs card, fourteen after a long-ride or long-run card (for that sport). A big-week card does not come again for fourteen days, whatever you answered. Nothing is held against you.

Other choice, a small blue word under the buttons, shows at most two more ways to answer the same thing. Each passed the same checks, and each has its own Take it.

After Take it, the card's place says Changed — Undo until the end of the day. The change goes into your plan like any other change. It is listed in Settings → Changes to the plan with the reason, starting Suggestion:, and can be undone there. A session the card takes out becomes rest (your choice): it counts as followed, never as missed. If you change the plan another way while a card is open, the card no longer fits and is put away, with one grey line: The plan has changed since this suggestion, so it was put away. A suggestion is never worked out from a plan that is out of date: when a change from another device arrives, the card is worked out again from the new plan, and Take it cannot overwrite that change.

When a card may come. Only once the plan lives in the app, and only on your iPhone. Today, after you answer How do you feel? (or from 07:00 if you do not), and after you log a session. One card a day at most, two in any seven days, never two open at once, none in race week, and a session a card changed is left alone for a week. Most days there is no card. That is normal.

What a card is about. Tired signs: two poor mornings in a row (Bad or Tired), or two sessions in a week that felt much harder than planned. Then, one step at a time, an extra rest day or an easier session; then the next three days easy; then your next easy week brought forward. A key session missed in a gap of two or three days: it takes the place of a later easy one in the same week. Back after four days or more without training: two easy days, or a week at half. A long ride or run planned too far beyond your longest of the last three weeks: shorter. A big week last week, hikes included, about a third more than planned: this Monday's sessions shorter. Something hurts (see the next part). A session carried over from a week that is over, in the week after the plan was taken in: rest. And only if you switch it on, the run quality moved to Thursday so hard bike and hard run are not on two days in a row.

What a card can change, and nothing else: take a session out, swap it with the next easy one in the same week, make it shorter, make it easier (zones 1 and 2, or a row or an easy spin instead of a run), move it to another day in the same week, bring an easy week forward, or make a whole day rest.

What it will never do: add a session; make anything longer or harder; make up what you missed; put training on a Friday, your rest day; make two hard days in a row that were not already there; take a week over its planned time; touch a test, a race simulation, the race or race week; take a session out of an easy week or the last weeks before the race (they may only get easier); or use words like healthy, fit, safe or your heart.

What it reads. Your answers to How do you feel?, how hard sessions felt against the plan, the minutes planned and done, the days without training, and hikes and walks of 30 minutes or more from your watch, which count as training. It never reads your sleep, your resting pulse, Body Battery, stress or HRV: no suggestion is ever driven by them. A rule for HRV exists in the code, but nothing hands it a number, so it cannot act.

Settings → Suggestions. The row says On — the app suggests, you decide, or Off. On the page: the switch Suggest changes to my plan (it is on unless you turn it off, also for you after this update); four answers as switches (Keep hard bike and hard run on days in a row, Ask Something hurts? after a session, An easy week brought forward leaves the later one easy too, Long rides and runs grow a step at a time); then What was suggested, every card newest first with its day, change, reason and your answer in words: Taken, Other choice: …, Kept my plan, No answer, Put away — the plan had changed, Put away — you paused, Taken, then undone. Cancel leaves everything as it was; Save keeps it.

If the app's own notes about suggestions cannot be read, it says so, shows no card and writes nothing, and your plan is untouched. Start the notes afresh (it asks first) puts the unreadable notes aside, never deletes them, and begins new ones.

Honest about devices. The suggestion notes and your answers to cards are kept on the device where you tapped them. A change you take is a change to the plan, and that goes to your other devices like any change. Your iPad and Mac make no cards.

Stop sign and I'm ill on all your devices. They go through your own iCloud, in a small note of their own beside the plan, so a pause tapped on your iPad or Mac pauses your iPhone too, once both have met iCloud (usually within a minute while the app is open). If two devices say different things, the newest tap counts, with one exception: a pause is never ended by an older all clear, nor by one from a device that had not yet heard of that pause. Only A doctor has seen me, Opened by mistake or I tapped this by mistake, for that very pause, ends it. With iCloud off, each device keeps its own pause, as before.

A new plan taken into the app starts a fresh list of cards. Your answers and your taps stay.

New in 2.8: a new trigger, AW, for Away. It is described under Away. The Settings → Suggestions page has a small Away button at the top.

### Stop sign, I'm ill and Something hurts

Stop sign and I'm ill live behind the face Unwell at the top of Today (once the plan lives in the app) and behind one small grey pill, Not well?, at the foot of a session's page. Both open a small plate with two rows, each with one line under its words: Stop sign (chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat) and I'm ill (a cold, fever or stomach bug). Done closes the plate.

Stop sign opens a page with fixed words: Stop training now. in red, then the signs (chest pain or pressure, unusual breathlessness, dizziness or fainting, a racing or uneven heartbeat), then that these need a doctor before you train again, and that if it is strong or does not pass you should call 112. The app writes nothing of its own there. Opening the page pauses all suggestions at once, as its words say, and puts away a card that was open. The page then shows Paused and the green button A doctor has seen me. Only that button ends the pause. No watch number and no waiting can end it. Opened by mistake takes it back, but only on the same day.

While you are paused, or resting after an illness with fever, there is no card at all, and Today carries one grey line: Suggestions are paused — Stop sign, or Resting after illness: day 2 — until 48 hours symptom-free (invented day).

I'm ill opens only the illness questions, so a cold never has to read Stop training now. The question is Fever, or chest / body aches? with Yes and No, a cold above the neck. Yes: rest, until you have been symptom-free for 48 hours (the app counts whole days, so it is a little longer, never shorter); then two extra easy days; then, if you were out a week or more, a week at about half and all easy, a week at about three quarters, and then your plan as written. A cold above the neck: easy only and shorter while it lasts. Out three weeks or more: the plan shifts instead, as your guide says.

When it has passed, choose the day in Symptom-free since and tap Save. In the week at half, Still not right adds three more easy days. I tapped this by mistake takes the illness back, but only on the day you told it. Each step after the rest comes as a card you answer like any other, with Take it and Keep my plan.

Something hurts? is asked once under How hard was it?, for a session logged today or yesterday: Calf, Achilles, Knee, Other, Nothing hurts. Calf, Achilles or Knee may bring a card for the next easy run within a week: make it a row, an easy spin, or rest. Other and Nothing hurts are only remembered. The app does not say what is wrong and does not guess. You can switch the question off in Settings → Suggestions.

A grey line under your own change. When you move a session (Move) or change it (Change), and the change breaks one of the rule book's limits, one calm grey line says so under it: Friday is your rest day. / That makes two hard days in a row. / That week goes over its planned time. / It is in your easy week; it is meant to stay. / This one is protected in your plan. / A missed session is gone for good. It never blocks you, is never red and never asks a question. On an iPad or Mac it also appears when you drag a session to another day on the week board or in the month, under the words that say it moved, and the move is made all the same.

### Extra workouts

Walks, yoga, rowing, breathing, a run the plan did not ask for: these go on their own list (in Excel, the Extras sheet), never into the plan, so the plan's own count of what you did stays honest. Counts as training is yours to set — a swim, bike, run, strength or rowing counts unless you say otherwise; a walk or a meditation does not unless you say it does. An extra that counts carries the small mark with the words Counts as training (before 2.4 the mark stood alone).

Add one with the small Extra workout pill on Today, on its own line directly above the Week so far card, at the right (before 2.19 it sat at the end of the Tomorrow line). Each kind carries its own hand-drawn mark in its own colour. They show on Today and in the week strip, dotted, on the Sessions tab under Done and All, and all of them together under Settings → Extra workouts. The form's green button reads Save (before 2.5, Save it).

The round pen on its card opens it for changing — in the Sessions list or on its own screen. Only the boxes you alter are changed, so correcting the length leaves everything else exactly as it was, and emptying a box empties it. While the plan is in Excel, it reads as waiting to sync until it reaches Dropbox, like anything else you log. Once the plan lives in the app, it is saved at once.

An extra workout gets the same row, How hard was it? 1 to 10, on its own page. It counts in Load on Progress whether or not it counts as training — only breathing and meditation are left out.

Photographs follow an extra when you change it, even when you change the day, the activity or the length it is known by.

### How your plan is kept safe

Your plan lives in the app: everything is saved on the phone the moment you tap. There is no sending and no waiting. An entry that could not be written stays on the phone with its reason, in Settings.

Only while an iPhone still uses Excel: everything you log is saved on the phone first and sent to Dropbox straight away. Until Dropbox has confirmed, it shows as waiting: Waiting to sync on the session's card, a chip like 3 waiting at the top of Today, and the list Waiting to sync in Settings. Before 2.4 these words were green; green now means done and nothing else. If logging has waited more than a day, a card with a red frame at the top of Today says so and has the button Send it now. Since 2.4 that button is green, because it is the step that puts things right; red stays for the frame and for things that take something away.

Each send starts from the copy that is in Dropbox right now, writes into it, reads the result back to check it, and sends it back only if nobody changed the file in the meantime. If the file changed in between — Excel on the laptop, or anything else that saved it — Dropbox refuses, and the app starts again from the newer copy. Nothing is ever overwritten, and nothing you logged is lost.

A row is checked before it is written into. If the session was changed in Excel into something else, the log is kept waiting with the reason rather than written into the wrong place. An entry made in the Excel days is written only into the session it was made for, matched by its sport and its day or its wording, never into another session that now carries the same row name; if that session is gone, the entry waits with its reason.

The app keeps the plan as it was at the start of each day the plan changed, for 30 days, and makes a spreadsheet copy about once a week. The spreadsheet copies are described in Where the plan lives. The iPhone's own backup covers the plan as well. On an iPad and a Mac the plan is also in your iCloud, and each device keeps its own safety copies, made on that device. The copy each device kept before it first met iCloud is under Settings → iCloud → Copy from before iCloud; see The same plan on all your devices. If the plan file will not open, the app takes the newest safety copy, by the time it was made: a copy made later in the day is preferred to the one from the start of that day (before 2.5 the start-of-day copy was taken).

Settings › Your plan is safe › Safety copies is one row, and it opens a page that lists the days, newest first. A copy is made at the start of each day the plan changes, not every day. Each row gives the day, then what its copy holds, like 310 sessions · 64 done · 4 changes so far (rest days are not counted in the sessions, the same number as on the Sessions tab and in Settings → Your plan), and under it the red button Put this copy back. It asks first. If you go on, the plan goes back to how it was at the start of that day, and everything logged or changed from that day on is taken out. The plan as it is now is kept aside first, so even that step can be put right. Afterwards a green line says The plan is back as it was at the start of Mon 23 Nov. A copy that will not open says Cannot be opened, in grey, and has no button. If putting a copy back fails, a red line says so and nothing is changed. With none yet the page says: No safety copies yet. The first one is made the next time the plan changes. The page can only be opened once the plan lives in this app.

Safety copies also lists the copies kept around iCloud. Before a meeting changes this device's plan, the plan as it was here is kept: the day and the time, then before your Mac's changes came in. When you choose one of two different plans, the one you did not keep is listed too: the other plan from iCloud, put aside when you kept this one, or the plan this iPad had before it took the other one. Each can be put back like any copy. Putting back one of two different plans makes iCloud ask again which one to keep.

When the plan is shared with another device, Put this copy back works on the plan itself, on all your devices: it goes back to how it was in the copy, with its days, words and lengths and which sessions are in it. What you logged since the copy stays, and so does a session you logged that the copy does not have. The question before you go on says so. The plan as it is now is kept aside first. On a plan that is not shared, everything since the copy is taken out, as before.

### Photographs

A session or an extra can carry photographs. They live on this phone beside the plan, never inside it — not in the workbook, and not in the spreadsheet copies — and the iPhone's own backup covers the pictures. Settings → Photos: Save all puts every picture in one file in Files; Bring in a zip takes such a file back (it also takes the web app's export); Remove all asks first. Photographs are not sent through iCloud: they stay on the device where they were taken. Settings → Photos says On this phone only on an iPhone and On this device only on an iPad or Mac.

Adding one happens behind the pen: open the form and press Add photo, which asks whether to take one now or pick from your photos. A picture is kept the moment you add it — there is nothing to save, and the Save button only ever writes the boxes you changed. In the Sessions list, the first three of a session's pictures sit in the corner of its row, beside the pen.

A photograph is shown against the session it was taken against. While the plan is in Excel, that is the row of the sheet, or failing that the same day and the same sport, so that a line inserted in Excel — which shifts every row below it — does not hide your pictures. A session that lives in the app keeps its own name for good, so changing or moving it never loses its pictures. The sport always has to agree; a row that has become another kind of session is a different session. Nothing is ever dropped: every picture is counted and exported whether or not it can be placed.

### Before you train

Today opens with what the night left behind: how long you slept, your resting heart rate and your HRV — on one row, each with how far it sits from your own normal in brackets: green the good way, red the other, grey when it is as usual. A resting heart rate means nothing against anybody else's, and one morning means little against one other morning. Your normal is the average of up to fourteen days before the morning shown, one reading a day, and there is none until four days are there to make it — until then the brackets say when it will come. Settings → Apple Health → What Health hands over shows your normal and how many days it stands on. It is all read again every time you open the app. Garmin passes sleep to Apple Health but apparently not HRV, so that one may never appear.

No score is made out of them. They are there to be read before you train, which is the one question the rest of this app can only answer afterwards. They appear when Apple Health has them; it asks once for permission. On an iPad or a Mac there is no Health: your iPhone puts the numbers in iCloud and they are shown there in the same row, with a small grey line under it, from iPhone, as of 07:12 (or yesterday 07:12 once they are more than 18 hours old, and then paler).

### Morning numbers from Garmin

Your Garmin watch knows what Apple Health does not hand over: overnight HRV, sleep, Body Battery and stress. Settings → Garmin says Garmin · not connected or Garmin · connected. Open it: make a personal key once in your Garmin account at connect.garmin.com, paste it into the field Paste your Garmin key, and tap Save, a full green button (Cancel closes the page). The page has the same small centred title as the other Settings pages. While it asks Garmin, the button says Checking…. A key Garmin does not accept says so in red, and nothing is saved.

The key is kept in this device's password store and nowhere else: not in the plan, not in iCloud, not in a copy, and it is never shown again, only as dots. It stays on this device only, so an iPad or a Mac that should show the numbers needs the key pasted there too. Once saved, the page says Connected and when the numbers were last read, with two buttons: Read again now, and Remove the key (it asks first, Remove the key or Keep it; Today and Body then stop showing Garmin numbers, and you can paste a key again at any time).

Today then has a second line under the morning line: HRV 64 (+3) · Sleep 7h 20m · Resting 47 (−2) · Body Battery 71 (invented numbers). HRV and Resting carry how far they sit from your own normal in brackets, as the Health line does: green the good way, red the other, grey when it is as usual, and until your normal exists the brackets say when it will, like normal in 3 days. Your normal is the average of up to fourteen earlier days, and there is none until four days are there. Sleep and Body Battery carry no bracket.

Under the line a small dot says where the numbers are from, with words: green, Garmin · this morning, read 07:12; grey, Garmin · older numbers from the day they belong to. When Garmin has not yet received the night from your watch, the older numbers stay and the dot is grey. Between midnight and four in the morning the night that last ended counts as last night.

Tap the line for the plate, Garmin, this morning: HRV overnight in ms (with Garmin's own balanced range when it gives one), Sleep last night, Resting heart rate in bpm, Body Battery on waking and Stress yesterday, each with your normal and how many days it stands on, or none yet and Garmin has not given this one yet. It also says when your watch last sent its numbers to Garmin. Done, at the top right, closes it (Escape on a Mac).

The same key feeds two places since 2.6: the second line on Today, and the Body page. Pasting it once here is enough for both on this device. The part Body says what that page shows.

The app reads Garmin when Today opens, at most once in half an hour, and Read again now asks at once. It only reads: a few small requests for your own numbers, nothing is written to Garmin. From 2.17 the key is used for one more thing: your strength activities, which can tick a planned strength session (see Strength ticked from Garmin). When Garmin gives a number the Health line also had (sleep, HRV, resting), the Garmin one is shown and the Health one is left out, so one thing is never two numbers side by side.

These numbers are shown only. They never change your plan, and nothing in the app reacts to them: no advice, no score. The one thing Garmin can do to your plan since 2.17 is tick a planned strength session when your watch recorded a strength activity (see Strength ticked from Garmin); the numbers above never do.

### Body

Body is the page for the numbers your Garmin watch keeps about you. On an iPhone it is the middle tab of five, between Sessions and Progress. On an iPad and a Mac it is its own row in the list at the left, between Sessions and Progress. Its mark is a heart with a pulse line. Its colour is raspberry, a deep pink: its heading, its top card and its tab. No other part of the app uses it. Tapping the Body tab again does nothing special.

A colour for every card (2.10). Raspberry is still Body's own colour: the heading, the top card, the Body Battery curves, the headings Training and Health, the range buttons and Share. Every other card has a colour of its own, so you can tell them apart at a glance: Sleep and Sleep debt indigo, HRV teal, Resting pulse fuchsia, Stress amber, Steps lime, Intensity minutes blue, Training load violet, Fitness cyan, Gym sessions orange, Workouts this month pink, Weight purple, Energy gold and Water sky blue. The card's name, the marks and bars of its figures and its pale ground wear it, and so does the page a card opens. The colour tells the cards apart and means nothing else.

Body Battery. The top card is filled with raspberry and its words are white. It shows the number now, with the word now, like 40 (an invented number). Beside it: Highest today 82, and, when there were workouts, 2 workouts took 23, which is how many points the day's workouts cost (only workouts whose cost Garmin gives are counted). Under it stands the curve of the day from midnight until now, with an hour scale, 00 · 06 · 12 · 18 · 24. The curve ends at a white dot, which is now; the rest of the day stays empty. Since 2.7 yesterday's Body Battery is drawn too, as a thin line across the whole 24 hours, behind today's curve, with no fill under it. Today's curve is unchanged: the thick white line with a soft fill. Each of today's workouts is a short solid white bar above the curve, as long as the workout lasted, with its words above it and a thin white line down from each end: its name and what it cost, like Run −18 or Swim −9. When Garmin does not say what a workout cost, the words show its name only.

Yesterday's line. At the top right of the card stands a short piece of the same line and the word yesterday, so you can tell the two lines apart. It is there for comparison only: is today going better or worse than yesterday at the same hour?

The look of yesterday's line: a thin dark line, a deep plum, darker than the card.

Why it is not pale and not dotted: in this app pale already means still to do, and dotted already means an extra outside the plan. Yesterday's line is neither, so it cannot be mistaken for either. A day without yesterday's readings (the watch was not worn, or it is your first day) simply shows no second line and no word yesterday.

Six tiles stand under the card (until 2.7 four): Sleep, HRV, Resting pulse, Stress and, new in 2.8, Steps and Intensity minutes. Each has its name in small capitals, the figure right beside its unit, one grey line, and seven slim bars for the last seven days with the weekday letters under them. All seven bars are the same full raspberry. Today's bar is the last one, and its weekday letter is bold and green. A day without a reading shows a small grey dash – where its bar would be, never a zero.

Sleep: last night's time, written like everywhere else in the app, like 6h 10m, and the grey line 7-night average 5h 50m. HRV: last night's value, like 48 ms, and the grey line your normal 42–55. Garmin needs about three weeks of nights to learn your normal range. Until then the line reads still learning your normal. Resting pulse: today's, like 52 beats, and the grey line your normal 51. Stress: today's average, like 31 average, and the grey line highest today 74. All the numbers here are invented.

Sleep is shown only. It never leads to a suggestion, anywhere in the app. That is your own decision.

Tap a tile for a small page with that instrument's seven days in numbers, newest first. Its title is like Sleep · last 7 days. The first row reads Today (for Sleep and HRV, Last night). A day without a reading says no reading. Done closes it, and on a Mac Escape closes it too.

Tap a workout. Until 2.6 the workouts on the curve only showed, and a tap did nothing. Now tap a workout (its words, its bar, or anywhere in the column under them; the tap area is at least 44 points wide) and a page opens. Which page, in this order. One: your plan has a session of that sport on that day, and that session's page opens, right there on the Body page; the back arrow at the top left leads back to Body. With two workouts of one sport and two sessions of that sport on the day, the first workout opens the first session and the second workout the second. Two: no such session, but you have an extra of that kind on that day (a Walk extra for a walk from the watch, say), and that extra's page opens, the same page as when you tap an extra on Today. Three: a looser match. A walk or hike opens that day's run session; a swim, ride or run opens that day's Brick or Race session. Four: nothing matches, and a small plate opens with the workout's own facts from Garmin.

The facts plate. Its title is the workout's name, like Morning run. Under it: Started 06:45 · Lasted 1h 00m · Body Battery −17 (or no cost from Garmin when Garmin gives none). Then one grey line: Not in your plan and not among your extras for this day. Done, at the top right, closes it (Escape on a Mac). All numbers here are invented.

Good to know. Only the same calendar day counts, and a rest day never matches. The sport comes from Garmin's own sport name: swim, bike, run, strength, rowing, mobility (yoga, pilates, stretching) or walk (walk or hike); anything else goes straight to the facts plate. A tap only opens a page: it logs nothing, writes nothing and changes no plan.

The foot of the page says that taps exist: Tap a workout or a tile for more.

Where the numbers come from. Straight from Garmin, with the personal key you saved in Settings → Garmin, the same key the morning numbers on Today use. The page reads Garmin when it opens, at most once in 30 minutes. Pull down to read now. The top line says the day and when the numbers were read, like Wed 25 Nov · read 17:31. The last reading is kept on the device, so the page shows at once, before the new reading arrives. Since 2.7 there is one more small read from Garmin, yesterday's curve. Yesterday cannot change any more, so it is read once a day and then kept on the device. The rule is the same as before: at most one read in half an hour, and pulling down reads now. Nothing leaves the device except the question to Garmin, and nothing is written to Garmin.

Shown only. The Body page changes no plan and makes no suggestion. The foot of the page says so: From your Garmin watch · shown only, it changes no plan.

Without a key, the page says Connect your Garmin key to see your body's numbers here, with a full-colour button, Open Garmin settings, that opens the Garmin settings page right there on the Body page. It is the same page as Settings → Garmin. With a key but no numbers yet it says No numbers from Garmin yet. Wear the watch, sync it in Garmin Connect, then pull down here.

Between midnight and about four in the morning the curve can be empty, because the day has only begun. Sleep and HRV then still show the night before.

The Mac's AMS Garmin Board keeps running. This page does not replace it: it shows four of its instruments, in this app's own look.

New in 2.8, Body Battery · last 7 days. Under the top card a card with seven small curves, one for each day, oldest at the left and today at the right. Under each curve its weekday letter (today's bold and green), then the day's highest figure, then its lowest. The dot on today's curve is now, as on the top card. A day without readings shows a small grey dash. The card is there when at least one day has readings.

Night's charge. The top card now says, beside the number, Charged +44 overnight (invented): how far the Body Battery rose from the night's lowest reading (taken from 18:00 the evening before, or from midnight when that evening is not there) to the highest reading before 11:00 after that low. When it cannot be worked out, or there was no rise, nothing shows.

One calm line. At the top of the page, a small grey line like 3 of 3 in your normal range. It counts where three numbers stand against your own normal: HRV against Garmin's range, resting pulse and the Body Battery on waking against your normal of the last two weeks (inside means less than 4 percent, and at least 1, away). Only those that have a normal are counted; with none, no line. What is outside is named in words, like · HRV below it. No colour, no advice, no good and no bad, and it never leads to a suggestion.

Your normal behind the bars. On the HRV and Resting pulse tiles the bars now stand in front of a grey outlined box with the word normal at its left: the HRV tile's box is Garmin's range, the pulse tile's box is 4 percent either side of your normal. The bars are scaled to take it in. Sleep and Stress have none.

Longer views. Under the Body Battery card a switch of three words, 7 days · 4 weeks · 12 weeks, the chosen one filled raspberry. With 4 weeks or 12 weeks every tile's bars become weekly averages, one bar for each week, the last being this week; a week with no reading shows a dash, never a zero. A weekly bar is named by its Monday's day of the month, and the line under the switch says so: Each bar is one week's average, named by its Monday's date. Today's figure on a tile stays today's; its grey line then gives the average of the span. A tile's page of numbers lists one row for each week, with the same explanation. A longer view asks Garmin for its days only when you pick it, at most once in half an hour for each view; the days are kept on this device, one value for each day, and nothing older than the span is kept. If a day has no reading in any of the four older instruments it is asked again.

More tiles. Two tiles join Sleep, HRV, Resting pulse and Stress: Steps (today's steps, with 7-day average 8,400, invented) and Intensity minutes (this week's total, of the weekly goal when Garmin gives one, with the moderate and vigorous minutes under it; the slim bars show the last seven days, so before Sunday they add up to more than the week's figure; a vigorous minute counts twice, as Garmin counts it). Breathing rate and blood oxygen are not in this release. Both tiles have seven bars and a page of numbers like the others.

Share. The raspberry button Share, near the foot, with the line The picture shows your Garmin numbers of today., makes the page into one picture in the look you see now (day or night) and gives it to the share sheet. It leaves the app only if you choose a place there.

Garmin's answers for the week, the steps and the intensity minutes are guessed in shape from Garmin's own service (the same fields the Mac's Garmin Board reads) and could not be tried against Garmin before this release. Still shown only: nothing here changes a plan or leads to a suggestion, and sleep never does.

New in 2.9, eight more cards under the tiles. They are the cards of the Garmin Board on the Mac that this page lacked, and only those; none repeats a tile above. They stand in two parts with a small heading each, Training and Health, in the look of the tiles: the card's name in small capitals in raspberry, the figure right beside its unit, one grey line, slim bars. On an iPhone two small cards share a row and a wide card stands alone; on an iPad and a Mac pairs share a row. Every card is shown only: nothing here changes a plan or leads to a suggestion. When Garmin or the gym file has nothing, the card keeps its name and says in one grey line what is missing and how it fills; it never shows a zero as if it were a number. Without a Garmin key each Garmin card says Add your Garmin key in Settings to fill this. All numbers in this part are invented.

Training load. A small card. The figure is the last 7 days' load, like 412 beside 7 days, with the grey line 4-week average 365 · ratio 1.13. Under it a word and a slim raspberry scale from 0 to 2 with a darker stretch (0.8 to 1.3, the steady range) and a round marker where you stand. The word is the Garmin Board's own reading of the ratio, not Garmin's: under 0.8 Recovery, up to 1.0 Maintaining, up to 1.3 Productive, above that Overreaching. Only Overreaching shows in red, with the words Overreaching · well above your usual; the rest are calm. The load is the sum of each workout's training load (7 days; 28 days divided by 4). Without a load the card says No load yet and Fills from Garmin once workouts have a load. Tap for 12 weeks.

The Training load page. A tap on the card opens Training load with 12 slim weekly bars (the last is this week, in full colour), the word and the ratio, and three calm sentences that say what the range means. Done closes it (Escape on a Mac). It gives no advice.

Fitness. A small card, beside Training load. The figure is Garmin's fitness age, like 52 beside fitness age, with the grey line Real age 58 · 6 years younger (or older, or the same). Under it, VO2 max like 51 only when one of your workouts holds it; otherwise VO2 max: Garmin does not share it yet. It has no page, because Garmin keeps no history of it here. Without a figure: No fitness age yet and Fills from Garmin when it has worked one out.

Gym sessions. A wide card. It shows a session you logged in AMS Workout Companion: since 2.19 the big figure is the session's time, like 1h 05m (before 2.19 it was the kilograms lifted, like 3,250 kg). Under it a line like Mon 9 Mar · City Gym, the day and the gym only, because the time is not said twice. Then a line like 4 machines · 11 sets · felt good · 3 days ago, and, for the latest session, vs the one before: +4 sets · −5 min (there is no kilogram part any more). Each machine still has its best set, like Leg press · best 90 kg × 10, with the figure in bold orange (since 2.19.1; before it was small grey text), like Leg press · best 90 kg × 10, where the word best stays grey and 90 kg × 10 is bold orange (for a cardio machine, 15 min · level 6). A record is marked with a bold orange new best, and the grey words pain noted show when they apply: kilograms stay there, because a best set is a weight. Under it the six latest sessions as rows (day, place, the time where the kilograms used to stand, a slim bar), and the foot Tap a session to see it here. A tap on a row shows that session in the card itself, and Back to the latest returns. There is no separate page. A best set is the heaviest weight, with the most repeats. On a strength session's page the gym block now ends with the time, not the kilograms.

Choosing the gym folder, once. This app cannot reach AMS Workout Companion directly, so it reads the file Workout Companion sessions.json in the folder AMS Workout Companion app to Garmin, inside your AMS Triathlon Training folder (iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training). Settings → Garmin has a section Gym sessions (From AMS Workout Companion, as on your Garmin Board) with a full-colour button, Choose the folder. Once chosen it shows the folder's name, Newest session: Mon 9 Mar and a small Change. The same choice is offered on the card itself, which says Your gym sessions come from the Workout Companion app. Tap Choose folder and pick AMS Workout Companion app to Garmin — it is in iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training. Once. Its button, Choose folder, opens the folder choice directly. A chosen folder without the file says that no sessions were found yet. The app only reads the folder, never writes to it; the choice is kept on this device only, and the file is fetched from iCloud when needed. The page reads it when it appears (at most once in 5 minutes) and when you pull down.

The gym block on a strength session. On the page of a strength session in your plan, when the gym file has a session on the same day, a small raspberry block GYM shows that day's place, length, number of machines and sets, kilograms, and the machines with their best sets, the figures in the same bold orange (since 2.19.1). Another kind of session, or a day without a gym session, shows nothing.

Workouts this month. A wide card named like WORKOUTS · NOVEMBER (the month of today). The figure is the number of workouts beside this month, like 17 this month, with the grey line 18h 20m · 142.5 km (the km left out when no workout has a distance). It shows every Garmin workout of the month, also those that are not in your plan, the newest 6 as rows: a tag with the sport (in the sport's colour from the plan; walk, hike, breathing and yoga have a grey tag), the day and time like Wed 25 · 07:45, the name, its length, and the distance and heart rate when there are. Foot: Tap a workout to open it. With more than 6, a button All 17 workouts opens the sheet Workouts · November with the whole month, newest first; Done closes it (Escape on a Mac). A tap on a workout opens it as a tap on the Body Battery curve does: your plan's session of that sport on that day, else your extra of that kind, else the facts plate; from the sheet it closes first and opens a moment later. It changes nothing. Without workouts: No workouts from Garmin yet this month. They fill in once Garmin is connected and the watch has synced. Only the first 99 workouts of the month are counted.

Sleep debt. A wide card in Health. The figure is the 7 nights against what you need, like −6h 40m (or +1h 05m) beside 7 nights, with the grey line Need 6h a night (your setting) · 1 night without the watch. Since 2.19 the need is the one you chose in Settings → Garmin → Sleep need (see below); before 2.19 every night was counted against Garmin's own sleep-need estimate, often about 8h, and the line said Need about 8h a night. Tap for each night. Seven slim bars, one for each night, each with a thin grey outline behind it that is that night's need; a night without the watch shows a grey dash, and today's weekday letter is green. Naps count, as on the Board; with Garmin's estimate chosen and no need from Garmin, 8 hours is used. Without nights: No nights recorded this week. The watch fills this once it has slept with you. Tap for a page, Sleep debt · last 7 nights, with a row for each night like 6h 48m of 6h. Sleep is shown only: no red, no advice, no suggestion.

Sleep need (new in 2.19). Settings → Garmin has a row Sleep need right under the Garmin row. Its grey line says 6h a night — your setting, or Garmin's estimate. Open it: a page with the choices Garmin's estimate, 5h, 5h 30m, 6h, 6h 30m, 7h, 7h 30m, 8h, 8h 30m and 9h, a tick beside the chosen one, and Cancel and Save (Save is green, full colour; on the Mac Escape is Cancel). It starts at 6h, as you asked. The choice is the same on iPhone, iPad and Mac, because it is kept in your iCloud with the app's other shared settings. With 6h set, every night counts against 6h, and the Sleep debt sheet says Need 6h a night (your setting). Choose Garmin's estimate and the old way comes back, each night against Garmin's own figure. Only the Sleep debt card uses it. Sleep never changes your plan.

Weight. A wide card. The latest weight beside kg, with the grey line Weighed Mon 2 Mar · +0.6 kg in 90 days (and goal 78.0 kg when Garmin has one; the change is the first weigh-in of the 90 days against the last). A thin line over the 90 days with a dot on the latest. Tap for a page, Weight · last 90 days, with a row for each weigh-in. Without weigh-ins: No weigh-ins in 90 days. Weigh in with a Garmin scale or log it in Garmin Connect.

Energy. A small card: today's calories beside kcal, with the grey line Active 640 · resting 1,850. Garmin counts them up through the day, so the figure grows until midnight. Before the watch has sent them: No calories yet today. The watch sends them when it syncs. It has no page.

Water. A small card: the water logged in Garmin Connect today, like 1,200 ml, with a slim bar and the line Goal 2,500 ml · 48%. This app does not log water; with nothing logged the card says No water logged today. Log it in Garmin Connect. It has no page.

Where the new cards read from. The same key as the rest of the page (Settings → Garmin). Training load, Fitness, the month's workouts, Sleep debt, Weight, Energy and Water each read when the page opens, at most once in 30 minutes, and again when you pull down; the last reading is kept on this device, so the page shows at once, and an empty answer never wipes what is held. Gym sessions come from the folder, not from Garmin. Nothing is written to Garmin, your plan, Dropbox or iCloud.

Two small fixes that matter to the neighbour apps. One: the today note that AMS Tria Menu, AMS Deck Mate and PARAGON read is now rewritten at midnight, and again by a check every five minutes when the day has turned, even while the app stays open; before, after midnight they saw no note until you brought the app to the front. Two: the Body numbers are now read when the app starts (on a Mac also when it is started in the background), at midnight and on that same check, and the first try of a new day skips the half-hour rule once; before, the menu bar kept yesterday's Body Battery.

### Claude built in

Claude is optional, and it is off until you switch it on and type your own key. Settings › Connections › Claude. Without a key the app works exactly as the last part describes. The page has the same small centred title as every Settings page, and Save is full colour.

What Claude does: it picks one of the choices the rule book already made, and words the reason in one short sentence. That is all for the card; since 2.8 Claude also writes your week and answers your questions, described at the end of this part. The rule book alone decides whether a card appears and what is on its menu. Claude cannot add a choice, cannot change your plan and cannot tap for you. You still tap Take it or Keep my plan.

The card never waits for Claude. It appears at once with the rule book's own pick. If a good answer comes back while the card is still open and unchanged, Claude's pick takes the first place and its reason replaces the rule book's, and a small grey line says Picked by Claude from the rule book's choices. Claude has one try of at most 20 seconds, with no second try. An answer that comes later, or after you have opened Other choice or touched the card, is not used, so the words never change under your finger. If Claude says keep the plan, or sends nothing usable, or is slow, the card stays as the rule book made it. If Claude names the rule book's own pick, only the reason is Claude's.

The app checks every answer. The number must be one on the menu. The reason must be one short line (at most 160 letters), start with Why:, and not mention a doctor, injury, medicine, sleep, pulse or HRV. Anything else is thrown away. The card is also checked again against your plan before it changes. The reason must also pass the same word check as the rule book's own words, so healthy, fit, safe and your heart are not allowed either. The footer, not medical advice, stays on the card either way.

What is sent to Anthropic, for one card: the choices on the menu with the rule book's reason; today's date; for each of the last 14 days that had anything in it, the minutes planned and done, the hardest How hard was it? answer as a number out of 10, your morning answer as a number from 1 to 5, and extras like hike 90 min; and, for each of the next 7 days of the plan, the sports, minutes and zone words. Fixed instructions go with it.

What is not sent: your name, photographs, notes, session names, tests, zones and weight, Garmin and Health numbers, sleep, the race, your Dropbox or iCloud, and anything about your other devices. Nothing is sent until a card is made, and only the iPhone makes cards. When you type a key, one tiny test message (Reply OK) checks it, with nothing of yours in it.

It goes straight from your iPhone to Anthropic, and nowhere else. What Anthropic does with it is covered by your own account with Anthropic, not by this app.

The key. You type it once, in a field that hides it. It is kept in the iPhone's password store on this device only, never in iCloud, the plan, a copy, a log or inside the app itself. The page shows Key saved and a row of dots, never the key. A key Anthropic refuses is not kept: Anthropic did not accept this key. Remove the key (it asks: Remove the key? with Remove the key and Keep it) takes it away and switches Claude off.

When Claude cannot choose (new in 2.4). Before, when Anthropic refused (the key had ended, or there was no credit), the app quietly used the rule book's pick and only a line in the log under Settings › Connections › Claude said so. Now it tells you, in one line, while the trouble lasts. Settings › Connections › Claude shows it under Key saved, and the suggestion card on Today shows one grey line under the reason. Three cases. The key is no longer accepted: Anthropic no longer accepts this key. It may have ended or been removed. Until you type a new one, the rule book chooses alone. (card: Claude could not choose: Anthropic no longer accepts your key. Settings › Connections › Claude.) No credit: Your Anthropic account has no credit left. Until you add credit at Anthropic, the rule book chooses alone. (card: Claude could not choose: your Anthropic account has no credit left. Settings › Connections › Claude.) The month's cap is reached: This month's 5 US dollars are used. Claude chooses again next month. Until then the rule book chooses alone. (card: Claude could not choose: this month's 5 US dollars are used.)

The row Settings › Connections › Claude then reads On, but not choosing · key no longer accepted, or no credit left at Anthropic, or this month's 5 US dollars are used. The line clears by itself at the next answer that works, or when you type a new key. It stays when you close the app. A short hiccup, like no network or Anthropic being busy, shows nothing on the card; it is still one line in the log, as before. The suggestion itself always appears and works: only who picks changes. Nothing is ever bought by the app: Anthropic takes credit from your own account, and you add it there.

The switch Let Claude choose among the suggestions needs a key first. It is off until you turn it on, and it is kept on this device.

The monthly cap. The app counts what each answer costs, in US dollars, from the amount of text used and Anthropic's published prices, and shows it: This month: 0.12 US dollars of 12.00 · 6 answers (invented numbers). It stops asking when the month reaches 5 US dollars, and starts again next month. The page says it costs about a dollar a month. The cap cannot be changed. It is checked before each question, so the last answer can go a little over. The count is the app's own estimate, kept on this device; your Anthropic account has the real bill. An answer that cannot be used is still paid for, so it is counted.

What Claude answered. A list, newest first, of what came back: the time, Kept your plan, Chose: with the change, or No usable answer, the rule book's own pick stood, then the reason and the cost. It shows the last 30 and keeps 200, on this device only. It never holds the key or your plan.

Export for Claude. The button Share the plan as text gives your season as plain text: the phases, your tests and zones (with weight), the last 8 weeks (minutes done of planned per sport, extras, missed and not logged), and the next 4 weeks (sport, minutes, zone words, name and whether done or missed). It opens the usual Send menu (Messages, Mail, AirDrop…). You paste it into the Claude app yourself to talk it over. The app sends nothing by itself, and it works with no key. Once you share it, it is in whatever app you chose.

The suggestion card's Claude pick is made on the iPhone only. A key typed on an iPad or a Mac does nothing for that card. The newer uses below (the look at a draft plan, next week's pick and the swim video check) ask from the device where the key is saved.

New in 2.8, two more uses of Claude. Both are optional, need your key and the Claude switch, count toward the same 5 US dollars a month, and use the same model as before. Unlike the card, they are not a choice among the rule book's: Claude writes words, and the app checks them. Neither changes your plan. What they keep stays on this device; since 2.75 the written weeks are shared between the devices.

Your week with Claude. From Sunday 17:00 until the end of Monday, a card on Today, under the suggestion area, with a green head, YOUR WEEK WITH CLAUDE. Before: Five short lines about the week, and one question to think about., what is sent, and the full-colour button Write my week. After: the question in the head, three to five lines under it, and Written by Claude from this week's numbers. Kept under Settings › Connections › Claude. One for each week; the last twelve are kept and, since 2.75, shared between the devices through iCloud, and listed in Settings › Connections › Claude under the log as Your weeks with Claude. There is no write again.

What is sent for a week: the week's dates, Monday to Sunday; the minutes done and planned for each sport and in all; your five morning words for each day (or no answer); how hard each done session was (1 to 10) beside the plan's own effort text; how many sessions were missed (with the day, the sport and the minutes), moved, changed or dropped; the extras (activity and minutes); how many suggestions were taken, kept or otherwise answered, with the headlines of those taken; and next week's plan day by day (sport, minutes, effort text). What is not sent: your name, notes, session titles, photographs, tests, zones, weight, and any Health or Garmin number.

What Claude is told to do: a calm look back at one week, using only the week's numbers, as five lines of one plain sentence each (at most 120 letters) and one question (at most 140 letters), no praise and no blame, no medical talk, never sleep, only numbers that appear in what was sent, and the question is not advice.

The check. (Until 2.73; since 2.74 only the failing line is left out, see New in 2.74.) The answer is shown only if it has exactly five lines (each at most 140 letters) and a question that ends with ? (at most 160), no blocked words (doctor, sleep, heart, pain and the like), no praise words, no links or marks, none of the rule book's forbidden words (healthy, fit, safe, your heart), no number that was not in what was sent, and the answer ended in the ordinary way. An answer that fails says Claude's answer did not pass the app's check — nothing shown.; it was still paid for, so it is counted and logged. No answer at all says No answer came back. Nothing was changed. When Anthropic refuses (key, credit, the cap) a calm line, Claude is resting, takes the button's place. The card appears only when the plan lives in the app.

Ask about your plan. A small button, Ask about your plan, in the row of small word buttons under the Sessions heading (Print, + Session, Ask about your plan), on the wide Plan page and as a row in Settings › Connections › Claude, opens a page with a blue head card, what is sent, a field (a hint like Why is Thursday's ride only 45 minutes?), three example questions to tap, the full-colour button Ask, and your last five questions with their answers as tiles, YOU ASKED. Clear (red) takes them away. Done closes it (Escape).

What is sent for a question: your question (at most 300 letters); today's date; the phase and the week's number and tag; the rule book's limits in words (twelve lines, with the numbers of your own settings); the names of the zones, without figures; and this week and the next two, day by day: sport, minutes, effort text, and (done) or (missed). What is not sent: titles, notes, tests, weight, and any Health or Garmin number. Since 2.53, only while the app has you ill, resting or on the way back, the app's own illness record goes too: the same lines the Coach gets, without the two rules about change cards, and one line to Claude (rest means no session, however easy; nothing medical).

What Claude is told to do: explain the plan and the rule book in plain British English in at most 120 words, only from what it was given; never change the plan, but point to Move, Change or the suggestion card; give no medical advice; promise no race time; say Zone 2, never heart rate, pulse or HRV; never mention sleep. The answer is checked (at most 900 letters, the same word check, no links or marks). If your question is about being ill or in pain (words like ill, sick, fever, pain, hurt, injury, ache, chest), the app answers itself, That is a question for a doctor. The app's Stop sign page is under Not well? at the foot of Today. (since 2.53 the words are That is a question for a doctor. In the app, the doctor list is under Not well, the button beside the title on Today.), sends nothing, costs nothing and is not in the log.

The log under Settings › Connections › Claude now says what each answer was for: Wrote the week review, Answered a question (with the question). The key, the cost count and the log stay on this device as before. The real service was not called before this release, so how often Claude's lines pass the number check is not known; if too many are refused, that check is the first rule to relax.

New in 2.18, more uses. Same key, same monthly amount, same rule that the app checks every answer and the plan only changes when you tap. (1) A look at a draft plan: up to two tweaks from the rules' menu and three lines, no names sent. (2) Next week, tuned: Claude may pick among the rule's own choices and word the Why: line, marked Picked by Claude from the rule book's choices. (3) Swim video check: six still pictures from a video go to Anthropic with a short request; the answer must be exactly three tips of at most 140 letters, with no words about your body, weight, health or age. The page says about 3 cents; the cost is counted as the other uses are, and the log says Looked at six pictures of a swim length. The video stays on your device and nothing is kept of the pictures. When Claude cannot be asked (no key, no credit, the amount reached, no network), one grey line says so, and the rule's own result stands.

### Your two neighbour apps

From 2.3 this app can pass small notes to AMS Workout Companion and AMS Magic Morning Routine (called Magic Morning), on the same iPhone. It works only once the matching versions of those two apps are installed. Until then none of it shows, and nothing is broken.

How: through one small note kept in the iPhone's password store, which the three apps share. It stays on this iPhone: not in iCloud, not on the internet. It holds this morning's answer and what was done in the other apps in the last 14 days. A note that cannot be read, or is from a newer version, is left exactly as it is, and the app behaves as if there were none. This app only asks whether the other two are installed. It reads nothing else of them.

The morning answer, taken over. If you answered How do you feel? in Magic Morning or Workout Companion, this app takes that answer and does not ask again. Today then shows a line of its own, Feeling good — from Magic Morning (or from Workout Companion), and under it a grey line: Answered in Magic Morning — change it there. You change that answer in the app that gave it; if it changes there the same day, this app follows. This holds on every device (new in 2.4): before, only the iPhone that took the answer over showed Feeling good — from Magic Morning and kept it unchangeable, and an iPad or Mac that got the answer through iCloud showed it as its own and let you change it. Now the answer carries where it came from, so your iPad and Mac show the same line and Answered in Magic Morning — change it there. An answer you give in this app removes that note of origin, and an older version of the app simply ignores it. An answer taken over keeps the time it was given in the other app, so an answer you give later in this app, on another device, is not replaced by it (before 2.5 it was stamped with the moment it was taken over). The five words are the same: Bad, Tired, OK, Good, Great. It is answered once and never twice: the first answer of the day wins. If you answer here first, your answer is put in the note so the other apps can take it. This app never writes over an answer another app gave today, and an answer you gave here is never replaced by another app.

An answer taken over counts as your morning answer here, in every way: it is in the Mornings bars, it goes to your other devices through iCloud, the rule book reads it like any other (two tired mornings in a row can bring a card), and, if Claude is on, it is one of the numbers Claude is told.

Strength ticked from Workout Companion (new in 2.16). Ticks come from two places for strength: Workout Companion (this passage) and, from 2.17, your Garmin watch (see Strength ticked from Garmin; Workout Companion comes first). When Workout Companion noted a finished workout on a day (a finished Sets & reps workout or a gym visit), this app ticks a planned strength session of that day for you. It happens when the app opens on your iPhone and whenever Today appears: a strength session still to do, on such a day, is logged as done, with the workout's minutes as its time (the planned length if the note has no minutes) and its effort from 1 to 10 when Workout Companion noted one. Nothing to tap. Only today and earlier days are ticked (up to 14 days back, as long as the notes are kept), never a day ahead. A session already logged, marked missed or waiting to be sent is left alone (and, since 2.19, a day with no strength session at all gets an extra instead; see the next passage). Each note ticks one session once, so on a day with two strength sessions only the first one still to do is ticked; a second note that day ticks the next one. The session shows a grey line, Ticked from Workout Companion, on Today and on its page. Before 2.16 this took a tap on Log it. Log it now stays only as a fallback, when the tick cannot happen by itself (the note has no minutes and the session has no planned length): then the grey line Done in Workout Companion at 07:40 · 35 min (invented) and the small green button Log it show as before, and nothing is logged without your tap. To undo a tick, open the session and change or clear the log, as with any logged session.

A gym session on a day without planned strength (new in 2.19). Before 2.19 a finished Workout Companion session only ticked a strength session that was in the plan for the same day and still to do; on a rest day or a mobility-only day it went nowhere in this app (it showed only on Body › Gym sessions). Now, when that day has no strength session in the plan at all, the session is added by itself as an Extra workout: Strength, its minutes, its effort from 1 to 10 if Workout Companion has one, counted as training, with the note From Workout Companion. It shows wherever extras show (Today, the week strip, Sessions under Done and All, and Settings → Extra workouts) and adds its time to the Strength row of Week so far, but only when the plan has strength that week. The rules: today and the 13 days before; each Workout Companion session once only, so an extra you delete does not come back; not when that day already has a Strength extra; a day whose planned strength session is still to do is ticked as before; a day whose planned strength is already done or marked missed gets nothing. It happens on the iPhone, where Workout Companion's notes arrive. Garmin strength activities (see below) still only tick planned sessions and never add an extra.

Strength ticked from Garmin (new in 2.17). When your Garmin watch recorded a strength activity, this app ticks a planned strength session for you. It works on any device where your Garmin key is saved: iPhone, iPad or Mac (the key is saved on each device on its own, in Settings → Garmin). When the app opens, and whenever Today appears, it asks Garmin for your activities of the last 14 days. It asks at most once every 10 minutes, and only when a strength session is still to do in those 14 days. A Garmin strength activity (Strength, recorded on your watch) of 10 minutes or more ticks a planned strength session still to do on the same day: the session is logged as done, with the activity's minutes as its time. No effort goes in, because Garmin does not hold your 1 to 10, so How hard was it? can still be asked. Only today and the 13 days before are ticked, never a day ahead, and on a day with two strength sessions only the first one still to do. A session marked missed or waiting to be sent is left alone. A session that already had a log, even one you cleared, is never ticked from Garmin, so when you clear a Garmin tick it stays cleared, on every device. Each Garmin activity ticks one session once, on every device. Workout Companion comes first: on your iPhone a Workout Companion note ticks the session before Garmin is asked, and Garmin then finds it done and leaves it. The session shows a grey line, Ticked from Garmin, on Today and on its page, on iPhone, iPad and Mac. Nothing is written to Garmin, and your Excel copy is unchanged. Without a Garmin key nothing changes. To undo a tick, open the session and change or clear the log, as with any logged session.

Open Workout Companion, a small grey button on a strength session's page, opens Workout Companion. It shows only when Workout Companion is installed. In the other direction, the two apps can bring you straight to Today here.

Stretching. On Progress, in the Load card, one grey line: Stretching: 4 of the last 7 mornings (invented). It comes from Magic Morning's notes, shows only when there are any, and is a count, never a judgement. Nothing reacts to it, and no suggestion uses it.

Mobility count (new in 2.16). On Progress, in the Load card, right under the Stretching line, one grey line: Mobility: 3 from Magic Morning · 1 by hand (invented). It counts every mobility session of your plan that is logged: those ticked from Magic Morning, and those logged any other way (by hand). Missed sessions are not counted. It shows once at least one mobility session is logged, on iPhone, iPad and Mac, and is a count, never a judgement. Nothing reacts to it. Mobility is unchanged in 2.17: it is still ticked from Magic Morning only, and the count is as it was.

Strength count (new in 2.17). On Progress, in the Load card, right under the Mobility line, one more grey line: Strength: 3 of 4 this month (invented numbers). It counts the strength sessions of your plan in this calendar month, from the 1st up to and including today: how many are done, out of how many were planned. A missed session counts as not done. Sessions later this month are not counted yet. It shows once this month has at least one planned strength session up to today (so on the 1st of a month with no strength that day it stays hidden), on iPhone, iPad and Mac. It is a count, never a judgement. Nothing reacts to it.

Mobility ticked from Magic Morning (new in 2.15). When Magic Morning noted that the stretching steps of your morning routine took a minute or more, this app ticks a planned mobility session of that day for you. It happens when the app opens on your iPhone and whenever Today appears: a mobility session still to do, on a day you stretched, is logged as done, with the stretching minutes as its time (the planned length if the note has no minutes). Nothing to tap. Only today and earlier days are ticked (up to 14 days back, as long as the notes are kept), never a day ahead. A session already logged, marked missed or waiting to be sent is left alone. Each stretch note ticks one session once, so a day with two mobility sessions gets only the first ticked, and a morning without stretching ticks nothing. The session shows a grey line, Ticked from Magic Morning, on Today and on its page. The ticking happens on the iPhone, where the notes live, but from 2.16 the grey line shows on your iPad and Mac too (before, only on the iPhone). To undo it, open the session and change or clear the log as with any logged session. Strength is ticked the same way from 2.16: see Strength ticked from Workout Companion, and from 2.17 also from Garmin: see Strength ticked from Garmin.

Today's session shared with Deck Mate and PARAGON (new in 2.8). Settings → Your two neighbour apps → Today's session is shared. This app writes a small today note and nothing else: today's sessions with sport, title, length and whether each is to do, done, missed or a rest day; tomorrow's first session; and the week's time done of planned. No health numbers. The note is kept on this device only: in the iPhone's password store, in the same shared place as the other neighbour note (not in iCloud and not on the internet), and on a Mac also as a small file in the app's own folder. It is rewritten when the app opens or comes to the front and a moment after any change to the plan or a log; it is not written while the app is closed, so a reader shows Open Triathlon when the note is not from today. One link is accepted: it logs today's session as planned, exactly as the Done button does, but only for a session of today that is still to do, has a length, when logging is allowed on that device and the plan is loaded. In every other case it only opens the session and changes nothing. Deck Mate's key and PARAGON's line are not in this version yet: this is only the side of this app that they will read.

None of this changes your plan. The only things that enter this app from the neighbours are your morning answer, a strength session you log yourself with Log it, from 2.15 a mobility session ticked from Magic Morning, from 2.19 an Extra workout for a Workout Companion gym session on a day without planned strength (you can delete it), and, from 2.8, the one link that logs today's session as planned.

### Progress

The button The race, with the flag, beside the weeks to go (before 2.4 only the flag) holds what the race is — distances, where, and the day — and under it the phases of the season: each one's colour, its name, how many weeks it lasts and how many sessions it holds. Each block of the bar carries that number too, where it is wide enough to hold it. Under the bar, how many of the phase you are in are behind you.

Every figure is worked out from your sessions each time the screen opens; none of it is stored. Once the plan lives in the app, the line at the foot of the page, the Missed or moved card and Your zones no longer speak of the workbook. Lengths of time are written one way: 1h 10m, 45m, 66h 08m.

Fitness and freshness: each session is turned into what it cost — an hour at your threshold heart rate is 100, an easy hour far less, because hours alone cannot tell an easy week from a hard one. Six weeks of those costs is fitness, the last week is fatigue, and the difference is how fresh you are: under zero is carrying work, over zero is rested. It uses your heart rate where you recorded it, your effort where you did not, and the zone the plan asked for failing both.

The road: weeks to the race, the phases as one bar with today marked on it by a thin green line — each phase in its own colour, cool early in the season and warm near the race, today's at full strength and the weeks ahead faint — sessions done (the card says done so far, of 84 in the plan, with invented numbers), hours banked against hours due. Is it working: distance per heartbeat, the first half of your logged easy sessions against the last, one sport at a time — it says nothing until eight sessions of a sport carry a distance, a time and a heart rate. Twelve weeks: the hours you did against the line the plan asked for, counting only weeks that are over — a week still being lived would show the sessions left in it as hours missed. Then what was kept: done, missed, unanswered (So far reads, with invented numbers, Of the 84 sessions due up to yesterday, 82 were done); how many in a row now and the most in a row; which sport runs behind, and where the hours went, each figure right beside its name; missed against moved.

Load sits directly under Fitness and freshness. Three figures: this week so far, last week, and your usual week, which is the average of the four finished weeks before this one. Under them, eight weekly bars. Load is minutes times how hard it was (1 to 10): a 60-minute run at 5 counts 300.

A solid purple bar is what you did in the plan. A dotted purple bar is outside the plan — dotted means outside the plan here as on Today: your extra workouts, and workouts in Apple Health that are in neither the plan nor your extras, such as a hike or the gym, if they are at least 10 minutes long. Breathing and meditation are left out. Counts as training does not decide this: a hike is load either way.

Where you gave no number, the app uses the plan's zone: Z1 counts 2, Z2 counts 3, Z3 counts 5, Z4 counts 7, Z5 counts 9. Where there is no zone either, it counts 3, which is easy. The card says how many were guessed. Health workouts of the last 14 days without a number are listed there with a How hard? button; your answer is kept in the app's diary and reaches your other devices through your own iCloud.

Mornings: a row of fourteen small bars showing how you felt each morning. Taller means better. A gap means you did not answer.

Progress only shows. It suggests nothing and changes nothing in the plan. It counts the same whether the plan is in Excel or in the app. Sleep is shown and never leads to advice.

New in 2.8: new cards on Progress, under the cards that were there before. The first four stand in this order: Month in review, Steady weeks, Your bests, Tests (on a wide window side by side, in two columns). The tiles are lightly tinted purple, as the tab is, and the tiles of a card stand in equal rows.

Month in review. A purple head card, MONTH IN REVIEW, November 2026 (invented). Tiles: Hours (done of 16h 40m planned), Sessions (done of 8 planned), Plan followed (the same figure as the Plan page, like 7 of 8 sessions, as on the Plan page) and Longest session; Hours per sport (each with its bar, like 2h 30m of 3h 00m); How you felt (your morning words counted: Bad 0 Tired 1 OK 0 Good 2 Great 0, or No morning answers this month); and a closing line like 7 of 8 sessions done, 14h 20m of 16h 40m planned. Longest: Bike, Wed 9 Sep, 2h 30m. It shows the month before today, so from the 1st on. Earlier months lists every finished month back to the plan's first; a tap shows it. Extras are not counted in the hours, as on the Plan page.

Your bests. Longest ride, Longest run and Longest swim (the time, the distance beside it when you logged one, the date; a grey line Farthest: … only when another session went farther), Biggest week (hours done, Week of …) and Longest row of weeks (Ending the week of …). The three session tiles open that session. Only logged sessions of the plan count, never missed ones and never extras.

Tests. A tile each for Threshold pulse (bpm), Bike power (FTP) (W) and Swim pace (per 100 m): the newest value large beside the name, a grey line (Steady since Test 1, Was 200 at Test 1, or First value, Test 1), and a small chart with a large purple dot for each test, a faint line between them and the test's first day under each dot (14 Sep). Equal values stand at the same height. On the swim chart higher means more seconds, so slower; nothing is judged. A tile is there whenever at least one test has a number for it; with no numbers at all the card is not shown.

Steady weeks. The tile WEEKS IN A ROW WITH THE PLAN FOLLOWED: the number large with weeks, then twelve small squares, the oldest first, a full purple square for a week with the plan followed and an outlined one for a week not followed, with now under this week, and a short key under the squares: a full square is followed, an outlined square is not followed. A week counts as followed when the Plan page's figure for it is 90 percent or more (one number in the app, tested). This week adds one when it is followed, but never breaks the row; a week with nothing due counts as not followed. It is calm: no prize.

Time in zones. Under Fitness, Time in zones · this week: Z1 to Z5, the minutes beside each name, a slim purple bar each, and a line in words for last week (· last week …). A grey line of what the plan asked for appears only when this week's sessions name zones. The minutes are the pulse zones as Garmin counted them over this week's recorded sessions (read from Garmin's list of activities), shown only. The shape of Garmin's answer is guessed and was not tried before this release.

Niggles. A card with a purple head, NIGGLES, 4 noted on 2 places, each place (left and right counted apart) with how often and since when (Left calf · 3 times since Mon 2 Nov), then every note by date, the most recent first, and the grey line If something hurts, the doctor list is under Not well, the button beside the title on Today. A notebook, not a diagnosis.

Report as PDF. A full-colour purple button, Report as PDF, with a share mark, on the month card. It opens a page that lists exactly what the PDF holds, with Make the PDF (purple) and Cancel (Escape). The PDF is A4: page 1 has the month's facts, hours per sport, a table week by week (done of planned for each sport), tests and zones; page 2 (and more only beyond 40 sessions) has your morning words for each day and the list of sessions (day, sport, title, planned, done or Missed, how hard). It goes to the share sheet to send to a coach or a doctor; on a Mac it is saved through it. The paper is always light. The PDF was never opened on a real device before this release.

New in 2.18, fitter at the same pulse. A filled rose card under Time in zones, FITTER AT THE SAME PULSE: lines like Run: 5:58 /km in Sep → 5:41 /km in Nov at the same pulse and one for the ride in km/h, a slim bar for each month with the figure beside the month, and Tap for run and ride side by side. The page shows the run (pace, and power when there is enough), the ride (speed) and How it is worked out. It uses runs and rides of 20 minutes or more whose average pulse is in your zone 2 band (from your zones, else your threshold pulse times 81 to 89 percent), the middle value of each month, from September to now. A month with fewer than 2 such sessions shows a dash and says too few. Run power needs 2 sessions with power. A slower month is said plainly. It reads Garmin at most once in 30 minutes.

New in 2.18, the week's scores. In Time in zones, a line like On target: 9 of 11 sessions this week (invented): the sessions of the week that have a score (see On a session's page).

New in 2.19, Routes. A card ROUTES on Progress: this month's outdoor routes from Garmin on a small map, each sport in its own colour, and a line like 12 routes · 5 runs · 6 rides · 1 hike (invented numbers). The card's map is taller on iPad and Mac than on iPhone. Tap it for the Routes page: a full map you can move and zoom. At the top the month with ‹ and › to go back and forward. Chips Run, Bike, Swim and Hike in their colours: filled means shown, outlined means hidden. Tap a route for a small plate with the day, Garmin's name for it, the distance in km and the time. Done closes the page, on every device, and Escape does on the Mac (fixed in 2.19.3). Outdoor means runs, rides, open-water swims, hikes and walks with a GPS track; a treadmill run, an indoor ride, a pool swim and the gym are not. Routes come from Garmin, so the device needs your Garmin key; without it the card says Routes come from Garmin. Add your Garmin key in Settings › Garmin. Up to 20 new routes are read each time you visit (Reading 4 of 12 routes…); each is kept on that device, so a route is read only once. Unchanged: the route on a done outdoor session's own page (since 2.8). New in 2.19.3: while the routes are being fetched the card says Reading your routes…; when Garmin did not answer it says Garmin did not answer just now. Tap to try again. (a tap opens the map page, which tries again); and No outdoor sessions this month yet. only when Garmin answered and the month really has none. The Routes page says the same. The map first frames the area where most routes are (routes whose middle is within 25 km of the middle of the month's routes, when that is at least half of them); a far-away hike is still drawn, move or zoom the map to see it. Several parts of the app asking Garmin at the same moment now share one Garmin pass, fetched once, so none of them stays empty. Routes only show; they change nothing in the plan.

New in 2.20, the top of Progress. Right under the title, eight colour tiles: Race, Fitness, Load, Zones, Routes, Kept, Bests and Month, each with its own colour and a figure (Race: 14 weeks to go; Fitness: 52; Load: 6h 10m this week; Zones: 1h 40m in zone 2, or a dash until Garmin has answered; Routes: 9 this month; Kept: 7 of 8 done so far; Bests: 5; Month: November). All invented. iPhone shows two columns of tiles; iPad on its side and the Mac show four. Tap a tile and the page scrolls to that part.

New in 2.20, the pinned row. Once the tiles have scrolled out of sight, a slim row of the same coloured chips stays at the top. The chip of the part you are looking at is filled; the others are pale. Tap a chip to jump to its part. Scroll back to the top and the row goes away, because the tiles are there again.

New in 2.20, where a part starts. The first card of each part has a strip of the part's colour along its top edge.

### Your zones

A session's Z2 or Z4–Z5 is a pill on its screen. Tap it and the app says what that is for you this season — heart rate always, bike power on a ride once an FTP is entered, the swim paces on a swim — from your latest test. Between tests the app can offer new zones when your sessions show you got stronger (see Zones that keep up below), but it never changes them itself: you tap Use the new zones or Keep mine. While the plan is in Excel, the zones are read from the Test Results & Zones sheet of your workbook. Once the plan lives in the app, the zones start from the numbers the workbook held on the day it moved, and follow the newest test you enter in the app. The sheet that opens from a zone is as tall as what it says, each figure right beside its name.

Entering a test: Settings → Your zones has a section, Your tests. The green button Enter a test result comes first. Under it are the tests that have numbers, newest first. Then one card, Still to come, lists the tests the plan has but that have no numbers yet.

The page has one row for each box: Threshold pulse, Bike power (FTP), Swim pace per 100 m (minutes and seconds, like 1:50), Weight, First day, Last day and Notes. Leave a box empty for not tested this time, but give at least one number. The last day cannot be before the first. The ranges are a pulse of 80 to 220, FTP of 50 to 500 W, a swim pace of 1:00 to 4:00 and a weight of 35 to 150 kg. The boxes stand in one column, starting at the same place whatever the length of the name.

Same as the last test fills the four numbers and leaves the days and the notes alone. Cancel closes the page; Save keeps the test. Save never greys out: if something is missing, a red line above it says what. A grey line says which test the entry becomes. It fills the next test the plan has waiting for numbers, like Saves as Test 3. If none is waiting, it becomes a new test.

The zones follow the newest numbers at once. The app stores what you enter and does not judge it. Before the plan lives in the app, a test is entered in Excel as before.

The whole sheet, the current numbers and the words it uses, is under Settings → Your zones.

The numbers come from your latest test row. While the plan is in Excel, the zone tables are your sheet's own sums, which Excel works out. If another program saves the file without those answers, the tables show a dash until you open the plan in Excel once and save it. A spreadsheet copy made by the app keeps the zones sheet as it was.

New in 2.18, zones that keep up. Between tests, a fuchsia card ZONES FROM YOUR SESSIONS (on Today and at the top of this page) shows what your recent sessions point to: tiles like THRESHOLD PULSE 160 → 164 bpm, RUN POWER none yet → 258 W and SWIM PACE 1:52 → 1:49 per 100 m (invented), the sessions it comes from, and two equal outlined buttons: Use the new zones and Keep mine. Use the new zones enters a test result named Your sessions, with the note From your sessions · run power 258 W, placed after your last test with numbers so that the plan's own coming tests still fill in; the zones follow at once; Changed — Undo lasts for the rest of the day and removes the entry on every device. Keep mine hides that offer until your sessions show clearly more again, or for 6 weeks.

How the offer is worked out. From the last 42 days of sessions: in each, the best steady stretch of laps lasting 20 to 30 minutes (lap pulse within 15 beats of each other, power within 25 percent) gives a pulse estimate of 95 percent of that stretch's pulse; run power counts only from a stretch at 96 percent of your threshold pulse or higher, at 95 percent of its power; in the pool the fastest lap of 400 m or more plus 3 seconds per 100 m. The offer shows when at least two sessions are 3 beats, 2 percent of power or 2 percent of pace better, using the second best. It never offers lower numbers. A real test still comes first and replaces the offer.

Run power zones. A gold card, RUN POWER ZONES, once a run power is known: Z1 up to 80, Z2 81–88, Z3 89–95, Z4 96–105, Z5 106 percent and above of run threshold power, in watts. A run session carries a pill like Power 203–220 W beside its zone pill. Bike power (FTP) is not estimated from sessions, only from a test.

### Your race page

Where. Settings → Race and kit → Race; on Progress, The race, open, Open your race page ›; on the Plan numbers card, To the race, Race page ›; and the race's flag in the wide season bar. Over another page it is a sheet with Done. There is no race flag on Today.

Red is used on the race page for the head card, the headings and the names on the tiles only; every action button is the plan's blue, and only Remove and Untick all use the red of taking away. On an iPad the five leg tiles stand in one row. The head card is race red: RACE, the race's name and date from your plan, and a big countdown, like 228 days with 32 weeks and 4 days under it (in race week 5 days; on the day Today; afterwards Done · Sun 11 Jul).

Your plan for the day. Planned finish 5h 57m (invented), the sum of the times you typed, and, if not all are typed, So far … · 3 of 5 times typed. Five tiles, Swim, T1, Bike, T2 and Run, each with your time, the distance in words only when the race's name says half, 70.3, sprint, olympic or full, and your own line, like pulse Z2. Type your times opens a page (Cancel/Save): legs as h:mm, changeovers as m:ss, with a note for each. The times you type stay yours; the app's own forecast and pacing are separate cards below (new in 2.18).

Fuel plan. Tiles for Before, Bike and Run in grams; for the bike and run also a figure in grams an hour, worked from the leg time you type. Under them your own rows. Add a row adds one; Arrange or change lets you drag by the handle of three lines, tap a row to change it, or Remove, with Cancel and Save. A row's grams are the grams for that row over the whole part; the screen says so.

Kit checklist. packed 7 of 22 (invented), in groups Before, Swim, Bike, Run and After, starting with 21 items. A green circle with a tick means packed; tap to pack or unpack. Untick all asks Untick all N packed items? (red action only on an iPhone; a tap beside it keeps the ticks). Change the list renames, removes, adds to a group and drags within a group, with Cancel and Save.

Kept in the extra file, one entry for each of pacing, fuel and checklist, under the race's day; so it follows you between devices. The checklist is one entry holding the items and the ticks: when you tick on one device and change the list on another while both are offline, the later one wins whole. Dragging was not tried with a real finger or pointer before this release.

New in 2.18: the page has more under the red head card. Their colours only tell the cards apart (indigo, orange, and the section colours below); red stays the race. In order: the race-day forecast, Course pacing, where you would gain most, tune-up races, race week and the race report.

Race-day forecast. An indigo card, RACE-DAY FORECAST: a range for your finish (like 5h 30m – 5h 55m, invented) with the words Your likely finish time, from your fitness, the course and July weather; a tile each for Swim, T1, Bike, T2 and Run, each a range with likely; small bars THE MIDDLE, WEEK BY WEEK; and the grey line Narrows as the race gets closer · worked out Mon 30 Nov. A part it cannot work out says Not enough yet and what is missing. How: swim = your swim pace plus 4 seconds per 100 m over 1900 m. Bike = the middle speed of your steady rides, longer for the course's climbing (0.3 percent per metre climbed per km) and for each degree above 20 (0.4 percent). Run = the middle speed of steady runs, 4 percent fade, the course's hills (0.4 percent per metre per km) and each degree above 15 (0.5 percent). Steady means a pulse of 81 to 95 percent of your threshold pulse, a ride of 60 minutes or more and not indoors, a run of 30 minutes or more; there is no run test, so the run comes from those runs. T1 and T2 come from the course (7m 30s and 5m, estimates). The range is wide far out (about 12 percent of a part with 300 days to go) and narrows to about 2.5 percent; swim is 0.6 and run 1.1 times that, 3 percent more with fewer than 3 steady sessions, and T1 and T2 are always 20 percent either way. It is a forecast, never a target or a promise. The times you type under Your plan for the day stay yours.

Course pacing. The full-colour button Course pacing opens the bike and the run in sections: kilometres from–to, the kind (Flat blue, Rolling indigo, Climb orange, Downhill purple, Turns amber, always beside its word), a note, a pulse range and a power range, and a slim bar as long as the section. Bike pulse is a share of your threshold pulse (flat 85–90, rolling 84–89, turns 83–88, climb 81–87, downhill under 85), bike power a share of your FTP (flat 75–82, rolling 74–80, turns 70–78, climb 72–78, downhill up to 60). Run pulse: first lap 82–88, middle 85–90, last 87–93, climb 3 points lower; run power is the same shape as a share of your steady runs' foot pod power. The Jönköping course is built in (1.9 km swim, a 90 km bike with about 820 m of climbing split at the aid stations at 21, 39, 58 and 79 km, a 21.1 km run in two laps with about 150 m, a July high of 22 degrees). Any other race gets a flat 70.3 course. Sections are approximate.

Where you would gain most. An orange card: for each part a line like Bike: 14 min behind the middle of your age group — the biggest gain (invented), a slim bar, and a grey line with the minutes from the fastest quarter. Changeovers have a row but are never named the biggest gain. The row Age group 45–49 · from Garmin has Change: a page with Cancel and Save for another group or From Garmin (the group comes from the age Garmin holds, as a five-year group in the race year; the age itself is never kept). The comparison is with the men's results of this race in 2019, 2022 and 2023: the middle and the 25th percentile (the fastest quarter). It says what is and never judges.

Tune-up races. Under the countdown: a red tile for each (TUNE-UP RACE, name, date, start, distance, place) and the button Add a tune-up race. The page asks for Name, Date, Distance (Sprint, Olympic or Other with km), Place and Start time, with Cancel and Save, and a saved one can be taken out. After Save, the card Make room for the tune-up lists every change with Take it and Keep my plan; see Changing the plan. The card shows on Today until you answer, and on its day in the week board a small red chip, Tune-up race. A tune-up less than 21 days from the main race, a test in the tune-up days or a day already past changes nothing, and a grey line says so.

Race week. From 7 days before a race, the card Race week · 5 days to go (here and on Today) opens a page with a card for each day, each its own colour, with things to tick (the tick means done), a RACE MORNING timeline worked back from the start (wake up 3 hours before, breakfast 2h 45m, leave 2 hours, changeover set-up 1h 45m, wetsuit 25 minutes, start), Change the start time (the race's own start is assumed to be 08:00 until you type one) and Open your kit list. A sprint, an Olympic and any other race get a list with 7 items fewer. The ticks follow you between devices.

Race report. For a past race (and on Today for 7 days after it) a card Race report opens: your total, a tile for each leg (like Bike 3h 02m · planned 3h 00m) with a slim bar and a dark mark for the plan, distance, Garmin's own speed (swim per 100 m, bike km/h, run per km) and pulse, then What to keep (the steadiest leg, the leg that drifted most, the changeovers, no judging) and the full-colour button Share as PDF (A4). A tune-up has one too; its plan shows only if you typed one. It is read from Garmin's multisport recording once for each race day and kept. The leg split was only checked on an old race's swim, transition and bike parts.

### Shoes and bikes

Settings → Race and kit → Shoes and bikes counts kilometres. A slate card tells how many are in use, and each shoe or bike is a tile: its name and kilometres (Blue runners · 412 km, invented), its kind, In use since Wed 16 Sep, how many runs it has (14 runs, 3 without a distance), and a bar to a limit you set, 412 of 700 km. The bar's coloured part is what is done and the outlined track is what is still ahead of the limit; past the limit one grey line says Past the 700 km you set, with no red.

The kilometres are the starting kilometres you typed plus the logged distance of the done run sessions (for shoes) or bike sessions (for a bike) on the days it was in use. A kind Other counts only its starting kilometres. Extras outside the plan and brick sessions are not counted, and the tile says how many sessions were left out for want of a distance.

On a tile: Use from today and Put aside (switching sets a date; the other of the same kind is put aside that day) and Change. An item that is put aside reads Not in use now. Add shoes or a bike opens a page with Cancel and Save; Retire and Remove both ask first (the question shows the red action only; a tap beside it keeps things as they are). A retired one keeps its final figure in the list under it. Each pair of shoes or bike is its own entry in the extra file, so two devices can edit two pairs and both win. They follow you between devices.

### In your calendar

Settings → Calendar → Put them in writes every session from today to the end of the plan into a calendar called Training: at six in the morning (or the hour you set), each as long as it is planned, one after the other on a day with two. Each is headed by the sport and its length and nothing else — Run 35, Swim 40, Bike 2h30min — with the session's own words in the notes. A rest day is an all-day event. The events float, so six stays six wherever the phone is.

Or choose All day, and every session becomes an all-day event on its own day instead, still headed by the sport and its length.

The app keeps them right: a moved session moves its event, a changed session rewrites it, a session that disappears or is taken out of the plan takes its event with it, and a new session made in the app gets one. Days already behind are left as they were. The Training calendar is the app's own — from today onwards it holds the plan and nothing else — and Take them out removes it. The Training calendar is written by your iPhone only. On an iPad or a Mac, Settings → Calendar says Kept by your iPhone, and the calendar appears in Calendar there through iCloud.

### Sending a session

The button Send at the top of a session (before 2.4 only a share mark) offers the whole session — the brief, for a training partner — and, once it is done, what you did: one sentence for the person at home, with the time and the distance. Photos on the session go along. Heart rate and effort never do. A photograph's share mark says Send too.

### Speaking instead of typing

Any box takes dictation: the microphone on the keyboard.

### What this app does not do

It never changes your plan by itself. Everything in the plan is written because you tapped something, with one exception: since 2.15 and 2.16 a mobility or strength session ticks itself when Magic Morning, Workout Companion or (2.17) your Garmin watch noted the workout. That is only the done tick, and you can change or clear it. Since 2.19 a Workout Companion gym session on a day without planned strength is also added as an Extra workout; it is an extra, not a change to the plan, and you can delete it.

It does not follow your Excel file once the plan lives in the app. The file stays as it was; the app's spreadsheet copies are the way to have a workbook again.

It is not a coach. How you feel, how hard it was, your sleep and your load are shown to you. The only advice is in the cards you may take or keep (the suggestion card, Next week, tuned, the zones offer, the tune-up room and a new plan), and none of them uses your sleep. Words like On target and Too hard describe a session, never you. The grey lines about eating, drinking and protein are common habits of sport, the same for everyone.

It does not put workouts on your watch yet. The Garmin Connect card only lists the steps, so that you can build the workout there yourself. Sessions on the watch itself wait until March, as you decided.

It sends nothing anywhere but your own iCloud (the plan, your answers, and the iPhone's Health numbers) and, only when you have saved a key, it reads your own numbers from Garmin. While Dropbox is connected, your iPhone also saves a spreadsheet copy of the plan in your own Dropbox. Only when you have typed your own Anthropic key and switched Claude on does it send the choices, the days, the week's numbers and the questions listed in Claude built in to Anthropic, straight from your iPhone. Export for Claude sends nothing by itself. While the weather line on Today is on, your place, rounded to a tenth of a degree, goes to Open-Meteo, a free weather service, and nothing else of yours does. Notices, Spotlight and Siri are made on your devices. Nothing goes to your watch. The notes to Workouts and Magic Morning stay on this iPhone.

Garmin's numbers (on Today and on the Body page), the Plan page and the sync dot show things. None of them changes your plan or says what you should do (the one exception, since 2.17: a Garmin strength activity can tick a planned strength session, see Strength ticked from Garmin). A suggestion changes your plan only when you tap Take it. On a suggestion card Claude picks only among the rule book's choices; Your week with Claude and Ask about your plan only write words, and change nothing.

It is not a doctor. A suggestion, Stop sign and I'm ill are training rules, not medical advice. For anything about your health, ask one.

### Signs in this app

Links from other apps (2.11)
• Nothing on the screens is new. A link such as amsworkoutsync://body only opens that page; it changes nothing and adds no mark or colour. The colours on Deck Mate's Triathlon keys are Triathlon's own page colours: Today green, Plan blue, Body pink, Progress purple, Settings slate.

Fixed meanings, everywhere
• Green tick: done, and nothing else.
• Red: missed, taken away, or a warning.
• Moon: a rest day.

The five tabs
• Each tab has its own colour: Today green, Sessions blue, Body raspberry, Progress purple, Settings grey. The tab you are on fills its whole fifth of the bar.
• The little swim, bike, run and strength marks on the tabs are decoration only. They do not mean swim, bike, run or strength there.

Colours of the sports, everywhere
• Blue is swim. Yellow is bike (and brick). Light green is run. Orange is strength. Teal is rowing. Violet is mobility and yoga. Red is race. Grey-blue is rest, and also meditation, breathing, walks, hikes and skiing. On the week card's key, Rest / not a plan sport has a row of its own. Light blue-green is anything else.
• A round badge in a sport's colour, with its own hand-drawn mark, says which sport a session is.

Today, the week card
• Solid block: recorded.
• Lighter block of the same colour: still to do. It is a little brighter at night; it is the same sign as by day.
• Hatched block (diagonal lines): marked missed.
• Dotted block: an extra you did outside the plan.
• Small green tick on a block: that session is recorded. A paler tick: that extra is done.
• Moon in a day's column: a rest day.
• Green disc behind a day letter: today.
• Thin line under the hours: how much of the week's planned time is recorded.
• Little notch on that line: where the week should be by the end of today.
• Row of small green blocks under it: extra time that counts as training, one block a quarter of an hour.
• Amber block in that row: one full hour of it.

Today, the morning
• Five faces, Bad, Tired, OK, Good, Great: tap one to say how you feel. Once a day.
• Feeling good (or the word you chose) on the morning line: your answer. Tap it to change it.
• Grey words in quotes under the morning line, like "slept badly": your own comment for the day. Tap it to change it. It is only your words and leads to no advice.
• Feeling good — from Magic Morning (or from Workout Companion), grey, on a line of its own: the answer came from that app. It is changed there, not here.
• Grey line Answered in Magic Morning — change it there.: under that answer, it says where to change it.
• Green bracket after a figure: better than your own normal of the last two weeks. Red bracket: worse. Grey bracket: about as usual, or not enough days yet to know your normal.

Today, the cards
• Green circle with a white tick and a green frame: the session is recorded.
• Red frame and the red word Missed: you marked it missed.
• No frame: still to come.
• Grey words Waiting to sync (and the grey waiting headline on a session's page): logged on this phone, not yet written into your plan in Dropbox. They are grey, not green, because green means done only. You only see them while the plan is in Excel; once it lives in the app, nothing waits.
• Pale blue ground under Tomorrow: everything on it is tomorrow's.
• Moon on a grey badge: a rest day, with nothing to do.

Today, top and warnings
• Orange TEST COPY: the app is working on a test copy of the plan, not the real one.
• Sending… or a number waiting, in a grey outline: logging is on its way to Dropbox. (Only while the plan is in Excel.)
• Card with a red frame and a green button Send it now: logging has waited more than a day. The frame is the warning; the button is the way to put it right, so it is green. (Only while the plan is in Excel.)
• Grey words The plan is on its way from iCloud, at the right of the heading on an iPad or Mac: the plan has not reached this device yet. Nothing to do.
• Grey line No plan yet — Settings → Your plan brings it in. on a first run: there is no plan here yet.

A session's screen
• Solid green button with a tick and the time: done, exactly as planned.
• Row of numbers 1 to 10 (How hard was it?): 1 very easy, 7 hard, 10 all out. One tap saves it.
• Green outlined buttons: log details, or log it after all.
• Small heart on Log details or Fill from Garmin: Apple Health holds numbers from your watch for this session. The heart means that and nothing else.
• Grey pill with a camera and a number (on the Move page and in the list of extras): how many photos it has.
• Pill with a › at the end: tap it to see what that zone means.
• Red outlined button: Missed.
• Blue: changing the plan — Move (with +1 day to put it on tomorrow), Change, + Session.
• Small mark with the words Counts as training, on an extra: it counts as training time.
• Grey line under the figures: a general habit about eating, drinking or protein. Only text; it asks nothing.
• Show the steps / Hide the steps: opens and closes the Garmin steps on the session's own page. Nothing goes to the watch.
• Share mark with the word Send, top right: send this session, or what you did, to somebody. Photographs have the same Send.
• Round grey pen: correct the figures you logged — what you did.
• Button Change: alter what is planned — the day, the sport, the length. It is there only while the plan lives in the app (not on an Excel plan, and not while you are going back to Excel).
• Red button Take out of the plan, at the bottom of Change session: it takes the session out. You can undo it.
• Green edge round a box in a form: you changed that box (also on Change session).

Sessions tab
• Four numbers, Upcoming, Done, Missed and All: the one you chose is in a blue box. All is Done plus Missed plus Upcoming; rest days are not counted.
• Bar under them: solid blue is recorded, hatched blue is missed, light blue is still to come.
• + Session: make a new session in the plan. Only once the plan lives in the app.

Moving the plan in, and where it lives
• Green word same: the two figures agree.
• Red word differs: the two figures are not the same. The plan does not move while anything differs.
• Everything matches.: every figure and every session is the same on both sides.
• Looked odd in the file: a value that looks strange. It is shown, not mended.
• Lives in this app, in Settings → Your plan: the plan is kept in the app and Excel no longer follows it.
• Red button Go back to Excel: writes the plan as it is now into your Excel file and makes Excel the plan's home again. For three weeks only.
• Grey Undone in Changes to the plan: that change was undone. It stays in the list.
• Before and Now in that list: the plan as it was, and as it is now.
• Red button Put this copy back, in Safety copies: the plan goes back to the start of that day. The plan as it is now is kept aside first.
• Red line above Save on the test page, or at the top of Safety copies (before 2.19 also Thursday rides): what is missing or what went wrong.
• Grey line above Save on the test page: which test the entry becomes.
• Green line after Put this copy back or Add rides: it is done.
• Before → after in Thursday rides: a week's time now, and with the rides added.

Progress tab
• Big purple number and the button The race, with the flag: time to the race. Tap it to see what the race is. The flag means the race everywhere.
• Coloured blocks in the road: the phases of your build, cool early and warm near the race. The strongest block is where you are now, the ones behind you a little lighter, the ones ahead fainter.
• Thin green line across the road bar: today. Green is today everywhere.
• Green arrow up, red arrow down, grey arrow across: you travel further per heartbeat, less, or the same.
• Purple line with pale fill: your fitness. Red dashed line: your fatigue.
• Solid purple bar in Load: load from sessions in the plan.
• Dotted purple bar in Load: load outside the plan.
• How hard? button: a Health workout with no number yet. Tap it to give one.
• Small Mornings bars: how you felt each morning. Taller is better. A gap is no answer.
• Purple bars in the hours chart: hours done each week. The line over them: hours the plan asked for.
• Red words like plan 30% +5: your hours have drifted five points or more from the plan's mix.
• Red sentence about sessions never recorded: they are behind you and you did not say done or missed.

The sync dot (Settings → iCloud, the foot of the side list on iPad and Mac, and the page an iPad or Mac shows before the plan has arrived)
• It always comes with its words; the dot alone means nothing.
• Green dot, Same on all devices: the plan here is the same as on your other devices. It is a dot, not a tick: the green tick still means done and nothing else.
• Green dot with other words, like 2 things were taken out by your Mac — see Safety copies: the plan is the same on all devices, and a meeting took something out of this device's plan. A copy of it was kept. The words go once you have looked.
• Amber dot, On its way: the plan is travelling between your devices, or this device is still waiting for iCloud to say what is there. It is a dot; the amber block under the week card still means an hour of extra time.
• Grey dot, iCloud is off: this device is not signed in to iCloud, so its plan is not shared.
• Red dot: a problem, and the words say which. Nothing was changed on this device because of it.
• Plan from your iPhone · 214 sessions, beside a green dot: the plan has arrived here and opens in a moment (invented numbers).

On iPad and Mac, the Plan page
• Side list: Today green, Plan blue, Sessions blue, Body raspberry, Progress purple, Settings grey. The row you are on has a pale box. Plan and Sessions share their blue because both are about the plan. Blue is the plan's colour on this page too: the chosen word of the switch Week · Month · Year, + Add, Undo, and the frame round a day while you drag.
• Small green outlined buttons, Previous, This and Next: move along. They change nothing in the plan.
• Season bars: a taller bar is more planned time. The colour is the phase, cool early and warm near the race. Small letter E above a bar: an easy week. Small letter T: a test week. On wide bars the whole words Easy and Test stand there instead. The key under the bars says it (E = easy week · T = test week). Pale never means an easy week: in the Year squares and in By sport, as on the week card on Today, pale means still to do, and only that.
• Clear outline (dark by day, light at night) round a bar or a run of bars: the week or the month you are looking at, and on Year every bar of the season.
• Outline with no right side, on Year: the plan goes on past the race, so the year goes on past the bars.
• Thin green line with the word Today: where today is in the season. Flag at the right: the race, with its name and date. The flag means the race everywhere, also on the badge of a race day.
• Green day name on the week board, green Today in a month cell, and a pale green column: today. In the Year squares a dark outline is today; the key under the months shows it beside Today.
• Green month name on Year: the month you are in.
• Blue frame round a column or a cell while you drag: where the session will land.
• Hatched edge, red frame and the red word Missed on a card or chip: you marked it missed. Green circle with a white tick: done.
• Dotted card under a thin line in a day: an extra you did, with the paler tick, as on Today.
• Year squares: solid, recorded. Pale, still to do. Hatched, missed. Grey empty outline, a rest day. Red, race day. Dark outline, today. The colour is the day's main sport. At night the pale squares are brighter so the sports can be told apart; it is the same sign as by day.
• Green +2 more at the foot of a month cell: more sessions than fit; tap it to open that day's week.
• Purple bars in Load · last 12 weeks, up to today: the load of each week, this week the strongest. In By sport, a solid bar is done and the pale part is still planned.
• Undo, beside the line that says a session moved: it lasts eight seconds.
• Calm grey line under it, such as Friday is your rest day.: your move breaks a rule of the rule book. The move is made all the same.

Body
• Raspberry (a deep pink): the Body page, and only that. Its heading, its top card and its tab.
• Heart with a pulse line: the Body page. It is not the small plain heart on Log details, which means Apple Health holds numbers from your watch.
• White bar over the Body Battery curve, with its words above it, like Run −17, and a thin white line down from each end: a workout of today, as long as it lasted, and the points it cost. Tap it to open its session, its extra, or its facts from Garmin; the tap only opens a page and changes nothing. Lighter and pale never mean a workout; they keep their one meaning, still to do.
• Thin line across the whole 24 hours behind today's curve, with the word yesterday at the top right of the card: yesterday's Body Battery, for comparison only. It is neither pale nor dotted, because pale already means still to do and dotted already means an extra outside the plan. It is not a workout and not a goal.
• White dot at the end of the curve: now. The rest of the day stays empty.
• Small grey dash – in a tile's row of bars: no reading that day. It is never a zero.
• Bold green weekday letter under a tile's last bar: today. Green is today everywhere.
• Grey line under a figure, like your normal 42–55: your own normal from Garmin. It is not a promise or a score.
• Grey outlined box with the word normal behind the bars of HRV or Resting pulse: your own normal. It is not a goal.
• Word filled raspberry in the switch 7 days · 4 weeks · 12 weeks: the span you chose.
• A bar named by a date in 4 weeks or 12 weeks: one week, named by its Monday. The last one has a bold green name: this week, which holds today.
• Seven small curves in Body Battery · last 7 days: one day each, with a white dot on today's: now.
• Grey line like 3 of 3 in your normal range: where three numbers sit against your own normal. No colour, no advice.
• Slim raspberry bar in Training load, with a darker stretch (0.8 to 1.3, the steady range) and a round marker: where this week's load stands against your 4-week average. The darker stretch is a range, not a goal.
• Red words, only for Overreaching in Training load: the load is well above your usual. Red keeps its one meaning, worse than normal; no other word on these cards is red, and sleep debt and weight never are.
• Thin grey outline behind a sleep bar in Sleep debt: that night's need. It is the same kind of grey outlined box as normal behind HRV, and it is not a goal.
• Thin line with a dot in Weight: your weigh-ins over 90 days, the dot being the latest.
• Tag in front of a workout in Workouts this month: the sport, in the sport's colour from the plan. A grey tag is a sport that has no plan colour (walk, hike, breathing, yoga). A tag is not done, planned or missed.
• Small headings Training and Health over the new cards: headings only.
• Grey line like No weigh-ins in 90 days: nothing there to show; never a zero.
• Pale background in the card's own colour on a gym session row: the session shown in the card.
• Bold orange figure on a machine line (Gym sessions), like 90 kg × 10: your heaviest set on that machine in that session.
• new best in bold orange: a record for that machine.
• On the Body page each card has its own colour. The colour only tells the cards apart and means nothing else. Raspberry is still Body. No card uses the green of today and done, or the red of a warning.

Morning numbers from Garmin
• The Garmin line under the morning line: HRV, Sleep, Resting, Body Battery. Brackets as on the Health line: green the good way, red the other, grey when it is as usual or when your normal is not there yet.
• Green dot, Garmin · this morning, read 07:12: the numbers are from this morning. Grey dot, Garmin · older numbers from a day: they are older. The words are always beside the dot.
• Grey line, from iPhone, as of 07:12: these are your iPhone's Health numbers, shown on an iPad or a Mac, and when the iPhone read them. Paler once they are more than 18 hours old.
• Green word Connected and a row of dots in Settings → Garmin: a key is saved on this device (it feeds the line on Today and the Body page). The dots are not the key.
• Red words under the field or the buttons: Garmin did not accept the key, or could not be reached.

Suggestions (Today, under the morning question)
• Card with a bold line and a grey Why: line: a suggestion from the rule book. It changes nothing until you tap.
• Two buttons with the same blue outline, Take it and Keep my plan: your answer. Neither is filled and neither is the main one. Blue here is the plan's own colour; Keep my plan changes nothing, and weighs as much as Take it.
• Small blue word Other choice: shows up to two more ways to answer. Each has its own blue Take it.
• Small grey line Picked by Claude from the rule book's choices: Claude chose the wording and the pick. Only when Claude is on.
• Grey line Claude could not choose: … under the reason on a card: Claude is on but Anthropic refused (key, credit or the month's 5 US dollars). The rule book picked alone and the card works as ever. See Claude built in.
• Training suggestion — not medical advice, tiny grey words at the foot of a card: always there.
• Changed — Undo, where the card was: you took it. Undo is open until the end of the day.
• Grey line Suggestions are paused — Stop sign, or Resting after illness: day 2 — until 48 hours symptom-free: no card will come until it is over.
• Small grey pill Not well?, at the foot of a session (on Today since 2.35 (115) the first face, Unwell, does the same): a button with its words, kept quiet on purpose. It opens a plate with Stop sign and I'm ill, which open the pages with the same names. What you tap there counts on all your devices.
• Red words Stop training now. at the top of the Stop sign page: the only red heading there. Paused with a full green button, A doctor has seen me: suggestions are paused until you tap it.
• Green outlined buttons Calf, Achilles, Knee, Other, Nothing hurts: your answer to Something hurts?. They are answers, not changes to the plan.
• One calm grey line under Move or Change, such as Friday is your rest day.: your own change breaks a rule of the rule book. You can still go on.
• In What was suggested, bold words under a card (Taken, Kept my plan, No answer, Put away): what became of it.

Claude (Settings › Connections › Claude)
• Green words Key saved with a row of dots: a key is kept on this device. The dots are not the key.
• Green switch Let Claude choose among the suggestions: on or off. It is off until you turn it on.
• Red words under the key field (for example Anthropic did not accept this key.): the key was refused or could not be checked.
• Grey line under Key saved, such as This month's 5 US dollars are used. Claude chooses again next month. Until then the rule book chooses alone., and the row On, but not choosing · …: Claude is on, but Anthropic refused (key no longer accepted, no credit, or the month's cap). It clears by itself at the next answer that works, or with a new key.
• Red outlined button Remove the key: it takes the key away and switches Claude off.
• Line This month: 0.12 US dollars of 12.00 · 6 answers (invented numbers): what Claude has cost this month by the app's own count, and the cap.
• Green outlined button Share the plan as text: it gives your season as text to paste elsewhere. It sends nothing by itself.

Routes and Sleep need, new in 2.19
• Route line in a sport's colour: the route of a session of that sport, in the same colours as everywhere (blue swim, yellow bike, light green run).
• Chip filled on the Routes page: that sport's routes are shown. Chip outlined: they are hidden.
• Tick beside a choice on the Sleep need page: the chosen sleep need. It is not done and not a result.
• The + Extra workout pill, now above Week so far: unchanged meaning, a new place.

Progress, new in 2.20
• Colour tile at the top of Progress (Race purple, Fitness pink, Load brown, Zones red, Routes indigo, Kept magenta, Bests gold, Month slate): one part of Progress. The figure on it is that part's own number. Tap it and the page scrolls to that part.
• Pinned row of small chips at the top, once the tiles have scrolled away: the same parts, in the same colours. Filled chip: the part on screen now. Pale chips: the other parts. Tap a chip to jump there.
• Dash on the Zones tile: Garmin has not answered yet. It is not a zero.
• A colour strip along the top edge of a card: where that part starts. The colours only tell the parts apart; they mean no sport and no result.

Your neighbour apps
• Grey line Feeling good — from Magic Morning (see Today, the morning): the answer came from that app, and it is changed there. The same on iPhone, iPad and Mac.
• Grey line Ticked from Workout Companion on a strength session: you finished a workout in Workout Companion, so this app logged the session as done for you. It is the done tick, nothing else; change or clear the log to undo it. The same on iPhone, iPad and Mac.
• Grey line Ticked from Magic Morning on a mobility session: you stretched in Magic Morning, so this app logged the session as done for you. Same meaning, same undo.
• Grey line Ticked from Garmin on a strength session: your Garmin watch noted a strength activity, so this app logged the session as done for you. It is the done tick, nothing else; change or clear the log to undo it. The same on iPhone, iPad and Mac.
• Grey line Done in Workout Companion at 07:40 · 35 min beside a small full green button Log it: only when the tick could not happen by itself. Tap Log it to record the session; nothing is recorded without your tap.
• Small grey button Open Workout Companion: it opens Workout Companion. Shown only when Workout Companion is installed.
• Grey line Stretching: 4 of the last 7 mornings in the Load card: a count from Magic Morning, never a judgement.
• Grey line Mobility: 3 from Magic Morning · 1 by hand in the Load card: a count of logged mobility sessions, never a judgement.
• Grey line Strength: 3 of 4 this month in the Load card: how many of this month's planned strength sessions up to today are done, a count, never a judgement.

Today, new in 2.8
• Grey line under an outdoor session, like 11° · feels 7° · breezy 5 m/s · rain likely 15–16 · Light until 16:12: the weather and the daylight. Words only; it never changes anything.
• Grey line Away until Wed 6 Jan · no pool, no gym, under the heading: you are away; tap it to open the page. Grey chip No pool while away (also on the session's page): this session needs what you will not have there.
• Week so far: a slim bar for each sport. The full colour of the sport is what is done; pale is still to do, as everywhere.
• The way back (stairs): the step filled green is the one you are on now; a tick is a step behind you; pale steps are ahead. The tick is still done and nothing else; the filled green step means now, here only.
• Blue card NEXT WEEK, with an E or a T: next week's sessions (blue is the plan; E and T are the letters of the season bars). Small Close puts it away.
• Green card YOUR WEEK WITH CLAUDE: Today's own green; its lines were written by Claude.
• Grey footnote Why: under a session's title: what that session is for. Words only.

Reminders (Settings → Reminders)
• Three switches, each with a time: evening, Sunday and missed-session notices. Slate head card: Settings' own colour.
• Grey line with Open iOS settings: iOS has refused notices.

After a session, new in 2.8
• Line in the sport's colour, with a pulse curve: the route and the pulse from Garmin. Z1 to Z5 and purple bars: minutes in each pulse zone this week.
• ← in Last time · Wed 16 Sep: now ← last time. The arrow means the figure of the last time.
• Chosen word as a full blue button (Fine, So-so, Upset; Wetsuit Yes or No): your answer. Unchosen words are plain. Blue is the plan's colour; here it only marks the chosen word, with no tick.
• Three short lines at the left of a row (favourites, fuel rows, kit items): the handle; drag it to arrange.
• Blue words In your favourites: this session is saved.

Progress, new in 2.8
• Purple tiles and the purple head cards (Month in review, Niggles): Progress' own colour.
• Full purple square in Steady weeks: that week followed the plan. Outlined purple square: that week did not. The card has a key under the squares that says so in words. The word now under a square: this week. Pale is not used here.
• Large purple dot in Tests: one test. Equal values stand level; higher on the swim chart is slower, and nothing is judged.
• Purple button Report as PDF with a share mark: a PDF of the month.

Away and your race
• Switches in Away (Pool, Bike, Gym, Open water): what you have there. They are switches, not ticks, because the tick means done.
• Race red head card, headings and tile names on the race page: the race, here and on every flag. The buttons there are the plan's blue. Red is also missed, a warning and taking away; Remove and Untick all keep that red.
• Green circle with a white tick in the kit list: packed. The tick is still done: here, packed is done.
• Outlined track beside a coloured part, in Shoes and bikes: the kilometres still ahead of the limit you set. Past the limit one grey line, no red.
• Slate card: Settings' own colour (Away, Shoes and bikes, Reminders, Keys).

Buttons everywhere
• Full green button: the main step on that screen (the same deeper green by day and at night).
• Green outlined button: an ordinary action.
• Red outlined button: it takes something away (disconnect, discard, stop, delete, take out of the plan, go back to Excel, put a safety copy back).
• Grey outlined button: a quiet one, usually a correction.
• Red words under a button: something went wrong.
• › at the end of a row: opens another screen.

Plan maker and My week shape, new in 2.18
• Amber: the plan maker and its draft pages. The head card Draft — your plan is not changed says it is not your plan. Each block (Base, Build, Peak, Taper, Race week, Post-season) is its own amber shade on the season bar and the week bars, always with its word; the bar length is the week's hours.
• Word chips on the week shape page: filled in the card's colour = chosen, outlined = not chosen. There is no tick, because the tick means done. A greyed chip on the rest day = not allowed there; the card says so.
• Easy week and Test week are words, not marks.

Today and Progress, new in 2.18
• Indigo card Next week, tuned, and fuchsia card Zones from your sessions: colours that only tell the cards apart. Gold: the run power zones card. Rose, filled: Fitter at the same pulse. The buttons on the first two are blue or fuchsia outlines, equal; neither is the main one.
• On target, A bit hard, Too hard in plan blue under a done session: the words are the sign. They never use green (done) or red (danger), and they describe the session's minutes above the planned zone, never you.
• Changed — Undo after taking a card: the changes are made and one Undo takes them all back.
• Green card New block: a new block began. Amber is the season and block colour on its sheet.

Race page, new in 2.18
• Section colours on Course pacing, always beside their word: Flat blue, Rolling indigo, Climb orange, Downhill purple, Turns amber. They mean the kind of section only, nowhere else.
• Indigo card Race-day forecast, orange card Where you would gain most, indigo and purple head cards on Race week and Race report: card colours only. Red stays the race.
• Red chip Tune-up race, and the red tile: red means a race. The chip stands on the tune-up's day in the week board.
• Race week: a tick means done, as everywhere. Narrows as the race gets closer: the forecast's range gets narrower, it is not a target.

Drill cards and swim video check, new in 2.18
• Numbered circles 1, 2, 3: the order of the steps on a drill card, the three tips of a swim video check and the first frames. The number says the order, nothing else.
• Tiles in many colours on Drill cards: each tile its own colour to tell them apart. No colour means a sport there.
• Grey line Claude is resting…: the video check could not ask Claude; nothing changed.


## New in 2.21 (101) — Make a new plan moved to Settings; the Year view outlines every season bar (28 Nov 2026)

Version shown: 2.21 (101), 28 November 2026. The base is 2.20.1 (100). All numbers invented.

* **Make a new plan moved.** Before: `PlanMakerButton` (full-colour amber) stood on the wide `PlanPage` under the heading and in `PlanTab`'s `sessionButtonRow` (small form) on iPhone. Now: `PlanMakerButton` is removed from both; nothing else in those rows moved (Print, + Session, Ask about your plan stay).
* **The Settings row.** A row with an arrow (chevron) in Settings → Your plan, in `SettingsView.appHomeRows`, directly under `WeekShapeSettingsRow` (My week shape). Accessibility identifier unchanged: `plan-maker-open`. Without a draft: title "Make a new plan", grey line "A draft of a new season beside your plan — you switch when you choose". With a draft: title "Your new plan (draft)", grey line "Ready to look at — your plan stays until you switch". A tap opens the same Plan maker page as before; nothing inside the plan maker, the draft, "Switch to this plan" or "Ask Claude to look it over" changed.
* **Where it shows.** iPhone, iPad and Mac alike, and only while the plan lives in the app (the same condition `appHomeRows` already uses; not while the plan is still in Excel).
* **Year outline.** `SeasonView` gains two flags, `openStart` and `openEnd` (both false by default, so Week and Month draw as before: closed). In Year mode `PlanPage` passes the Monday of every bar as the chosen weeks, so one outline (2 points, text colour, 3 points outside the bars, round the letters too) stands round the whole run of bars, as the month's weeks already get on Month. Before: Year passed no chosen weeks and no outline was drawn.
* **Open end.** `openEnd` is true when the plan's last day is after the last bar's Sunday: the bars stop at race week, the plan (and the Year view) may go on after the race. The outline then has no right side (the top and bottom lines run to the end, no right edge). If the plan ended at the race, `openEnd` is false and the box is closed on all four sides. `openStart` follows the same rule for the left side (the plan's first day before the first bar's Monday); in practice a plan never starts before its first bar, so the left side is always closed.
* **Stays the same.** Bar heights, phase colours, letters E and T, the Today line, the race flag, tap a bar to open its week, Week's one-bar outline, Month's run outline. The iPhone has no season bars. No figure and nothing in your plan changes.
* **Signs.** New: an outline with no right side = the year goes on past the bars (How this works → Signs in this app, Plan page list). Changed: the outline entry now says it stands round every bar on Year.
* **Words in the app.** What's new has "2.21 (101)". How this works changed in the Plan part (the season bars), Changing the plan (Plan maker: Settings → Your plan, right under My week shape) and Signs in this app.
* **Tests.** Data and screen tests for this release are listed in the code's test folders; none is listed here as run.

## New in 2.20.1 (100) — two fixes found on his real Mac (27 Nov 2026)

Version shown: 2.20.1 (100), 27 November 2026. The base is 2.20 (99). All numbers invented.

* **Load tile.** It read `p.load.weeks` for this week, which holds finished weeks only, so it showed 0m. Now it adds up this week's done training exactly like Today's week card (`PlanView.week(of:today:)`, recorded time, the planned length where a session was ticked without one).
* **Readings that always finish.** `SamePulseReader.readIfDue`, `RoutesReader.load(month:)` and `GarminActivityReader.loadZones` now run their work in an unstructured `Task` of their own and await it. On the Mac the Progress page lays its cards out twice when it opens (`two` switches from false to true once the real width arrives), so the first card's `.task` was cancelled and its reading ended in the catch branch: Fitter at the same pulse failed at 16:15, 16:45 and 17:15 on his Mac although Garmin answers the same request. Very likely also the Routes card's empty first open before 2.19.3.
* **Fitter failure kind.** `garmin-fitter.json` keeps `lastError` (the `GarminFailure` case or the error's type, "(cancelled)" when the task was cancelled; never the key), cleared on success.
* **Words.** What's new has "2.20.1 (100)". How this works unchanged.

## New in 2.20 (99) — Progress: colour tiles and a pinned row to jump between parts; the zones card appears; Garmin readings stop knocking each other out (27 Nov 2026)

Version shown: 2.20 (99), 27 November 2026. The base is 2.19.3 (98). All numbers invented.

* **Tiles.** Under the Progress title a grid `progress-tiles` of eight colour tiles, each `progress-tile-<part>` with part = `race`, `fitness`, `load`, `zones`, `routes`, `kept`, `bests`, `month`. Colours: Race purple, Fitness pink, Load brown, Zones red, Routes indigo, Kept magenta, Bests gold, Month slate. Figures: Race = weeks or days to go; Fitness = the fitness number from Fitness and freshness; Load = hours trained this week; Zones = zone 2 time this week, a dash until Garmin has answered; Routes = outdoor routes this month; Kept = sessions done of those due so far; Bests = number of personal bests; Month = the month in review. iPhone: two columns; iPad on its side and Mac: four. A tap scrolls the page to that part. The rules (part list, order, which part is on screen) are in Core `ProgressNav`.
* **Pinned row.** Once the tiles have scrolled out of sight, a slim row `progress-chips` of the same colour chips stays pinned at the top, chips `progress-chip-<part>`. The part on screen is a filled chip, the others pale. A tap jumps to the part. Scrolled back to the top, the row goes away and the tiles are there again.
* **Part marks.** The first card of each part (`View.progressPart(_:)`) gets a 4-point strip of the part's colour along its top edge, reports its top for the lit chip (`ProgressPartTops`), and carries the jump target `part-<part>` 64 points above it (negative padding, so the card's heading lands clear of the pinned row). The lit chip is the part whose card top has reached a reading line a third of the way down the page (at least 72 points): `ProgressNav.active(tops:line:)`. The Fitness tile reads "Not yet" until there is a fitness number; Routes reads "Map" until the month is read.
* **Zones card appears (fixed).** `Time in zones · this week` never appeared on any device since 2.8: it asked Garmin only once it was on screen, so it never was. Now Progress asks Garmin for it when it opens, at most every 30 minutes.
* **Garmin passes (fixed).** When Garmin turned one reading away, the client discarded the new pass the other readings had just fetched, so several cards failed in a chain. Now one turned-away reading fetches one new pass and the others keep it.
* **Fitter at the same pulse (fixed).** When Garmin had not answered it said "Not enough steady runs or rides at your zone 2 pulse yet". Now it says "Garmin did not answer just now. Tap to try again." (the Routes card's words). A failed reading is tried again after `GarminMorning.retryAfterFailure` = 2 minutes, instead of 30.
* **Same fault elsewhere (fixed).** `SessionScoreBlock` (a done session's score: only this week's came, through Progress), `GymDayBlock` (the gym block on a strength session: only after Body had been opened) and `RaceReportCard` (never read Garmin after the race) each had their `.task` on a `Group` that was empty until the numbers came, so it never ran. Each now has an invisible zero-height stand-in with negative top padding equal to its stack's spacing (16, 16, 10), like `TodayWeather`'s line.
* **Signs.** Signs in this app has "Progress, new in 2.20": tile, pinned row, filled and pale chips, the dash on the Zones tile, the colour strip that marks where a part starts.
* **Words.** What's new has "2.20 (99)". How this works changed in Progress (the top of the page, the pinned row, Time in zones, Fitter at the same pulse) and in Signs in this app. Its Progress picture needs a new screenshot.

## New in 2.19.3 (98) — Routes on the Mac: Done works, the map frames the usual area, Garmin answers more reliably (27 Nov 2026)

Version shown: 2.19.3 (98), 27 November 2026. Found by checking the real app on the Mac after 2.19.2. All numbers invented.

* **Done on the Mac.** `RoutesPage(month:today:close:)` is closed by the presenter's binding (like `PoolCardView`), not by the environment's dismiss, which did nothing on the Mac. Done and Escape both call `close`. Before: neither closed the page on the Mac.
* **Garmin single-flight token.** `GarminClient` keeps one `minting` task shared by concurrent callers, so the token is fetched once. Before: each caller minted its own pass and a newer pass invalidated the older one, so concurrent requests (Routes card, Fitter at the same pulse, zones card on opening Progress) failed and their cards stayed empty.
* **Empty lines.** `RoutesReader.failed` holds the months whose list read threw; `isLoading(month)` is true while a read runs. Card and page choose the line in this order: loading gives "Reading your routes…"; failed gives "Garmin did not answer just now. Tap to try again." (the tap opens the map page, which tries again); otherwise "No outdoor sessions this month yet." Before: the last line showed in all three cases.
* **Map focus.** Core `Routes31.focus(_:km:)` takes the median of the tracks' middles and the tracks whose middle is within 25 km (`km`) of it; it is used when they are at least half of all tracks. `RoutesLook.region` uses it for the page and the card's small map; the far tracks are still drawn. Before: the region fitted every track, so one far-away hike shrank the rest.
* **Words.** What's new has "2.19.3 (98)". How this works changed in Progress (Routes) and in how the app asks Garmin.

## New in 2.19.2 (97) — Routes card: a taller preview map on iPad and Mac (27 Nov 2026)

Version shown: 2.19.2 (97), 27 November 2026. One look change. Nothing else changes.

* **Before (2.19).** The preview map on the Progress › Routes card was 140 points tall on every device, a long thin strip on the wide iPad and Mac layout.
* **Now.** The card's preview map frame is `Device.isPhone ? 140 : 240` points (`RoutesMapView.swift`, `RoutesCard`). iPhone stays 140; iPad and Mac are 240.
* **Words.** What's new has "2.19.2 (97)". How this works changed in Progress (Routes): one sentence that the card's map is taller on iPad and Mac.

## New in 2.19.1 (96) — Gym machine lines: the figure in bold orange (27 Nov 2026)

Version shown: 2.19.1 (96), 27 November 2026. One look change, from his ask after 2.19: "Keep weights but make them in another colour or other way to make them stand out". Nothing else changes: the big figure is still the session's time (2.19), no total kg.

* **Where.** The machine lines `body-gym-machine-<i>` on Body › Gym sessions (`BodyGymCard.swift`) and the machines in the orange GYM block on a strength session's page. Ids unchanged.
* **Rule.** Core `GymSessions.machineParts(_:)` returns (name, lead, figure): lead is ` · best ` for a weighed machine or ` · ` for cardio; figure is the rest (`90 kg × 10`, or `15 min · level 6`).
* **Drawing.** The views draw name (semibold, text colour), lead (secondary), figure (bold, the gym hue's accent), ` · new best` (bold, accent) and ` · pain noted` (secondary). Before 2.19.1: name dark, everything after it small grey.
* **Words.** What's new has "2.19.1 (96)". How this works changed in Body (Gym sessions) and the gym block; Signs has two new lines (bold orange figure, bold orange new best).

## New in 2.19 (95) — Routes on a map, a sleep need of his own, gym time instead of kilograms, a gym session on any day, the Extra workout pill moved, no Thursday rides row (27 Nov 2026)

Version shown: 2.19 (95), 27 November 2026. The base is the released 2.18 (94). Six small changes, built in parallel lanes. All numbers in code, tests and fixtures are invented; no real gym or place names. Where an older section is now out of date: 2.1's S.3 (the Thursday rides page is gone), 2.9's Gym sessions card (kilograms) and Sleep debt (Need about 8h), 2.14's row position (right under Thursday rides), 2.16's strength tick (a day without planned strength now gets an extra), and the Today list (the pill's place). Each is marked in its own section.

### A. Today: the Extra workout pill moved

* **Before.** The small bordered "＋ Extra workout" pill sat at the right end of the TOMORROW line, or alone at the right when there was no Tomorrow block.
* **Now.** It sits on a line of its own directly above the WEEK SO FAR card, at the right, on every day. Same pill, same page (the extra form for today), identifier `today-add-extra` unchanged. Shown only if `canLog`, as before.

### B. Body › Gym sessions: time instead of kilograms

* **Before.** Figure = the shown session's kilograms (`body-gym-kg`, like `3,250 kg`); each row of the list showed kg; `body-gym-compare` ended with a kg part (`+2 sets · −17 min · +640 kg`); the gym block on a strength session's page ended with the kg.
* **Now.** Figure = the session's time (`body-gym-time`, replaces `body-gym-kg`), like `1h 05m`. `body-gym-head` is the day and the gym only (`Mon 9 Mar · City Gym`; the time is not repeated). Each row of the list shows the time where the kg stood. `body-gym-compare` reads `vs the one before: +4 sets · −5 min` (no kg). The gym block on the strength session's page shows the time, no kg. The per-machine lines (`body-gym-machine-N`, `Leg press · best 90 kg × 10`, ` · new best`, ` · pain noted`) are unchanged. The slim bar in each row is still relative to the longest of the six (it was the kilograms' bar; it is now by time).
* **Words.** The time is written as everywhere (`formatDuration`, `1h 05m`).

### C. Settings › Garmin › Sleep need (new)

* **Row.** `garmin-sleep-need`, right under the Garmin row in Settings. Title "Sleep need"; grey line `6h a night — your setting`, or `Garmin's estimate`.
* **Page.** Choices (`sleep-need-<minutes>`; 0 = Garmin's estimate): Garmin's estimate (`sleep-need-0`), 5h (300), 5h 30m (330), 6h (360), 6h 30m (390), 7h (420), 7h 30m (450), 8h (480), 8h 30m (510), 9h (540). A tick beside the chosen one. Cancel (`sleep-need-cancel`; Escape on the Mac) and Save (`sleep-need-save`, green, full colour). Cancel changes nothing.
* **Default and storage.** 6h (360) until he chooses. Shared key `sleep/needMinutes` on the shelf (D.1 of 2.8), so it is the same on iPhone, iPad and Mac, through iCloud with the app's other shared settings.
* **Effect.** Body › Sleep debt: with a number set, every night counts against that number (the grey outline behind each bar too, and the sheet rows like `6h 48m of 6h`), and the grey line and sheet say `Need 6h a night (your setting)`. With Garmin's estimate chosen, each night is counted against Garmin's own `sleepNeed` figure as in 2.9 (8 hours where Garmin gives none) and the line says `Need about 8h a night`. Only Sleep debt uses it; sleep never feeds a suggestion.

### D. Workout Companion: a gym session on a day without planned strength

* **Before (2.16).** A finished Workout Companion session ticked only a strength session in the plan for that same day and still to do. On a rest day or a mobility-only day it went nowhere in this app (only Body › Gym sessions).
* **Now.** When that day has no strength session in the plan at all, the session is added as an Extra workout: Strength, its minutes, its effort 1–10 if Workout Companion has one, counts as training, note "From Workout Companion". It shows wherever extras show (Today, the week strip, Sessions › Done and All, Settings › Extra workouts) and adds its time to the Strength row of WEEK SO FAR, only when the plan has strength that week.
* **Rules.** Today and the 13 days before. Each Workout Companion session once only (its id is kept, so an extra he deletes does not come back). Not when that day already has a Strength extra. A day whose planned strength session is still to do is ticked as before (2.16). A day whose planned strength is already done or marked missed gets nothing. It runs where Workout Companion's notes arrive, the iPhone, in the same places as the 2.16 tick. Garmin strength activities (2.17) still only tick planned sessions and never add an extra.

### E. Settings › Your plan: the Thursday rides row is gone

* **Before.** A row "Thursday rides" (`plan-rides`): one easy ride each Thursday from the next Monday to the race. It had already added its rides.
* **Now.** The row is removed. The 29 rides it added (Thursday 3 December to Thursday 1 July, 30–60 minutes, easy; keys `App!thu-<Monday>`) stay in the plan like any other session, and their one Undo stays in Settings › Changes to the plan. "Mobility and strength" (`plan-mobility-strength`) is now the first of those rows.
* **Why the rides exist.** On 24 November 2026 he said yes to one easy ride a week: the bike is the longest part of a 70.3 and the plan had little easy bike time.

### F. Progress › Routes (new)

* **Card.** `progress-routes-card` ROUTES on Progress: this month's outdoor routes from Garmin on a small map, each sport in its own colour (the sports' colours of the whole app), and a line like `12 routes · 5 runs · 6 rides · 1 hike`. No key: `Routes come from Garmin. Add your Garmin key in Settings › Garmin.`
* **Page.** A tap opens the Routes page: a full map that can be moved and zoomed. At the top the month (`routes-month`) with ‹ (`routes-month-prev`) and › (`routes-month-next`). Chips Run, Bike, Swim, Hike (`routes-filter-run|bike|swim|hike`) in their colours: filled = shown, outlined = hidden. Tap a route: a small plate (`routes-plate`) with the day, Garmin's name, the distance in km and the time. Done (`routes-done`; Escape on the Mac) closes.
* **What is outdoor.** Runs, rides, open-water swims, hikes and walks with GPS. Not: treadmill, indoor rides, pool swims, gym.
* **Reading.** From Garmin with the key saved on that device, using the existing activity list and the route of each activity (the path since 2.8). Up to 20 new routes per visit (`Reading 4 of 12 routes…`); each is kept on the device (cache by activity id), so it is read only once. Nothing is written to Garmin.
* **Unchanged.** The route line on a done outdoor session's own page (2.8).

### G. Signs, words, tests

* **Signs in this app.** Added: a route line in a sport's colour (the route of a session of that sport); a filled / outlined chip on the Routes page (shown / hidden); a tick beside a choice on the Sleep need page (the chosen need).
* **Words.** What's new has "2.19 (95)". How this works changed in Today, Changing the plan, Extra workouts, Body (Gym sessions, Sleep debt, Sleep need), Your two neighbour apps, Progress (Routes), What this app does not do, Signs.
* **Unchanged.** The plan, Mobility and Strength ticks, the morning answer, Suggestions, Garmin's other numbers, Progress's other cards, the Excel copy, iCloud.

## New in 2.25 (105) — At a glance (30 Nov 2026)

- **Before.** The season was spread over Plan, Progress and Settings. **Now.** One page, "At a glance", gathers it. Page colour amber (`Theme.season`, the race flag's colour). Nothing on it can be changed; it only gathers what is already in the app. Numbers sit beside their names.
- **Where.** iPad and Mac: side list row "At a glance" (`side-glance`) between Sessions and Body. iPhone: a sixth tab "Glance" (`tab-glance`) in the bottom bar, between Sessions and Body. Link `amsworkoutsync://glance` opens it. Page `glance-page`, title `glance-title`.
- **Keys.** ⌘1 Today, ⌘2 Plan, ⌘3 Sessions, ⌘4 At a glance, ⌘5 Body, ⌘6 Progress, ⌘7 Settings (before: ⌘4 Body, ⌘5 Progress, ⌘6 Settings; every number from Body on moved up by one). The Keys plate reads "⌘1 … ⌘7" with "Open Today, Plan, Sessions, At a glance, Body, Progress, Settings".
- **Six tiles** (iPhone: two across). `glance-tile-race`: days to the race, with the race name and day. `glance-tile-done`: hours done of hours due so far, with the percentage kept. `glance-tile-key`: ★ key sessions done of due, with how many were missed. `glance-tile-phase`: the phase you are in, with week n of N. `glance-tile-season`: hours of the whole season, with the average hours in a load week. `glance-tile-extras`: how many extras and their hours, with how many count as training.
- **Hours, week by week** (`glance-chart`). Every week up to the race is a bar. The outline is the planned hours; the coloured fill is what was done, in each sport's colour (swim blue, bike yellow, run green, strength orange, other grey). A thin strip under each bar in its phase colour, the phase names underneath. Above a bar: T = test week, S = a race simulation in that week, the flag = race week. Today's week has a green outline.
- **Phases** (`glance-phases`, iPhone only, under the chart). One row per phase: its weeks, dates, hours a week and an amber bar of how much of it is done.
- **The race** (`glance-race`). Distances when the race name says its kind (for example 70.3 or half); the course's climbing and a typical July afternoon there when the app knows the course; the race simulations with their day and week.
- **How the plan is built** (`glance-built`). Rest day, swims a week, strength a week, the rhythm (for example "3 weeks build : 1 easy"), hours in a load week and the top week, all counted from the plan itself.
- **Tests and zones** (`glance-zones`). A dot per test week: filled = past, ring = still to come. The numbers in use, and the zone tables (side by side in a wide Mac window).
- **Rules for bending the plan** (`glance-rules`). Six short rules: Protect ★, Drop first, Missed a day, Back from illness, Warning signs, Never shrinks. Fixed advice, the same for every plan.
- **Where the hours went** (`glance-sports`). The done hours per sport as a share, beside the plan's share.
- **Where it is built.** Core type `Glance` (WorkoutCore/Glance.swift) gathers every figure from the plan and the logged sessions; data test `GlanceTests`. Picture switches for screenshots: `AMSWS_SIDE=glance` (iPad and Mac) and `AMSWS_TAB=glance` (iPhone).
- **Words in the app.** What's new has "2.25 (105)". How this works: one new part "At a glance" (id `glance`, picture `glance`, lines 1 to 6 = tiles; chart outline and fill; T, S, flag and today's outline; race and how the plan is built; tests and zones; rules and where the hours went), placed after Plan: Year; the Plan: Week line about the side list names the new row. Signs in this app: new lines for the outline bar (planned) and filled bar (done), S for a race simulation, the filled dot and the ring in Tests and zones; At a glance is amber; the tab line now says a sixth of the bar.
- **Current state, in short.** Everything else is as in 2.24 (104).

## New in 2.26 (106) — Hold ⌘ to see the keys (30 Nov 2026)

- **Before.** Nothing on screen said which number opens which page; only the Keys plate listed ⌘1 … ⌘7. (2.25 had moved the keys: ⌘4 At a glance, ⌘5 Body, ⌘6 Progress, ⌘7 Settings.) **Now.** While ⌘ is held, each row of the side list shows its key.
- **Where.** iPad with a keyboard and Mac, the wide layout's side list (Today, Plan, Sessions, At a glance, Body, Progress, Settings). Nothing changes on iPhone.
- **The hint.** Text "⌘N", N = the row's position 1 … 7, the same number as the keyboard shortcut. Font subheadline, regular weight; colour `Theme.secondary` at about 70 % opacity; tabular digits; at the right end of the row. It also shows inside the chosen row's white box.
- **When.** Shown only while ⌘ is down, watched two ways: every key press the app receives (UIApplication.sendEvent, swapped once at start in CommandKey.swift — SwiftUI ignores an Info.plist NSPrincipalClass) and Apple's GameController keyboard (either ⌘ key, left or right); a key pressed without ⌘ also clears it, in case a release was missed. Hidden again when ⌘ is let go and when the app goes to the background. The row's height and its words never move (the hint takes no space away from them).
- **Picture switch.** `AMSWS_CMDHELD=1` shows the hints without a key held, for screenshots.
- **Words in the app.** What's new has "2.26 (106)". How this works: the side list part (Plan: Week) has one new plain line about holding ⌘; Signs in this app has one new line for the grey ⌘1 … ⌘7. The Keys plate's first row (KeyGuide) now ends "(hold ⌘ to see the numbers in the side list)". Only text changed in `KeyGuide`; no key moved.
- **Files.** `docs/SPECIFICATION 2.md` was an iCloud duplicate of this file; it is left alone and is not part of the spec.
- **Current state, in short.** Everything else is as in 2.25 (105).

## New in 2.27 (107) — Night look in pages, zones without a gap, season colours (30 Nov 2026)

- **Night look inside pages.** *Before:* a page pushed inside a tab (Settings › iCloud was the one seen; any page inside Today, Plan, Settings and so on) kept the day look when the device switched to night while it was open. *Cause:* the top screen heard the change, but the navigation layers inside it kept the old look. *Now:* new `App/Sources/FollowsLook.swift` passes the look to every layer, both ways, at once. A layer with its own look, such as the always-dark photo page, is left alone. Screen test `ICloudNight227UITests`.
- **Zones without a gap.** *Before:* each zone's start was rounded on its own; heart threshold 156 gave zone 3 up to 148 and zone 4 from 150, so 149 was in no zone. *Now:* each zone starts one above where the zone before ends (`ZoneMaths.heart/bike`, `RunPowerZones.top/bottom`).
  - Heart 156: < 126 · 126–139 · 140–148 · 149–159 · > 159.
  - Bike FTP 176: < 98 · 98–132 · 133–158 · 159–185 (before < 97 · 99–132 · 134–158 · 160–185).
  - Run power 250 W: up to 200 · 201–220 · 221–238 · 239–263 · from 264 (before 203–220, 223–238, 240–263, from 265).
- **Plans saved before.** `Zones.withoutGaps(from:)` is used by Store when it shows a plan, so the new numbers appear at once; nothing in the saved plan changes until the next test is entered.
- **Tests.** `ZoneGap227Tests` (new), `Tuning30Tests`, `PlanBookTests` (the sheet's own 150–159 is now expected as 149–159), `ICloudNight227UITests`.
- **Season bar colours.** His pick from a picture (option 3, "Blue, then warm"). *Before:* blue, teal, green, light green, amber, orange, red (Build was teal-green). *Now:* blue, light green, amber-yellow, orange, warm red, red; with the invented 6-phase season Base blue, Build light green, Peak yellow, Taper orange, Race red. No teal, no dark green. Same colours on the Week, Month and Year season bars, the phase strip and At a glance.
- **Checked, not changed.** The today note for Deck Mate, PARAGON and Tria Menu is rewritten at midnight and every five minutes while the app runs; the Garmin numbers are read at start (since 2.9).
- **Course.** The learn-the-app course was brought up to 2.26: new chapters "At a glance" and "Home Screen actions", 18 chapters and 314 steps (was 16 and 284). The app has no link to it.
- **Words in the app.** What's new has "2.27 (107)". How this works: guide pictures with season bars retaken; "five tabs" is now "six tabs" (Today, Sessions, Glance, Body, Progress, Settings); "Command 1 to 6" is now "1 to 7"; the Signs line for the season bar names the new colours.
- **Current state, in short.** Everything else is as in 2.26 (106).

## New in 2.28 (108) — The course opens from Settings (30 Nov 2026)

- **The course row.** *Before:* the app had no way to open the course (the separate learn-the-app page). *Now:* Settings › This app has a row "The course" right under "How this works", with the line "Learn the app step by step with practice screens · opens in your browser". A tap opens https://claude.ai/artifact/8rLownadXakfs4pMQhpstf in the browser.
  - No chevron on purpose: a chevron opens a page inside the app; this row opens outside it, and its line says so.
  - Code: `Core/Sources/WorkoutCore/CourseLink.swift`, `SettingsView` (id `settings-course`).
- **The course itself.** *Before:* up to 2.26, 18 chapters, 314 steps. *Now:* up to 2.27, 23 chapters, 408 steps. 2.14–2.18 were added (coaching cards, score/drills/swim check, plan maker + week shape, mobility and strength, more on the race page). About 75 pictures are new or retaken to show the six iPhone tabs; the last two old five-tab pictures are retaken.
- **Tests.** `CourseLink228Tests`.
- **Words in the app.** What's new has "2.28 (108)". How this works: Settings names The course. (No Signs line: other rows without an arrow open nothing; the course row's own line says it opens in the browser.)
- **Current state, in short.** Everything else is as in 2.27 (107).

## New in 2.29 (109) — A clearer week bar, and a page for each pair of shoes and each bike (30 Nov 2026)

- **This week bar.** *Before:* the progress bar at the top right of the Today › "This week" card was a 4 pt hairline with no words; extra time that counts as training showed as small blocks under it, a quarter of an hour each. *Now:* the bar is 8 pt high, and the grey notch (where the week should stand by the end of today) is taller.
- **Words under the bar.** Two short lines.
  - Line 1, green: "49 % · 30m behind". The first part is the share of the planned week time that is recorded. The second part compares recorded time with where the plan expects you by today: "30m behind", "on track" or "20m ahead".
  - Line 2, amber, only when extras that count as training exist: "+1h 15m extra".
  - The quarter-hour blocks are gone.
- **Key.** *Before:* explained the blocks. *Now:* says what the words under the bar mean.
- **Shoes and bikes — details.** Each item can have a photo (camera or Photos), model, bought date, price, size and a note. All are optional and are set on its Change page. Photos travel to the user's other devices through iCloud with the rest of the item's data.
- **Shoes and bikes — list.** *Before:* a tile with name, kilometres and the limit bar. *Now:* a slim card per item: round photo, "name · km", a line such as "41 runs · since 21 Sep", the limit bar, and an arrow ›.
- **Item page.** A tap on a card opens the item's own page (retired items open the same page):
  - big photo, kind, name;
  - DATA list: Model, Bought date · price, Size, Cost per km (price divided by km so far), Note;
  - STATISTICS, six numbers: total km, runs or rides, km per run or ride, longest, km per week since in use, last run or ride shown as "2 days ago";
  - KM PER MONTH: a bar chart of the last 6 months;
  - the limit bar;
  - buttons Put aside (Use from today for a retired item) and Change.
- **Words in the app.** What's new has "2.29 (109)". How this works: This week line and the Shoes and bikes part are rewritten (pictures to be retaken). Signs in this app: the line about quarter-hour blocks is replaced by two lines for the grey notch/green words and the amber "+… extra" words; one line is added for › on a shoes or bikes card.
- **Current state, in short.** Everything else is as in 2.28 (108).

## New in 2.30 (110) — A gentle note on Today when shoes or a bike pass their limit (30 Nov 2026)

- **Gear limit note.** *Before:* passing the km limit ("Look at it again at … km") only showed as a grey line on the Shoes and bikes page. *Now:* Today also shows a note card for each pair of shoes or bike that is in use and has passed its limit.
- **Where.** Under today's session, with the other coaching cards.
- **Look.** Card in the Shoes and bikes slate colour, no red. The item's round photo, or the mark of its kind without a photo. Heading "Blue runners passed 700 km" (name + "passed" + limit). Line "Now at 712 km." plus: shoes "Time to think about a new pair.", bike "Time to look the bike over.", other "Time to look at it again."
- **Buttons.**
  - "Open": full colour; opens the item's own page.
  - "Remind me at 800 km": the button names the next full hundred at least 100 km above today's figure (712 → 800); the note stays hidden until the item reaches it. Stored as shelf key `gearlimit/<id>` (the km named) and travels to the other devices through iCloud.
- **Who.** Only items in use. Put-aside and retired items never get the note. Several items past the limit give one card each.
- **Unchanged.** The Shoes and bikes list and item pages.
- **Code.** `App/Sources/GearLimitCard.swift` (on Today under ClaudeReviewCard), `Core/Sources/WorkoutCore/GearLimitNote.swift` (due, remindAt, line) + `GearLimitNote230Tests`.
- **Words in the app.** What's new has "2.30 (110)". How this works: one line in Today, further down (the slate note) and one in Shoes and bikes (the limit also brings a note); no new picture or numbered mark. Signs in this app: one line under Today for the slate note card.
- **Current state, in short.** Everything else is as in 2.29 (109).

## New in 2.31 (111) — Shoes per run, an easy pair and a fast pair, a retired pair's life, niggles and shoes (30 Nov 2026)

- **Shoes (Bike) row on the log page.** *Before:* the pair for a run was chosen by the app alone. *Now:* the log page of a run or ride has a row "Shoes" ("Bike" for a ride) under "Notes beside the log". It shows the pair the app chose, "Blue runners · chosen for you", and a button "Change" with a menu: the pairs that are not retired, and "Let the app choose".
- **Effect of a pick.** The run's kilometres count for the picked pair, even on a day the pair was not in use. "Let the app choose" removes the pick.
- **Used for.** On a pair's Change page: "Used for" with Every run / Easy runs / Fast runs. The slim card and the item's page show it, for example "Easy runs".
- **Two pairs side by side.** An easy pair and a fast pair can both be in use. Putting a pair in use puts another aside only when both would take the same runs.
- **Automatic choice.** When nothing is picked on the log page: a session in zone 3 or above goes to the fast pair, the rest to the easy pair. With one pair, or "Every run", that pair takes all.
- **Its life.** A retired pair's own page opens with "Its life": "702 km · 58 runs · 14 months · 2.10 kr per km" (kilometres, runs or rides, months in use, cost per km when a price is set). The Retired list on Shoes and bikes shows the same line under each name.
- **Niggles and shoes.** On Progress › Niggles, under a place, a grey line "Started 9 days after you began Blue runners." when a niggle on that place was first noted within 3 weeks after a pair or bike first came into use. The same line shows on that pair's own page. Plain grey words: no warning colour, no advice.
- **Words in the app.** What's new has "2.31 (111)". How this works: Logging the details (Shoes row), Shoes and bikes, A shoe's or bike's own page and Progress each have new lines; no new numbered mark (pictures may be retaken). Signs in this app: no new line (the grey niggle line is only words).
- **Current state, in short.** Everything else is as in 2.30 (110).

## New in 2.38 (118) — Coach: a chat with Claude (10 Dec 2026)

### Coach (2.38)

- **The tab.** A new seventh tab, Coach, in indigo, between Body and Progress. On iPad and Mac it is a "Coach" page in the side list. The tab bar now has seven tabs; the current tab fills its seventh of the bar.
- **The chat.** The person types, or dictates with the keyboard microphone, and Claude answers. The conversation goes back and forth and is remembered, so a short follow-up such as "and Saturday?" is understood.
- **What is sent with each question.** (1) The conversation so far, the last 30 messages. (2) The plan for this week and the next two: day, sport, minutes, effort, done or missed. (3) The last 6 weeks of done sessions: sport, minutes, how hard it felt, and the notes on them. (4) The last 14 days of "How do you feel?" answers and niggles. (5) The Garmin morning numbers of the last 14 days: sleep hours, overnight HRV, resting pulse, Body Battery, stress. (6) The phase, the zone names and the rule book in words.
- **What is never sent.** Name, photographs, session titles, test results, weight.
- **From 2.53** also the illness, way-back step and breaks, and plain illness questions: see "What is sent to Claude, from 2.53" at the end.
- **Tips and analysis only.** In 2.38 the Coach never changes the plan. For a change it says what it would do and points to Move or Change on a session, or to the suggestion card. Changes with an Apply button come in 2.39.
- **Illness and pain.** A question about illness or pain is still answered by the app itself with the fixed line about seeing a doctor. Nothing is sent to Claude and the answer costs nothing.
- **Where the chat lives.** On this device only. "New chat", top right, clears it. On an empty chat three starter questions are shown; a tap asks one.
- **When it cannot work.** It needs the Claude key (Settings › Claude, which already exists) and the Claude switch on. Without them the Coach page shows one line and one button, "Open Settings › Claude".
- **The monthly limit.** The limit for everything Claude does in the app (card choice, Your week with Claude, questions about the plan, the Coach) is raised from 5 to 12 US dollars a month. Same rules as before: the month's count is the app's own estimate, checked before each question, new month starts from nothing. The Coach page shows "This month: x of 12 US dollars". A chat answer costs about 1 to 3 US cents.
- **Model and cost.** The Coach uses Claude Opus 5.5. The app's background part (the instructions, the rule book in words and the plan and history block) is cached, so follow-up questions cost less.
- **Settings › Claude.** The "what is sent" words get a paragraph for the Coach, as listed above.
- **Words in the app.** What's new has "2.38 (118)". How this works has a new part, "Coach", and its Claude part now says 12 US dollars. Signs in this app: the Coach tab colour, indigo, is listed with the other page colours.
- **Current state, in short.** Everything else is as in 2.37 (117). Older sections that name the 5 US dollar limit describe 2.37 and earlier.

## New in 2.37 (117) — course line in How this works (8 Dec 2026)

- **The first line of How this works** is "Course: learn it with a practice screen" (`guide-course`, in the Today green, no arrow because it opens outside the app, as the Settings row "The course" does). It opens the course in the browser: https://claude.ai/artifact/8rLownadXakfs4pMQhpstf (`CourseLink.url`).
- **Words in the app.** What's new has "2.37 (117)". No new mark or colour meaning, so Signs in this app is unchanged. No new test (it is a link).
- **Current state, in short.** Everything else is as in 2.36 (116).

## New in 2.36 (116) — How do you feel? becomes one slim row (7 Dec 2026)

- **The card stays, smaller.** *Before:* once today was answered, the card "How do you feel?" went away; only small grey words such as "Feeling bad" stayed on the line under the heading, and a press on those words brought the faces back (nothing on the screen said so; since 2.35 (115) it was also the only way on Today to Unwell). *Now:* the card stays at the top of Today all day, on iPhone, iPad and Mac.
- **Before the answer.** Full size: "How do you feel?" with six big faces and their words, as in 2.35 (115).
- **After a press on a face.** The answer is saved; the card stays full size with "Anything to add?", Save and Skip under the faces. *Before:* after Save or Skip the whole card went away. *Now:* after Save or Skip the card shrinks to ONE slim row: the words "How do you feel?" and, on the same row, the six faces small and without their words. It stays like that all day.
- **Today's answer.** In the slim row, the small face of today's answer is framed and filled pale in its own colour (Unwell red, Bad orange, Tired amber, OK slate grey, Good light green, Great green; unchanged from 2.35).
- **A press on a small face.** Works like on a big one: it saves that answer (still one answer a day, so it replaces the old one) and the card opens to full size again (words under the faces, "Anything to add?"). A press on the small Unwell face also opens "Not well?" (Stop sign `stop-sign`, I'm ill `ill-button`).
- **Words you added.** Grey, in quotes, under the slim row inside the card. A press on them opens the full card with the "Anything to add?" field.
- **Mac.** Resting the pointer on a small face shows its word.
- **The line under the heading.** *Before:* the grey words "Feeling bad" / "Feeling good" etc. sat there after answering (and were the hidden press target). *Now:* gone for your own answer (the framed face says it). The morning numbers line (HRV, Sleep, Resting, …) is unchanged.
- **Identifiers.** Faces `feel-0` (Unwell) … `feel-5` (Great) stay, in both sizes.
- **Unchanged.** When Magic Morning or Workout Companion gave today's answer there are no faces; the line "Feeling good — from Magic Morning", the grey "Answered in Magic Morning — change it there." and the small "Unwell" button (`feel-unwell-here`) stay as in 2.35 (115). On a device where the plan does not live in the app, Unwell is not offered. The "Not well?" pill at the foot of a session's page, Stop sign, I'm ill and the plan are unchanged.
- **Older text.** Earlier sections that say the faces go away after answering, or that a press on the "Feeling …" line brings them back (including 2.35 (115): "tap the Feeling line at the top, then Unwell"), describe 2.35 (115) and before; from 2.36 (116) the slim row of small faces is always there.
- **Words in the app.** What's new has "2.36 (116)". How this works: Today, Suggestions and away, Today further down and Stop sign / I'm ill are reworded. Signs in this app: the framed-face line reads "A face framed in its colour: today's answer."
- **Current state, in short.** Everything else is as in 2.35 (115).

## New in 2.35 (115) — Unwell is a face at the top of Today (7 Dec 2026)

- **Unwell, new.** *Before:* "How do you feel?" at the top of Today had five faces (Bad, Tired, OK, Good, Great), all in the same dark colour, and a second small grey button "Not well?" sat at the very foot of Today, under Tomorrow (two places, one grey button at the foot). *Now:* one place, at the top. The card has six faces: Unwell, Bad, Tired, OK, Good, Great. Unwell is first in the row and has a wavy mouth. The grey "Not well?" button at the foot of Today is gone (1 before, 0 now).
- **Identifiers.** Faces `feel-0` (Unwell), `feel-1` (Bad), `feel-2` (Tired), `feel-3` (OK), `feel-4` (Good), `feel-5` (Great). The small grey button on the "Answered in …" line is `feel-unwell-here`. The plate's rows stay `stop-sign` and `ill-button`.
- **What a tap on Unwell does.** Stores 0 as today's answer (Bad, Tired, OK, Good, Great were stored as 1 to 5 before; they stay) AND opens the same "Not well?" plate as before, with its two rows "Stop sign" (`stop-sign`) and "I'm ill" (`ill-button`). Later in the day: tap the "Feeling …" line at the top, then Unwell. The morning line reads "Feeling unwell".
- **Colours.** Unwell red, Bad orange, Tired amber, OK slate grey, Good light green, Great green. *Before:* all faces dark, the chosen one always green. *Now:* the chosen face gets a frame and a pale fill in its own colour.
- **Answered elsewhere.** When Magic Morning or Workout Companion already gave today's answer, the faces are not shown (as before). The line "Answered in Magic Morning — change it there." now has a small grey button "Unwell" (`feel-unwell-here`) at its right end; it does the same as the face: keeps Unwell as the answer and opens the plate with Stop sign and I'm ill.
- **Neighbour apps.** Magic Morning and Workout Companion know five answers only; Unwell (0) is handed to them as Bad (1).
- **Progress.** Progress › Load, "How you felt" bars: an Unwell morning is the shortest coloured bar. Month review, "How you felt": the word Unwell is listed only in a month that had one.
- **Niggles.** The grey line on the Niggles card now reads "If something hurts, the Stop sign page is under Unwell on Today."
- **Only with the plan in the app.** Unwell shows only when the plan lives in the app (as the "Not well?" button did).
- **Unchanged.** The small grey "Not well?" button at the foot of a session's own page (`StopSignButton`), the "Not well?" plate itself, Stop sign, I'm ill.
- **Older text.** Earlier sections and the guide chapters that say Today has a "Not well?" button at its foot describe 2.34 (114) and before; from 2.35 (115) read "Unwell, the first face at the top of Today".
- **Words in the app.** What's new has "2.35 (115)". How this works: Today, Today further down, Suggestions and away, and Stop sign / I'm ill are reworded. Signs in this app: two new lines (the six face colours; the framed face).
- **Current state, in short.** Everything else is as in 2.34 (114).

## New in 2.34 (114) — Spreadsheet tools in Done sessions (1 Dec 2026)

- **Sort.** *Before:* Done sessions was always newest first. *Now:* tap a column heading to sort by it; tap the same heading again to reverse. Identifier `done-table-head-<column title lowercase>` (for example `done-table-head-pulse`). A small chevron up/down beside the heading shows the sorted column and direction. Starts as Date, newest first.
- **Sort rules.** Numbers sort as numbers (Planned, Time, Distance, Pulse, Effort), dates as dates, words A–Z (Sport, Session, From, Notes). Empty cells always go last, in both directions. The Photos column cannot be sorted (no tap).
- **Search.** Box "Search the table" above the table, identifier `done-table-search`. Keeps only rows with the typed word in any column (session, notes, sport, from, date). Not case-sensitive.
- **Sport filter.** A menu button, identifier `done-table-sport`, showing the chosen sport ("All sports" by default). Choices: All sports, Swim, Bike, Run, Strength, Mobility, Other, Extras. Like Excel's filter arrow. Works together with the search.
- **Totals row.** Identifier `done-table-totals`. Pinned at the bottom of the table, light-coloured, always in view. Shows the number of rows shown, total planned time, total time, total distance, average pulse and average effort, counted from the rows shown (after search and filter). Averages count only rows that have a value.
- **Excel.** Button "Excel" (SF Symbol `square.and.arrow.up`) at the top, identifier `done-table-excel`. Makes a real Excel file (.xlsx) named "Done sessions <date>.xlsx" of exactly the rows shown, in the order shown. Numbers are real numbers: Planned (min), Time (min), Distance (km), Pulse, Effort. Headings in bold; a totals row at the bottom. Then the share sheet opens (Save to Files, AirDrop, Mail, Numbers/Excel).
- **Summary line.** *Before:* "All done sessions as a table". *Now:* for example "24 of 115 rows · sorted by Pulse, highest first".
- **Unchanged.** Columns, From, Notes, Photos, empty cell "–", sticky header, sideways scrolling on iPhone, tap a row to open it, Done/Escape to close.
- **Words in the app.** What's new has "2.34 (114)". How this works: the part Done sessions as a table has new lines for sort, search, the sport filter, totals and Excel. Signs in this app: two new lines (sort arrow; totals row).
- **Current state, in short.** Everything else is as in 2.33 (113).

## New in 2.33 (113) — Full name, Done sessions table, source pill (1 Dec 2026)

- **Full name.** The app is called "AMS Triathlon Training" everywhere. *Before:* "Triathlon" as the title at the top of the side list on iPad/Mac and short names elsewhere. *Now:* the display name under the icon on iPhone/iPad (iOS may cut it short, e.g. "AMS Triath…"), the Mac app name in Applications, Alfred and the Dock, and the side-list title all read "AMS Triathlon Training".
- **Table button.** Sessions page, small button "Table" (SF Symbol `tablecells`) beside Print and + Session. Accessibility identifier `sessions-table`.
- **Done sessions page.** Identifier `done-table`. Title "Done sessions", subtitle "All done sessions as a table". One row per done session and per extra, newest first, like a spreadsheet. Rows carry `done-table-row-<n>` (n = position from 0 at the top).
- **Columns.** Date, Sport, Session (title), Planned (planned time), Time (actual time), Distance, Pulse (average heart rate, bpm), Effort (RPE 1–10), From, Notes, Photos.
- **From.** "Workout Companion", "Magic Morning" or "Garmin" when the session was ticked by itself from that source; blank when logged by hand.
- **Notes.** The comment in full, wrapping over lines. **Photos:** up to 3 small pictures; "+2" (the number left over) when there are more.
- **Empty cells.** Show "–".
- **Header and scrolling.** The header row stays at the top while scrolling down. On iPhone the table also scrolls sideways.
- **Tap a row.** Opens that session, or that extra, as a tap on a card does.
- **Closing.** Button "Done"; Escape on the Mac.
- **Source pill on cards.** *Before:* only the session's own page showed a grey line "Ticked from Workout Companion". *Now:* the session card, wherever it appears (Sessions list and elsewhere), carries a small green pill with a small arrow-in symbol and the name "Workout Companion", "Magic Morning" or "Garmin". Identifier `card-source-pill`. A session ticked by hand has no pill. The grey line on the session's own page stays.
- **The bar (explained, unchanged).** The bar under the four counts on Sessions is the whole plan: solid blue = done, striped = missed, light blue = still to come; same counts as the four numbers above it.
- **Words in the app.** What's new has "2.33 (113)". How this works: The Sessions tab has new lines for Table, the source pill and the bar's three fills. Signs in this app: two new lines (green pill with a name; the bar's fills).
- **Current state, in short.** Everything else is as in 2.32 (112).

## New in 2.32 (112) — A pill for new shoes, and worn-out shoes into PARAGON (30 Nov 2026)

- **New shoes pill.** *Before:* a new pair looked like any other on Today. *Now:* while a pair is new, today's run card shows a small slate-grey pill "New shoes · 2 of 3" beside the time and zone pills.
- **When a pair is new.** It came with under 50 km (starting kilometres) and has fewer than 3 runs. After the third run the pill is gone by itself; nothing is stored.
- **Which pair.** The pair the run would count for: the one picked on the log page, otherwise the one the automatic choice gives (as in 2.31).
- **The tap.** A tap on the pill shows: "Red racers are new. Keep today's run short and easy while they settle in: this is run 2 of 3."
- **Add to PARAGON.** The "passed 700 km" note on Today has a new button "Add to PARAGON". One tap opens PARAGON with a task in its Inbox: "Buy new running shoes (Blue runners passed 700 km)"; for a bike "Look the bike over (Road bike passed 4,000 km)".
- **Unchanged.** The note, Open, the 100 km reminder and the Shoes and bikes pages.
- **Words in the app.** What's new has "2.32 (112)". How this works: Today (pill), Today further down (Add to PARAGON) and Shoes and bikes (new pairs) have new lines; no new numbered mark. Signs in this app: one new line under Today for the slate pill.
- **Current state, in short.** Everything else is as in 2.31 (111).

## New in 2.39 (119) — the Coach suggests plan changes with an Apply button (10 Dec 2026)

### The change card (2.39)

- **When.** When the Coach (2.38) suggests a change to the plan, the chat shows a card titled "Change to your plan" (`CoachChange` in Core, shown by `CoachView`). One row per session: before → after: day, session sport, minutes, "easy" if made easier, "Rest" if dropped. Buttons: Cancel and Apply (Apply is the full-colour indigo main button).
- **Nothing changes until Apply.** Cancel: the card shows "Cancelled — your plan is untouched." in grey. Apply: all changes made at once; the card shows a green tick and "Applied to your plan" and one Undo button.
- **Undo.** Puts all of that card's changes back in one go. Refused, with nothing undone, if a session was changed again since: "This session was changed again since, so nothing was undone."
- **Stale plan.** If the plan changed between the answer and the tap, Apply is refused: "Your plan has changed since; ask the Coach again."
- **The move menu.** The card can use only the rule book's moves: M1 drop to "Rest (your choice)"; M2 swap with the next easy session; M3 shorten; M4 make easier (zones 1 to 2, optionally a row or an easy spin); M5 move to another day in the same week, never a Friday; M6 bring an easy week forward; M7 an extra rest day.
- **Never.** (Until 2.40; see "New in 2.40 (120)", which replaces the longer/harder part.) A change never makes a session longer or harder, never touches a past day, and never touches a logged or missed session.
- **Hard limits.** The rule book's hard limits are checked, all but L11 (the calm limit: cards a day and a week, one open card, none in race week, a taken change left alone a week) and L12 (the per-trigger menu), because the person asked himself. If any limit fails the card shows one plain orange line starting "Not allowed:" with the reason, and only a button "Close" (the Cancel); no Apply.
- **Applied changes are ordinary plan changes.** They show on Today, Sessions, Glance and the calendar, and in Settings › Plan changes with the why-line "Coach: <headline>".
- **What is sent.** Claude now also gets the keys of the sessions of the next 14 days: key, day, sport, minutes, zone; never titles, so it can name them. Everything else sent is as in 2.38.
- **Words.** `ClaudeCoach.neverChanges` changed: it no longer says the Coach only advises; it says it suggests changes and the person applies them with Apply. The 2.38 line "Changes with an Apply button come in 2.39" is now true; 2.38's "never changes the plan" describes 2.38 only.
- **Words in the app.** What's new has "2.39 (119)". How this works: new part "coachcard" (pictures `guide-coachcard-day.jpg` / `-night.jpg`, to be taken; marks 1 rows before → after, 2 rule line, 3 Cancel / Apply, 4 Undo after Apply; mark places are first guesses to be moved on the real picture); the Coach part's "tips only" line is replaced. Signs in this app: three new lines (arrow →, the green tick on an applied card, the orange "Not allowed:" line); the green tick line now also names the Coach card, so one tick still means "done". The arrow differs from the small sort arrow beside table headings.
- **Current state, in short.** Everything else is as in 2.38 (118).

## New in 2.40 (120) — the Coach says why, and may lengthen, harden or add a session (10 Dec 2026)

- **Why line.** `CoachCard.why` (new, optional). Claude may give `"why"` in the block: one short line, kept to 140 characters. The card shows it under the headline in grey as "Why: …" (`coach-card-why`). If Claude gives none, no line. The instructions ask for at most 120 characters naming the numbers or notes that led to the change.
- **Fourth starter.** `ClaudeCoach.starters` has a fourth question: "Make this week lighter". The empty chat now shows four.
- **New moves for Coach cards.** `longer` (more minutes than planned), `harder` (a zone such as Z2 or Z3–Z4, or RPE for strength) and `add` (sport swim, bike, run or strength; day; 10 to 600 minutes; zone). A new session is called, for example, "Run (from the Coach)". Longer must mean more minutes than planned, shorter fewer.
- **Week total.** His choice, 10 Dec 2026: the week's total minutes may never go over what the plan gave that week. To add minutes the card must take the same from another session of that week, on the same card. A card over shows "Not allowed: that week would go over its planned time (… of … min)." and has no Apply.
- **Rules that still hold.** Friday rest, no two hard days in a row, key sessions, nothing in the past, nothing already logged or marked missed. The other hard limits are checked as in 2.39 (L11 and L12 still not).
- **L7 for Coach cards.** The rule book's own rule L7, "nothing longer, nothing harder, no new session", still holds for the app's own suggestion cards. Only Coach cards are exempt from it (`CoachChange.problem` leaves L7 out).
- **The after-line.** `CoachChange.describe` shows the zone when the session is not easy, for example "Thu 17 Dec · Run · 45 min · Z3–Z4". Easy sessions still read "easy". A session that is new has "—" before it.
- **Replaced by this.** The 2.39 statements that a Coach card is never longer or harder, and that it uses only the moves M1 to M7, are replaced by the above.
- **Words in the app.** What's new has "2.40 (120)". How this works: the Coach part (fourth starter) and "A change from the Coach" (Why line, longer, harder, new session, week minutes; the old "never longer or harder" line is gone). Signs in this app: the Not allowed line also covers a week over its minutes; one new line for the grey Why line.
- **Course.** The Coach chapter (`071-coa.js`) teaches the fourth starter, the Why line and the week-minutes refusal.
- **Current state, in short.** Everything else is as in 2.39 (119).

## New in 2.41 (121) — week line on Coach cards, learning from choices, keys through iCloud Keychain (10 Dec 2026)

- **Week line.** A Coach card that changes minutes shows one small indigo line under the rows with the plan week's total minutes before and after, for example "Week: 417 → 417 min". A card that touches two weeks shows "Week 12: 417 → 400 min · Week 13: 380 → 397 min". A card that changes no minutes shows no line. Accessibility id `coach-card-week`. Figures here are invented.
- **Learning from choices.** The Coach is given his last 12 answers to its change cards: applied and kept, cancelled, and applied then undone. The instructions tell it to suggest more like the ones he kept and fewer like the ones he cancelled or undid. Nothing new on screen. Sent: the kind of change and the answer only; never session titles, notes or his name.
- **Keys through iCloud Keychain.** Before: the Claude (Anthropic) key and the Garmin key were each kept on the device where they were typed, so a key typed on the Mac never showed on the iPhone. Now: both are saved so that iCloud Keychain carries them to his other devices; he types a key once. Needs iCloud Keychain switched on (Settings › your name › iCloud › Passwords and Keychain). Without it a key stays on its own device as before.
- **Move of an older key.** A key saved before 2.41 moves over by itself the first time the app opens on that device, so the app must be opened once on the device where the key was typed. Remove the key removes it everywhere it is synced.
- **Words in the app.** What's new has "2.41 (121)". How this works: "A change from the Coach" (week line), "Coach" (learns from your choices), "Garmin" and "Claude" (Type the key once: it reaches your other devices through iCloud Keychain; the old "stays on this device" lines go). Signs in this app: no change, the week line is plain grey words.
- **Course.** The Coach chapter (`071-coa.js`) teaches the week line, the learning from past choices and keys reaching all devices.
- **Current state, in short.** Everything else is as in 2.40 (120).

## New in 2.50 (138) — 15 December 2026: simpler everywhere (his picks T1–T15) and shorten never lengthens

His ask (15 Dec 2026): make the app more understandable, simple and efficient. He ticked all fifteen ideas T1–T15. Rule for every pick: nothing loses data and every folded or moved thing stays reachable. Lanes: today (T1, T4, T5, T6), nav (T2, T3, T12, T15 Plan + Sessions), sessions (T7, T11, T14, T15 Why), settings (T8, T9), words (T10 + Settings pointers), texts (T13 + every text). This section is the current truth; older sections that describe the same screens carry a "2.50:" pointer here.

### 2.50.1 Today (T1, T4, T5, T6) — `TodayView.swift`, Core `Today250.swift`

**Page order, top to bottom:** title · illness card or way-back band (own rules, never folded) · away line · today's session cards (or the "on hold" fold / rest card / "No plan yet") · today's extras · "Marked done … · Undo" action lines · morning figures · "How do you feel?" · "+ Extra workout" pill · This week card · notes · "N planned sessions fell in your rest days" line · Tomorrow. *Before:* status, Since yesterday, morning figures, feel, sore question, suggestion, action lines, race, week card, sessions, extras, eight more cards, earlier days, Extra pill, Week so far, Tomorrow.

**T1 Done on Today.** Under each of today's session cards still to do, right-aligned, full `Theme.today`, tick + "Done · 45m". Same words and same one tap as the session page (`Store.logAsPlanned`), so the "Marked done: … · Undo" line follows. Id `today-done-<day>-<sport>`. No button when the session is done or missed, has no planned length, cannot be logged on this device, or while resting after illness; the card still opens the session page.

**T4 week line.** Under "This week" one line, id `week-line`, from `WeekLine250.words(done:planned:paceDelta:)`:

| Case | Words |
|---|---|
| planned ≥ 1 min, \|paceDelta\| < 5 min | `1h 15m of 3h 40m · as planned` (before: "on track") |
| paceDelta < −5 min | `1h 15m of 3h 40m · 5m less than planned` |
| paceDelta > +5 min | `1h 15m of 3h 40m · 10m more than planned` |
| nothing done yet | `0m of 3h 40m · as planned` (or less than planned) |
| planned < 1 min, done ≥ 1 min | `45m done · nothing planned` |
| nothing planned, nothing done | `Nothing planned this week` |

paceDelta = done − `WeekPace.due` (unchanged rule: a session planned for today is owed only once it is recorded). Gone: the per cent, the notch bar (`WeekProgress` removed), id `week-pace-words` (merged into `week-line`).

**T5 one week card.** "This week" keeps its Key button (new id `week-key`; before, a tap anywhere on the card toggled the key — now only Key does), the day-column drawing and the "Next: …" line when under plan (`week-next`). At its foot a chevron + "Show sports" / "Hide sports" (`week-sports-toggle`, `WeekLine250.foldWord`; a tap anywhere on the card does the same). Kept per device: `@AppStorage today250.sportsOpen`. Unfolded: "1h planned today" (`week-today-words`), "+1h extra" amber (`week-extra-words`), then the per-sport lines (`week-so-far`, `week-so-far-<sport>`). The separate WEEK SO FAR card and its heading are gone.

**T6 one note open** (the line "n more notes" is gone since 2.75, see there). All note-like cards stand under the week card. The first one that has something to show is open; the rest wait behind a chevron + "1 more note" / "3 more notes" (`today-more-notes`, `TodayCard250.moreWords`). A tap opens them in place (container id `today-notes-open`, otherwise `today-notes`); "Show fewer" (`today-notes-fewer`) folds them. Opened state is not kept (folded at the next start). The count is real: each card still decides by its own rules whether it shows; the page measures which do. **Priority order** (`TodayCard250`, rank = raw value):

1. health — the illness card / way-back band; outside the notes, never folded, never counted
2. Still sore? (the hurt follow-up question and its reply)
3. suggestion — today's suggestion card, also the week-jump card and the "paused" line
4. race — the tune-up question, race week, the race report
5. Since yesterday
6. "Next week" — the rules' offer and the Coach's Sunday check-in card, under their one 2.49 heading
7. Sunday "Next week" sessions card
8. Your week with Claude
9. New block (its first three days)
10. Zones from your sessions
11. Garmin not read since …
12. shoes or bike past the limit
13. Earlier days, not marked

The old-zones note is on the Zones page only, so it is not in the list. **Never notes, never folded:** session cards, extras, action lines, feel, week card, Extra pill, Tomorrow, away line, the red "Logging has not reached Dropbox" warning, "fell in your rest days". **Moved:** "Garmin not read since …" left the morning figures and is note 11 (it now also shows when there are no morning figures). `TuningTodayCards` is no longer called from Today (its three parts are used directly).

### 2.50.2 Tabs, Progress and the wide layout (T2, T3, T12, T15) — `TabMark.swift`, `AMSWorkoutSyncApp.swift`, `WideRoot.swift`, `ProgressView.swift`, Core `ProgressHidden`, `SystemLink`

**T2 tab marks.** iPhone tab bar (24 pt) and side list (26 pt), each in its page colour, the word under / beside it:

| Page | Mark | Name |
|---|---|---|
| Today | the today mark | `icon-today` |
| Sessions | a list | library `ControlMark.list` (`control-list`) |
| Body | heart with a pulse line (unchanged) | `icon-body` |
| Coach | a person in a ring (stands in for a chat bubble, which the pinned AMSIcons revision 2c5c095 does not hold; one line `TabMark.coach` switches it) | library `AppMark.person` |
| Progress | rising bars | `icon-progress` |
| Settings | a gear | library `ControlMark.settings` |
| Plan (side list only) | the plan mark | `icon-plan` |

Before: sports (swimmer, bike, mobility figure, walker, runner, dumbbell). The illness "Rest"/step mark on the Today tab and the Coach dot are unchanged.

**T3 tabs.** iPhone: Today, Sessions, Body, Coach, Progress, Settings (ids `tab-today`, `tab-plan`, `tab-body`, `tab-coach`, `tab-progress`, `tab-settings`; `tab-glance` gone). Side list: Today, Plan, Body, Coach, Progress, Settings (`side-glance` and `side-sessions` gone). The open tab fills its sixth of the bar.

**⌘ keys (iPad with a keyboard, Mac):**

| Key | Page |
|---|---|
| ⌘1 | Today |
| ⌘2 | Plan |
| ⌘3 | Body |
| ⌘4 | Coach |
| ⌘5 | Progress |
| ⌘6 | Settings |

Hold-⌘ hints follow; the Keys plate row reads "⌘1 … ⌘6 Open Today, Plan, Body, Coach, Progress, Settings" (before ⌘1…⌘7, already out of step). ⌘N new session as before. On Plan › List, ⌘T goes to the Today page and ← → do nothing.

**One Progress page, in order:** title → "Hours, week by week" chart (`glance-chart`) → Your way back row → jump tiles → race card → race legs / simulations card (`glance-race`) → three season tiles (★ main sessions, phase "now · week n of m", extras) → Phases (`glance-phases`, narrow windows only) → fitness / counts cards → month, steady weeks, bests, tests → How the plan is built (`glance-built`), Tests and zones (`glance-zones`), Rules for bending the plan (`glance-rules`), Where the hours went (`glance-sports`) → closing line → footnote. Wide: race card and tiles side by side, the last four in three columns. Page colour purple; the season cards keep amber headings. **Dropped as duplicates:** the Glance tiles race (days to go), done (hours done of planned, "% done") and season (the whole build) — the race card says them; the race card's own date line; Progress's twelve-week `MixCard` ("Where the hours went", with its ±5-point drift note) — the season one stays. Removed ids: `glance-page`, `glance-title`, `glance-empty`, `glance-tile-race`, `glance-tile-done`, `glance-tile-season`.

**T12 hidden parts.** Left out while empty (Core `ProgressHidden`): "Nothing has happened yet" card; Is it working? (was "Not enough logged yet…"); Fitness and freshness (its tile shows the first sport's change or is absent); Twelve weeks (fewer than 3 weeks); Time in zones (was "No time in zones yet this week"; its Reading… / try-again states stay); Fitter at the same pulse (was "Not enough steady runs or rides…"); Where the hours went (was "Nothing done yet."); Tests and zones (only when there are neither test weeks nor zones). At the foot one purple line, id `progress-hidden-parts`: "1 part appears once more is logged" / "N parts appear once more is logged"; no line when none is hidden. Kept: the Routes card with its "add your Garmin key" words (set-up, not logging), Your way back, the "Too early to read much into this" note.

**T15 Plan + Sessions as one (iPad, Mac).** One side-list row "Plan" (`side-plan`). The capsule switch "List · Week · Month · Year", plan blue (`plan-view-switch`, `plan-view-list|week|month|year`; was `plan-switch`, `plan-switch-…`). List = the Sessions list (PlanTab, its own title "Sessions" and filters) under the season bars and the switch (`plan-list`); bars and switch step aside while a session opened from the list shows; a tap on a season bar goes to that Week. Remembered per device: `@AppStorage amsws.planView`. iPhone unchanged.

**Links (`SystemLink.landing(page:wide:rememberedPlanView:)`):**

| Link | iPhone | iPad / Mac |
|---|---|---|
| `amsworkoutsync://glance` | Progress (was not a working link before; added to `SystemLink.pages`) | Progress |
| `amsworkoutsync://sessions` | Sessions tab | Plan on List |
| `amsworkoutsync://plan` | Sessions tab, as before | Plan on the remembered Week / Month / Year (Week when List was remembered) |
| every other page | unchanged | unchanged |

Home Screen actions and Spotlight unchanged.

### 2.50.3 The session page, the Sessions list, the watch line, Why (T7, T11, T14, T15) — `SessionView.swift`, `PlanTab.swift`, `SessionPulseLine.swift`, Core `Sessions250.swift`

**T7 action row.** Open session: "Done · 45m" (main button, full green, `session-done-as-planned`) · then "Log details" (`session-log-details`) and "Missed" (`session-missed`), equally wide · then **More** (`session-more`). Missed session: "Done · 45m", "Log it after all", More. Done session: "Fill from Garmin" (only until the watch's numbers are in), the pen (only when there are no figures yet), More. The share glyph left the top bar.

**More, in four groups (words only):**

| Group | Entries (id) | When |
|---|---|---|
| 1 | Move to another day (`session-move`) | open sessions only, never missed or done |
| 1 | Change (`session-change`) · Repeat… (`session-repeat`) · Save as favourite / In your favourites (`favourite-save`) · Send it to somebody… (icon-share, new `session-more-send`) | always |
| 2 | Pool card (`pool-card-open`) · drill cards (`session-drill-cards`) · Swim video check (`session-swim-check`) · This block: … (`session-block-intro`) · No-gym version (`nogym-open`) · Open Workout Companion (`open-workouts`) · Ask the Coach (icon-walk, `session-ask-coach`) | each when it fits, as before |
| 3 | Not well (`not-well`) | as before |
| 4 | Not done after all (`session-not-done`, red, last; still asks first) | done sessions only |

Nothing removed. Still on the page: zone pill, Garmin "Show the steps" card, How hard was it?, Something hurts?, the day's action line with its Undo, What you did + pen, notes, photos (Add photo), the watch section, the way-back step label (`session-ladder`). Away without a gym: the filled "No-gym version" card stays on the page as the first choice. `SessionFavouriteRow`, `PoolCardButton`, `CoachSessionRows`, `StopSignButton`, `SessionScoreBlock` still exist, unused.

**T11 Sessions filters.** Chips "Upcoming" and "Done" with counts, and a third chip "More ▾" (menu `sessions-more`: "Missed · 3" `sessions-more-missed`, "All · 40" `sessions-more-all`). While Missed or All is on, the chip is filled and reads "Missed ▾" / "All ▾" with its count; a tap on Upcoming or Done goes back. The lists themselves (6.2) are unchanged. The plan bar (6.3, `sessions-bar`) is gone from Sessions; the whole season shows on Progress. Removed ids: `sessions-filter-missed`, `sessions-filter-all`, `sessions-bar`.

**T14 the watch's pulse line** (`session-pulse-line`, Core `SessionPulse.line(zoneSeconds:plannedZone:averageHr:)`), one grey line on a done session:

| Case | Line |
|---|---|
| zones and a planned zone, on target | `Pulse: 32 of 45 min in zone 2` |
| … more than a little above (where the old word said A bit hard / Too hard) | `Pulse: 32 of 45 min in zone 2 · 11 min above it` |
| … mostly below | `Pulse: 20 of 45 min in zone 2 · most of it below zone 2` |
| zones, no planned zone, enough time | `Pulse: most in zone 3, 28 of 45 min` |
| no zones, an average pulse | `Pulse: average 128` |
| nothing measured | no line |

Removed from the screen: `session-score`, `session-score-word`, `session-score-line`. `SessionScore.Word.text` ("A bit hard" / "Too hard" / "On target") is shown nowhere now. The word "hard" stays only in his own answer (How hard was it? 1–10) and in plan words.

**T15 one Why line** (`session-why`, Core `SessionWhy.line(purpose:reason:)`): "Why: <plan purpose> · <app reason>". Either alone stands alone; when both say the same, or one contains the other (compared lower-case, letters and digits only), only the longer is said; a "Why:" already in front is never doubled. The plan's Purpose / Why / Zweck section (`SessionWhy.isWhyHeading`) is no longer drawn as a section card. Today's card is unchanged.

### 2.50.4 Settings and Connections (T8, T9) — `SettingsView.swift`, `PlanSafePage.swift`, `ConnectionPages250.swift`, Core `PlanSafety250.swift`

**Settings, top to bottom:** title · Away* · My week shape* · Reminders · Connections · Your plan is safe · heading "Your plan" (Excel/iPad rows as before, or*: Mobility and strength, Drill cards, Favourite sessions, Changes to the plan, Suggestions, Make a new plan, Go back to Excel) · Waiting to sync (iPhone, Dropbox only) · Your zones + Sleep need (`garmin-sleep-need`) · Extra workouts · Race and kit (Race, Shoes and bikes) · Photos · Weather · Your two neighbour apps · Colours and shapes · This app (How this works, course, What's new + version). (* = only when the plan lives in the app.) Gone from Settings: the rows Apple Health, Garmin, Claude, Calendar, Dropbox, and the five storage rows.

**Your plan is safe row** (`settings-plan-safe`; Core `PlanSafety250.state(_:now:)`). Proof = iCloud "Same on all devices" (the plan really went up), or the spreadsheet copy in Dropbox really saved with no failure after it. Safety copies and the weekly spreadsheet copy sit on this device: named in the proof line, never proof alone.

| Facts | Title | Mark | Line |
|---|---|---|---|
| plan in the app, iCloud same | Your plan is safe | green tick | `In iCloud · safety copy from today` (then the Dropbox copy day, the newest safety copy or else the spreadsheet copy) |
| plan in the app, Dropbox copy saved | Your plan is safe | green tick | `copy in Dropbox from yesterday · …` |
| no proof, iCloud still sending, Dropbox not failed | Not checked yet | orange ! | `iCloud is still sending your plan. Nothing to do: the app checks again by itself.` (2.51.1; before `Not checked yet — iCloud is still sending your plan`) |
| no proof otherwise | Your plan needs a look | orange ! | (2.51.1: no longer starts with `Your plan needs a look — `) reasons joined "a, b and c": iCloud is off / iCloud has a problem / iCloud has not finished sending; the copy in Dropbox could not be saved; there is no safety copy yet / the newest safety copy is N days old (older than 7) / your copies are only on this device, first letter capitalised unless it starts with iCloud, then `. ` and what to do (`PlanSafety250.whatToDo`): iCloud off → `Sign in to iCloud on this device, then open the app again.`; iCloud problem → `Open iCloud on the next page to see what it needs.`; otherwise (only the Dropbox copy failed) → `The app tries the Dropbox copy again the next time you open it.` |
| plan still in Excel (iPhone) | Not checked yet | orange ! | `Your plan lives in the Excel file in Dropbox, so the app cannot check its copies` |
| iPad / Mac waiting for the plan | Not checked yet | orange ! | `Your plan has not arrived on this device yet` |

Days read "today", "yesterday" or "12 Dec". A tap opens **Where your plan is kept** (`plan-safe-page` on its title, state `plan-safe-state`): iCloud (`settings-icloud` → ICloudPage), Lives in this app (`plan-home`), Safety copies (`plan-safety`), Spreadsheet copy (`plan-copy`, Save a copy now + Files caption), Copy in Dropbox (`plan-dropbox-copy`, iPhone) — words and controls unchanged.

**Connections (T9).** Every row with › opens a page: Garmin → Garmin page; Gym sessions → Garmin page (its folder); Claude → Claude page; iCloud → iCloud page; Apple Health → new page "Apple Health" (the old Health section, ids kept, title `health-page-title`); Calendar → new page "Calendar" (CalendarSettings, or "Kept by your iPhone" `calendar-on-iphone`; title `calendar-page-title`); Dropbox → new page "Dropbox" (Connect / Disconnect + the Dropbox browser; title `dropbox-page-title`, buttons `dropbox-connect` / `dropbox-disconnect`, were `settings-row-action`); Reminders → Reminders page. Weather and Notes have no ›; the Weather switch stays on Settings. Row ids `connection-<id>` are on the tappable link. Dropbox is always listed on iPhone (Off + hint when unused); Calendar now also on iPad / Mac (Off · "Kept by your iPhone…"). Off / needs-you hints say "Tap this row to …" instead of "Settings › Garmin". The Mac's Escape on the new pages is the normal Back.

**Pointers fixed in other screens (words lane):** Body "Settings › Your zones › Sleep need" and "Settings › Connections › Garmin"; Routes "Settings › Connections › Garmin"; Coach "Open Settings › Connections › Claude"; Claude review "Settings → Connections → Claude"; iCloud "Settings › Your plan is safe › iCloud" and "… › Safety copies".

### 2.50.5 Not well (T10) — Core `NotWell250.swift` (`NotWellWords`)

One name for the door, everywhere: the sixth face of How do you feel? ("Unwell" → "Not well"; stored value stays `.unwell`; the neighbour line reads "Feeling not well"), Today's "feel answered in another app" button, the entry in a session's More, the pill ("Not well?" → "Not well"), the plate title ("Not well?" → "Not well"), the way-back button on the illness status ("Not well after all" → "Not well", same question "What is it?" and answers; id `ill-not-well`). The plate: row 1 "Stop sign" — word in red with a thin red outline, first (`stop-sign`); row 2 "Illness" (was "I'm ill"; `ill-button`), same line under it, same behaviour; the illness page title is "Illness". Claude prompts and the doctor line say "under Not well"; the illness gate also catches "unwell" and "not well" (careful side: "not well prepared" counts too).

### 2.50.6 How this works in two layers (T13) — `Guide.swift`, `GuideContent.swift`, `GuideKit.swift`

* **The basics** (group id `guide-basics`, heading "The basics"), six parts open, in order (`GuideContent.basicIds`): `today` Today, `session` A session's page, `logform` Logging a session, `suggest` Suggestions and away, `stop` Not well (was "Stop sign, I'm ill, Something hurts"), `signs` Signs in this app.
* **Everything else** (`guide-everything-else`): one row, chevron + "Everything else · 42 parts", folded each time the guide opens; a tap opens the other 42 parts in place, in their old order (What this app is first).
* **Signs in this app** shows the heading "On Today" and the signs on Today; one row "Signs on the other pages · N" (`guide-signs-rest`, N = lines without headings) unfolds the rest in place. The big viewer of a part shows all its lines.
* A part asked for by a link or switch (`AMSWS_GUIDE=<part id>`) opens its layer (`GuideContent.layer(of:)`); any other word, e.g. `AMSWS_GUIDE=everything`, opens Everything else.
* Parts: 48 (was 47): new `plansafe` "Where your plan is kept" (picture `plansafe`); `glance` is now "Progress on iPad and Mac" (purple); `notwell` is "Not well, on the way back"; `logform` "Logging a session".
* Screen test `UITests/Guide250UITests.swift`.

### 2.50.7 Shorten never lengthens (fix) — Core `RuleBook.shortenTarget(planned:limit:floor:)`

The "long session grew too fast" card (t4) shortens to: the limit rounded **down** to five minutes (was: to the nearest five, so 58 could become 60 — above a 59-minute plan), lifted to the guide's floor (70 % of planned) when the step lies below it but never above the planned length; when the answer is not below the planned length there is no card. Test `Shorten250Tests` (every planned length 20–200).

### 2.50.8 Signs

New in meaning: none beyond these, all listed in Signs in this app: chevron + word = unfolds in place (Show sports, N more notes, Everything else, Signs on the other pages); "More" = a menu of words; "▾" on the Sessions More chip = a menu opens; green tick on Your plan is safe = proven safe; orange ! on it = needs a look or not checked yet; the six tab marks. Removed: the week bar and its grey notch, the per cent, the striped plan bar on Sessions (the outline/fill season bars on Progress stay), "A bit hard / Too hard / On target". Possible clashes found in the sign check: (a) green tick = done everywhere, and now also "proven safe" on one Settings row; (b) orange ! = gentle note (Today, Your way back), not read lately (Connections) and needs a look (Your plan is safe) — all "look, nothing broken now"; (c) rising bars = Progress tab and the step Three quarters; the plan mark = Plan row and Back on your plan; (d) a small heart on Log details / Fill from Garmin = Apple Health, near the heart with a pulse line = Body.

### 2.50.9 Picture switches (DEBUG)

`AMSWS_NOTES=1…4` (invented notes in order Since yesterday, Sunday card, shoes past limit, Garmin old — the 4th only with Garmin on), `AMSWS_NOTES_OPEN=1`, `AMSWS_WEEK_SPORTS=1`; `AMSWS_TAB=progress` / `AMSWS_SIDE=progress` (`glance` also opens Progress); `AMSWS_SIDE=plan AMSWS_PLANVIEW=list|week|month|year` (`AMSWS_PLAN` still works; `AMSWS_SIDE=sessions` = Plan on List); `AMSWS_CMDHELD=1`, `AMSWS_KEYS=1`; `AMSWS_SESSION_MORE=1` (with `AMSWS_PLANNED` or `AMSWS_DONE`: More's entries laid out on the page, `session-more-picture`); `AMSWS_LIST=Missed`; `AMSWS_SAFE_PAGE=1`, `AMSWS_SAFE=safe|attention|unknown`; `AMSWS_CONNECTIONS_PAGE=1 [AMSWS_CONNECTIONS=mixed]`; `AMSWS_GUIDE=<part>|everything|1`. `AMSWS_SCROLL=calendar` no longer has a target.

### 2.50.10 Tests

Core: Today250Tests (6), Links250Tests (5), ProgressHidden250Tests (1), Sessions250Tests (2), PlanSafe250Tests (10), NotWell250Tests (3), Shorten250Tests. Screen tests (compiled, run by the lead): Today250UITests, Nav250UITests, PlanSwitch250UITests, Session250UITests, Settings250UITests, Guide250UITests; older tests fixed for moved ids.

### 2.50.11 Known limits

Nothing of 2.50 was seen on a screen by the lanes; the lead's picture round checks it. The folded notes are kept alive at zero height and hidden from touch and VoiceOver. The Coach tab mark is a stand-in person until the icon package has the chat bubble. Progress works out the season data on every redraw (as At a glance did). The hurt follow-up, the list of ways back, the action lines, the sports fold and the Plan view are per device. A device still on 2.49 shows the old seven tabs and words; use the same version on all devices. Nothing offers to make a missed session up (unchanged since 2.49.1).

## New in 2.49.6 (137) — 15 December 2026

His pick after 2.49.5: the new button names on every card.

* `RuleBookWords.takeIt` = "Change my plan", `keepMyPlan` = "Train as planned" (were "Take it", "Keep my plan"); `illTake` = "Make it easier", `illKeep` = `keepMyPlan`.
* `RuleBookWords.easierTriggers` = section5, t1, t3, t4, t5, hurts (Q2), hurtsOn (Q3), weekJump, cameInBreaking: cards whose every choice only shortens, eases, drops, adds a rest day or brings an easy week forward. `takeWord(trigger)` gives "Make it easier" for these, "Change my plan" for the rest (away, backToBack Q1). `keepWord` is always "Train as planned". Per choice, `takeWord(record, choice:)`: a choice holding `swapWithNextEasy` or `moveToDay` says "Change my plan" even on an easier-kind card (t1 step 1 offers a swap). The main button uses choice 0, each "Other choice" row its own choice.
* "Change my plan" / "Train as planned" also on: Coach change cards (`CoachView`; Claude's `CoachChange.instructions` and `ClaudeCoach` system words name them and forbid Apply, Cancel, Take it, Keep my plan), Next week tuned (`tuned-take/keep`), the tune-up room card (`tuneup-room-take/keep`), Lay out my weeks (`WeekShapeView`). Identifiers unchanged.
* Lines that named the old button: Settings › Suggestions header, the away page, the race page tune-up note, `ReturnLadder` lines (Make it easier since 2.49.5). Old What's new entries keep the old words (history).
* Tests: `Words249Tests.testTheCoachCardSpeaksLikeEveryOtherCard` and `Clear2495Tests` updated (t1 → Make it easier, away and backToBack → Change my plan).

## New in 2.49.5 (136) — 15 December 2026

His three asks from two screenshots of 15 Dec 2026, plus two picks in the same round.

* **Illness card reads as a proposal.** `SuggestionCardView` shows a small blue caps word "SUGGESTION" (`RuleBookWords.suggestionLabel`, `suggestion-label`) above every card's headline. For a `.section5` card (the way back after illness) the headline is shown through `RuleBookWords.illProposal(_:)`, read at display so saved cards change too: "Next N day(s): easy, and half the minutes" → "Make the next day / the next N days easy, with half the minutes?"; "easy and shorter, no hard sessions" → "Make … easy and shorter, with no hard sessions?"; "half the minutes, all easy" → "Cut … to half the minutes, all easy?"; "three quarters of the minutes, one hard session" → "Cut … to three quarters of the minutes, with one hard session?". Other headlines (e.g. the row-instead choice) are left as they are. The stored record, Changes to the plan and the Undo line keep the original words.
* **Illness card buttons.** `RuleBookWords.takeWord/keepWord(trigger)`: `.section5` → "Make it easier" (`illTake`, solid blue) and "Train as planned" (`illKeep`, outlined); every other card keeps "Take it" / "Keep my plan" (Coach, Next week tuned, tune-up, Lay out my weeks unchanged). Identifiers unchanged (`suggestion-take`, `suggestion-keep`). `TodayNext.card(closesOn:today:illness:)`: for the illness card "Next: the card closes tonight if you do not answer; you then train as planned." `ReturnLadder.todayLine` and `cardWords` (nil answer) say "tap Make it easier".
* **The way back moves on by date, and says so.** No logic changed: `RuleBook.wayBack` is by date and `ReturnLadder.stairs/status` read `keeper.today`. His case (fever from 5 Dec, well since 11 Dec): rest to 13 Dec, Two easy days 14–15 Dec (day 1 of 2, day 2 of 2), Half and all easy from 16 Dec. New `ReturnLadder.Status.next` from `ReturnLadder.nextLine(stairs, today:)`: "Tomorrow step 3 starts by itself: Half and all easy" or "Fri 18 Sep step 3 starts by itself: …"; nil on the last step or while the next step's first day is not known. Shown on the green band under its line (`ill-next-step`, caption, text at 80 %).
* **Not well after all.** `Label` with SF Symbol `thermometer.medium` before the words; the small button on the band sits on the right (`HStack { Spacer; button }`). Same colours (pale coral ground, coral ink), same identifier `ill-not-well`. The rest card's full-width button gets the same icon.
* **How do you feel? folds.** `FeelCard` with `slim` (answered, not adding words) now shows `foldedRow` (`feel-folded`, a button): today's face 18 pt in its colour, `Feel.spoken` ("Feeling good"), the start of his words in grey on one line, and green "Change" on the right. A tap opens the 2.36 slim row (question and six small faces, his words tappable to edit); picking a face folds it again; adding words and Save/Skip fold it again.
* **Picture switch** (Debug): `AMSWS_SUGGEST=ill` seeds an invented `.section5` card "Next 1 day: easy, and half the minutes".
* **Tests.** Data: `Clear2495Tests` (illProposal, button words, the card's Next line; his dates: 14 Dec day 1 of 2 with "Wed 16 Dec step 3 starts by itself", 15 Dec day 2 of 2 with "Tomorrow …", 16 Dec step 3 day 1 of 7). `WayBack243Tests` expects "Make it easier". Screen tests `FeelNote210UITests` and `WorkoutSyncUITests` 19 tap `feel-folded` first.

## New in 2.49.4 (135) — 14 December 2026
- **Guide picture `nextweek`.** `GuideContent.swift` part `nextweek` now has `picture: "nextweek"` and circles 1 (Next week, tuned), 2 (the Coach's check-in card, Read it in Coach), 3 (the Next: line); lines 1 and 2 split the old first line. Picture 390 × 624 points, day and night.
- **Picture switch `AMSWS_SUNDAY=1` (Debug only).** Set at app start (`AMSWorkoutSyncApp.fakeSunday()`, before anything reads the switches): the day becomes the Sunday of the week of `AMSWS_TODAY` (or today), and it turns on `AMSWS_PAIR=1`, `AMSWS_TUNED=card`, `AMSWS_COACH=checkin` and `AMSWS_FAKE_CLAUDE=1` (an explicit `AMSWS_TUNED`/`AMSWS_COACH` wins). The Sunday reminder card is NOT turned on (it has its own switch, `AMSWS_SUNDAY_CARD`). `tools/guide-pictures.py` row `nextweek`: `AMSWS_TODAY=2026-09-10 AMSWS_SUNDAY=1 AMSWS_TODAY_OFFSET=820` (the invented plan's Sun 13 Sep: its next week has a 45-minute bike the Coach's invented card can shorten; Sun 20 Sep has none). `NextWeekPairArea` now retries the invented Coach card for up to 6 seconds (it needs the morning numbers, which a fresh start reads late).
- **iPad pictures retaken.** `week`, `month`, `year`, `glance`, day and night, from the 2.49.3 screens. `tablewide` stays in the picture tool but is not used by any guide part.
- **Dead move check removed.** `ReminderSession.moveToTodayAllowed` is gone, and with it the per-session `keeper.note(forMoving:)` check in `ReminderCentre.sessions()`. Every missed notice uses category `reminder-missed`; `reminder-missed-move` stays registered (same two buttons) only for notices an older version laid. Because iOS reads the buttons from the registered category, such an old notice now shows only Skip it and It is done; `ReminderAction.moveToToday` stays as a safety net that only opens the session. Data test renamed `testMissedYesterdayAsksSkipOrDone`.
- **Repository.** Three stray untracked copies `AMSWorkoutSync 2/3/4.xcodeproj` were moved to the Trash.

## New in 2.49.3 (134) — 14 December 2026

* **Missed-session notice: no Move to today.** `Reminders.schedule` gives every missed question `[.skip, .itIsDone]`; `ReminderSession.moveToTodayAllowed` is still filled but no longer read (removed in 2.49.4). Both iOS categories (`reminder-missed-move`, `reminder-missed`) now carry only `reminder-skip` and `reminder-done`. An older pending notice whose `reminder-move` is tapped only opens the session (`answer` → `open(session)`); `Store.move` is never called from a notice. Test: `RemindersTests` expects `[.skip, .itIsDone]`.
* **Words.** Settings › Reminders and How this works › Reminders (line 4) no longer name Move to today. At a glance › done tile note: `N % done` (was `N % kept`). Old What's new entries keep their words as they were at the time.
* Supersedes the `reminder-move` lines in the Reminders sections below (kept for history).

## New in 2.49.2 (133) — 14 December 2026

Guide pictures only. 28 pictures in `App/Resources/Guide` retaken from the 2.49 screens (fixture plan, `tools/guide-pictures.py`); 8 parts that had none now have `picture:` set in `GuideContent.swift`: `notwell`, `waylength`, `illrace`, `undoline`, `sinceyesterday`, `bigweek`, `sore`, `connections`. The `nextweek` part stayed words-only here (it got its picture in 2.49.4). Circles moved on `today`, `ill`, `suggest`, `done`, `stop`, `claude`. New picture switch (Debug only): `AMSWS_CLAUDE_SCROLL=key` scrolls Settings › Claude to the key area (`claude-keyarea`). Stop sign guide lines rewritten to match 2.49 (pause starts only on Pause suggestions). The course (`docs/intro`) now teaches 2.49.1 (132): 25 chapters, 475 steps.

## New in 2.49.1 (132) — 14 December 2026

Rule T2 ("a missed main session in a 2–3 day gap": move it to a later day in place of an easy session) is no longer asked: `RuleBook.evaluate` leaves `t2MissedKey` out of its order. His principle, 14 December 2026: a missed session is gone for ever. The function and the trigger value `.t2` stay so old log entries read. Test: `RuleBookTriggerTests.testAMissedMainSessionIsNeverOfferedOnALaterDay`. Wherever older sections of this document describe T2, it no longer fires.

## New in 2.49 (131) — 14 December 2026

Release 2.49 (131), 14 December 2026. Before: a way back always had two steps of 7 days, a missed tick could not be told apart from a forgotten one, the Stop sign paused on opening, each device had its own Claude limit and iCloud said "Same on all devices" too early. Now: the way back follows the days away, there is one "what I did · Undo" line, "Not well after all" works on every step, a Connections page shows every outside source, and the words are one set. Tests: `Ill249Tests` (10), `Train249Tests` (10), `See249Tests` (15), `Conn249Tests` (24), `Words249Tests` (6). All strings below are copied from the code (Core `ReturnLadder.swift`, `RuleBookHealth.swift`, `Train249.swift`, `TodayActions.swift`, `TodayNext.swift`, `SinceYesterday.swift`, `NextWeekPair.swift`, `Connections.swift`, `WeekPace.swift`; App `ConnectionsPage.swift`, `IllnessStatusView.swift`, `StopSignView.swift`, `TodayActionLine.swift`, `SinceYesterdayCard.swift`, `Train249Views.swift`).

* **Days away and the two steps (`RuleBook.wayBackStepDays`, `RuleBook.daysAway`).** Days away = the days from the first ill day (`wayBackStart`) to the day training starts again (for a fever: the symptom-free day plus the rest hours in days, the easy days and 1; for a cold: the symptom-free day plus 1). Half and all easy (`week1`, was "Week 1 back") and Three quarters (`week2`, was "Week 2 back") each last `min(21, max(7, (away + 1) / 2))` days when away is 7 or more, and do not exist when away is under 7. Then 7 days "Back on your plan", then the way back ends. The rest and the two easy days (or, for a cold, the cold step) are unchanged; a cold has weeks only when he was out 7 days or more.

| Days away | Half and all easy | Three quarters |
|---|---|---|
| under 7 | none | none |
| 7 to 14 | 7 | 7 |
| 15 or 16 | 8 | 8 |
| 17 or 18 | 9 | 9 |
| 19 or 20 | 10 | 10 |
| 27 or 28 | 14 | 14 |
| 41 or more | 21 | 21 |

  No silence after 3 weeks any more; the ladder always has a last day (`ReturnLadder.stairs` walks up to 800 days). A device on 2.48 keeps the old 7 + 7 until updated.
* **Second illness.** A new illness during a way back, or within 7 days after it ended, counts from the first ill day (`RBHealthTaps.wayBackFrom`) and is one entry in "Your ways back" (`ReturnLadder.history`). A step longer than 7 days gets a card for each 7 days (`RuleBook.ladderCardKey` adds the block of 7 days, `b<block>`, and the number of "Not well after all" taps, `n<taps>`, to the card's name, so each block and each tap lets the step offer its card again). `RuleBook.lightened` records how far the way-back cards he took have already brought each session (percent of the plan's own minutes), so a later card of the same way back (a longer step, a step down, the illness back) never cuts the same session twice.
* **Away 21 days or more (`longAwayWords`).** Shown for the whole way back, from the day he feels well, on rest, two easy days, Half and all easy, Three quarters and Back on your plan: "You were away N days. After so long, the later weeks of your plan may be too much. Stay on these steps until their last day, Sat 20 Jun. Before then, make a new plan from where you are now: Settings, Your plan, Make a new plan." Orange, with the exclamation circle.
* **Not well after all (`RuleBook.notWellChoices`, `RuleBook.notWell`, `ReturnLadder.notWellWords`).** A small button, "Not well after all" (`ReturnLadder.notWellButton`), on the illness status on Today (coral rest card and green band), shown only after "I feel well again" has been tapped (`symptomFreeSince` set). It asks "What is it?" and offers, per step:

| Step | Answers |
|---|---|
| Rest card (after I feel well again) | "The illness is back" ("The cold is back" for a cold); "I said it too early" |
| Two easy days, Half and all easy, Three quarters, Back on your plan | "The illness is back" ("The cold is back"); "Just not right yet", once a day |
| Cold step, ill, paused, no illness | none |

  "The illness is back": `symptomFreeSince` is cleared and today goes into `illBack`; he is ill again from today, the same illness (its first day stays), rest after a fever, easy and shorter with a cold, until he feels well again. The card says "You said today the illness is back. You are resting again. When it has gone, tap I feel well again. The 2 full days of rest start then." (cold: "You said today the cold is back. Easy and shorter sessions again. When it has gone, tap The cold is gone."). "I said it too early": `symptomFreeSince` is cleared; the card says "Taken back. You are resting. Tap I feel well again when you do." once. "Just not right yet": today goes into `stillNotRight` (once a day) and the step is 3 days (`stillNotRightDays`) more careful: two easy days: "Easy days go on until Mon 18 Mar. Then: Half and all easy."; Half and all easy: "Half and all easy lasts 3 days longer, until Mon 18 Mar. Then: Three quarters."; Three quarters: "3 days of half the minutes and all easy again, until Mon 18 Mar. Then Three quarters goes on until Mon 25 Mar."; Back on your plan: "3 days at three quarters of the minutes again, until Mon 18 Mar. Then back on your plan." Every tap is only ever more careful. The old "Still not right" button on the "I'm ill" page is removed. "The illness is back" on one device beats an older "I feel well again" from another (the later `illBack` mark wins). After "The illness is back", "I feel well again" cannot pick a day before it. Reminders come back when the way back ends (before: once ill, they stayed off for ever).
* **Ill close to the race (`ReturnLadder.raceNote`).** Card under the illness status when race day is today or within 10 days (`raceNoteDays`) and the step is paused, rest, cold, two easy days, Half and all easy, Three quarters or Back on your plan. Title: "Race day is today" / "Race day is tomorrow" / "Race day is in 8 days". Cases for the first line: Stop sign on: "The Stop sign is on. All training is paused until a doctor has seen you."; still ill (no symptom-free day): "You are still ill, so the last day of your way back is not known yet."; otherwise "Your way back ends on race day, Fri 22 Mar." / "Your way back ends on Fri 22 Mar, 3 days before race day." / "..., 3 days after race day." Then, from the step on race day: "On race day the steps still say: rest." / "...: easy only." / "...: about three quarters." Always the last line: "Whether you start is a decision for a doctor, never for this app." and the footer "Training app, not medical advice." It never says race and never says don't.
* **Easy lines (`EasyMeans.lines`).** On a session still to do, from today to the last day of an easy-only step (two easy days, cold, Half and all easy), never rest, done, missed or later than the step's end: "Easy = you can speak in full sentences the whole time." (swim: "Easy = calm breathing, and you could chat at every wall."; strength: "Easy = light weights. Stop each set while you could do several more.") and "Chest pain, a racing pulse or unusual breathlessness: stop, and tap Not well beside the title on Today." Identifier `session-easy-means`.
* **Week-jump card (`RuleBook.weekJump`, `WeekJump`).** Once per plan week (key `week|<n>`), at the first morning check. Compares this week's planned minutes (as the plan stands now) with the mean of the minutes DONE (logged sessions and counting extras) in the last three finished weeks; a week with nothing logged, and a week touched by an illness, a way back or a pause (`illnessWeek`), is left out; fewer than two usable weeks: no card. It fires when planned is more than 1.30 times the mean AND at least 45 minutes above. Offers this week's long bike and long run from today on, only where 80 % is shorter, at 80 %: "Long sessions at 80 %: Sat run 60 → 50 min, Sun bike 100 → 80 min" (one session: the ordinary shorten line). Why: "Why: this week is 6h 30m. Your last three weeks averaged 4h 10m." ("Your last two logged weeks averaged ..." with two). Other choices when there are two or more long sessions: only the long run, only the long ride. Silences: plan weeks 1 to 3; easy, race and wrap-up weeks and the taper; the easy stretch; any illness, resting, Stop sign or way back step; a card for this week already in the log; 14 days after "Keep my plan" (`coolDownDays`).
* **Something hurts, followed up (`HurtFollowUp`, `RuleBook.hurtsOn`).** Places that count: calf, Achilles, knee. On the tap the reply on the spot: "Noted: your knee." and "If an easy run is coming up, the app may offer rowing instead of that run. It asks about your knee again tomorrow morning." (other places: "Noted. Your plan stays as it is."; no place: "Good. Nothing is noted."). On each of the two mornings after, Today asks "Is your knee still sore?" ("Is it still sore?" when the place was not kept) with Yes and No; the second morning is asked only when yesterday's answer was not No. Answers on Today for the rest of the day: No: "Good. No more questions about it; your plan stays as it is."; Yes on the first morning: "Noted. The app asks once more tomorrow morning."; Yes on the second morning: "Noted. That was the last question. If it stays sore, that is one for a physio."; two Yes in a row: "Two days in a row: one for a physio." and "If a run is coming up this week, the app may offer a bike or row session instead." Two Yes in a row (the second today) bring one card, once in 7 days, offered on that day or on one of the two days after (`cardDays`): the next run of any kind in the coming 7 days (interval and long runs too; never a test, a race simulation or the race) becomes an easy spin of the same length; the other choice is a row. Why: "Why: your knee was still sore two mornings running. Two days in a row: one for a physio."
* **Old zones (`ZonesAge`).** On the Zones page and the zone sheet, one grey line when the test behind the zones is older than 12 weeks (84 days) or came before an illness of 14 days or more: "Your run zones are from a test 14 weeks ago. Go by feel on easy days; a new test is worth it." / "Your run zones are from a test before your illness. Go by feel on easy days; a new test is worth it once you are back on your plan." (the sports named are run, bike or swim as they apply; the zone sheet of a session names only that session's sport).
* **Action lines (`TodayActions`, `TodayActionLog`).** After his own tap Today and the session's page show one line for the rest of the day, per device, today only; at midnight every line goes; a newer action on the same session or card replaces the older one. Words: "Marked done: Tue run, 45m", "Moved Thu swim to Fri", "Swapped Thu swim with Fri run", "Changed your plan: <card line>", "Marked missed: Tue run", "Marked not done: Tue run", "You kept your plan", "You kept next week as planned"; then " · Undo" or, where no Undo exists, the instruction. Undo is offered only when it does exactly what the line says: Done: a one-tap Done, and the session still holds only what that tap wrote (same minutes, no distance, pulse or effort); Moved: still on the day it was moved to and still to do; Swapped: both on the swapped days and both still to do; Changed your plan: the card's change is still the one made today. Without Undo: Marked missed: "to change it, open the session and tap “Log it after all”"; Marked not done: "to mark it done again, open the session"; kept: "the card is closed; it is listed in Settings › Suggestions" (next week: "the card is closed"); Done when no longer undoable: "to take it back, open the session and tap “Not done after all”"; Moved or Swapped changed again: "changed again since, so there is nothing to undo here"; Changed your plan no longer undoable: "undo it in Settings › Changes to the plan". The old "Changed — Undo" line is replaced. Fixed: the undo of his own day change leaves no move counted in Progress.
* **Next lines (`TodayNext`).** Every status ends with one sentence starting "Next:": open card: "Next: the card closes tonight if you do not answer; your plan then stays as it is." (or "on Fri 4 Dec night"); changed plan: "Next: Undo stays here until midnight; after that you find it in Settings › Changes to the plan."; paused: "Next: paused since Mon 14 Dec, and it stays so until you tap “A doctor has seen me” on the Stop sign page."; earlier days: "Next: open each one and tap Done if you did it, Missed if not; left alone, the oldest leaves this list on <day>." (a session leaves after 7 days, `earlierDays`); week card behind: "Next: mark done anything you did; time you missed is gone, and a new week starts on <Monday>."; Sunday card: "Next: this card closes by itself on <Monday> at <time>; the sessions are in your plan either way."; Next week offers: "Next: nothing changes without your tap; these offers leave Today when <Monday> ends."
* **Week card (`WeekPace`).** The plan expects by now every session of the days before today, plus a session planned today only once it is done or marked missed; until then it is "planned today" (small line "1h planned today", only from 1 minute) and not owed. From tomorrow it counts like any past day. Rest days of an illness are never owed. Words: "1h less than planned" / "1h more than planned" (was "behind"/"ahead"); "Behind" now means time against the plan only (the week card and its Next: line). The Today list was "Behind you, not recorded" and is "Earlier days, not marked". Progress: "Which sport you do least", "X is done least: 60 % of its sessions.", "done of 5h planned so far", "not marked", "A past session with no mark counts as missed here. If you did it, open it and tap Done. If you did not, there is nothing to do: it is gone."
* **Stop sign (`TodayNext.beforePause`, `pauseButton`, `whilePaused`).** Opening the page changes nothing. It says: "Opening this page changes nothing.", "If one of these signs is yours, tap “Pause suggestions”: the app then makes no training suggestions and sends no reminders.", "The pause ends only when you tap “A doctor has seen me” on this page; a tap by mistake can be taken back the same day." The button "Pause suggestions" starts the pause (and puts away an open card). While paused: "Suggestions and reminders are paused since Mon 14 Dec." and "They start again when you tap “A doctor has seen me”."; same day also "Tapped by mistake? You can take it back today." with "I tapped this by mistake". A pause an older build started by opening the page is the same pause and ends the same way; the pause file keeps its format (`PauseShare`). Today's paused line is a button "Open".
* **Since yesterday (`SinceYesterday`, `SinceYesterdayKeeper`).** On the first opening of Today each day, per device, one card. Title "Since yesterday" ("Since Mon 14 Dec" when he last looked earlier), subtitle "What happened without a tap on this device.", button "Close". Sources, one line each, newest first, at most 6 then "and 3 more": ticks the app made (Garmin, Workout Companion, Magic Morning: "<head>: Tue run, 45m."); a card closed without answer ("A suggestion closed without your answer, so your plan stayed as it was: <headline>."); a step of the way back that ended or began by the calendar (not one begun by his own tap): "The way back: “Two easy days” ended and “Half and all easy” began on Mon 14 Dec.", "The way back is finished since ...; your plan runs as written."; a plan change that arrived from another device ("Your plan was changed on another device: <what>."; only changes this device did not hold, arrival kept 7 days); the Coach's Sunday check-in ("The Coach wrote your Sunday check-in; it is in Coach."). Nothing to list: no card.
* **Next week pair (`NextWeekPair`).** Sunday and Monday: one heading "Next week", the rules' card ("Next week, tuned") first, then the Coach's check-in card ("Read it in Coach"). If he applied the Coach's card the rules' offer is withdrawn with one grey line, "Withdrawn: you changed next week with the Coach." (if he undoes the Coach's change the rules' offer is judged again). If he took the rules' offer the Coach's card is judged again against the changed plan (`CoachChange.stillFits`): "You took “Next week, tuned”. This card was checked against the changed plan and still fits." and it can be applied; or "No longer fits: you changed next week with “Next week, tuned”." and it cannot.
* **Connections (`ConnectionState`, `ConnectionRows`, `ConnectionsPage`).** Settings › Connections (identifier `settings-connections`; page `connections-page`). One value per source (on or off, last good read, problem) gives the row's mark and words: green dot = read fine; orange exclamation circle (`exclamationmark.circle`, caution colour) = not read lately (older than `staleAfter`, 24 hours unless noted) or a passing hiccup, nothing to do; red dot = needs you, the line says what to do; "Off" in words, no mark = switched off, with where to switch it on. Lines: "Last read today 07:12" / "Last read Thu 10 Dec" ("Last written" for the calendar, "Last answered" for Claude), then one plain reason. Never read: "Not read yet. The app reads by itself." (a source with no clock, Reminders, is fine when on). Legend "The marks". Button "Read all again" (while reading "Reading…"); the page starts no network call by appearing. The Settings row: "All read fine" / "1 needs you" / "2 need you" / "N not read lately. Nothing to do."

| Source | Fine | Note (passes) | Needs you |
|---|---|---|---|
| Garmin | read within 24 h; stale: "Not read for over a day. The app reads again when you open Today." | "Garmin could not be reached. The app tries again by itself." / "Garmin did not answer. ..." | "Garmin did not accept your key. Type a new one in Settings › Garmin." / no key saved |
| Claude | answered | "This month’s 12 US dollars are used. Claude answers again next month." / last question not answered | "Anthropic no longer accepts your key." / "Your Anthropic account has no credit left. Add credit at Anthropic." / "Claude no longer answers this version of the app. Update the app." |
| iCloud | "Same on all devices," | on its way, waiting (see below) | iCloud full (at once) or a day of waiting |
| Apple Health | read | locked while the device is locked; did not answer; workouts not handed over | not allowed (iOS or Health app permission); errors that were hidden before now show here. On the Mac: "from your iPhone" row, "Sent by your iPhone" |
| Weather | read | "The forecast did not come. The app tries again by itself."; stale: "Not needed since then." | location not allowed |
| Gym sessions (Workout Companion) | read; stale after a week | no file yet / not readable just now | none |
| Notes (Magic Morning, Workout Companion) | read | not readable just now | none (off: apps not on this iPhone) |
| Dropbox | copy last saved | could not be saved / entries wait | none |
| Calendar | last written (never stale) | could not be written just now | not allowed |
| Reminders | on, no clock | none | notifications not allowed |

* **iCloud upload states (`CloudUpload`).** Before: "Same on all devices" showed as soon as a file was written into the iCloud folder on this device. Now iCloud is asked about each shared file (uploaded, uploading, error, newest version on this device). All sent and current: "Same on all devices". A newer file still coming down: "Fetching 2 changes from iCloud" (amber). Not sent, no reason: "Waiting to send 2 changes to iCloud", with since when (amber, red after 24 hours). Not sent and iCloud says over quota (Cocoa error 4355): "iCloud is full" (red at once). Not sent, offline (4356 or a URL error): waits until a day, then red with "Check Wi-Fi or mobile data on this iPhone." Other error: "iCloud is not taking changes" (red after a day). A plain folder (tests, pictures) has nothing to send and counts as uploaded.
* **Claude spend file (`ClaudeSpendDoc`).** `Sync/claude-spend.json` in the shared iCloud folder, format 1, one entry per device (its lasting id, month, dollars, answers, kind "iPhone", "iPad" or "Mac"). A device writes only its own entry. Join: per device, its own later entry from every copy (local, cloud and conflict copies), in any order, never one sum over another: within a month a device's total only grows, so the higher is the later; a later month replaces an earlier one; a month that has not begun (a wrong clock) never beats a real one. The month's spend is the sum of the entries of that month; offline a device adds its own spend to the others' totals as last known. The cap of 12 US dollars is checked against all devices plus what is on its way (`canSpend(reserved:)`). A file from a newer build is read, never written over. Settings › Claude: "This month: 4.20 of 12 US dollars, all devices" and "Of that: this iPhone 2.10, Mac 1.60, iPad 0.50." (this device first, then the others, largest first).
* **Garmin line (`ConnectionState.garminOldLine`).** On Today, under the morning numbers: only while Garmin is on, has been read before and the last good read is more than 24 hours old: "Garmin not read since Thursday. Tap to see why." (within 6.5 days the weekday; older: "Garmin not read since Thu 3 Dec. Tap to see why."). A tap opens Connections. Never when off or never read.
* **The word table (one word for one thing).** A session is "done", "to do" or "missed" (was Recorded, Logged, banked, kept, Still to do). A past session with no answer is "not marked" and counts as missed; he can still tap Done. "Ticked from Garmin ..." only for ticks the app made. Today heading "Earlier days, not marked". Changes: "Take it" / "Keep my plan" / "Undo" everywhere, also on Coach cards (was Apply / Cancel / Applied); the list is "Changes to the plan". Week card "1h less than planned" / "more than planned". Steps: "Two easy days", "Half and all easy", "Three quarters", "Back on your plan"; "felt well for 2 full days" (was symptom-free); "your plan’s rules" (was your guide); starred sessions are "main session ★" (was key session); "hard session" means intervals and the like (was quality session); "Resting pulse 52" (was Resting heart rate, Resting); the Coach week line is in hours ("6h 57m → 6h 40m"); Progress Load and Body Training load each say how they differ. "A missed session is gone for ever": the Coach chip "Should I make this one up?" is now "What does missing this one mean?", the Coach is told never to propose making up a missed session (`ClaudeCoach.missedIsGone`), and "no catching up" is "Gone for good." Glance: "the hard bike session"; "rest until you have felt well for 2 full days; then half the minutes and all easy, then three quarters". Progress part "Kept" is now "Done"; "Logged: Run" is "Done: Run". `Words249Tests` holds the banned words ("symptom-free", "quality session", "key session", "your guide", "week 1 back", "week 2 back", "catching up", "make this one up", "still to do", "under plan changes", "at half,", "row instead,") out of the main word files and the Coach card free of "Apply".
* **Reviewer fixes (second reviewer, six points).** Undo on "Marked done" only for the one-tap Done while the session still holds just that, so typed figures are never wiped; after "The illness is back", "I feel well again" cannot pick a day before it; "Since yesterday" subtitle "What happened without a tap on this device."; reminders come back after the way back ends; the Claude month meter is restored correctly after a wrong clock (a month that has not begun never hides a real one); "The illness is back" on one device beats an older "I feel well again" from another; "Not well after all" is a small button on the green band.
* **DEBUG switches (pictures and tests only).** `AMSWS_LADDER=rest|well|long|notright|relapse|1` (way-back states, `long` = away 24 days); `AMSWS_ILL_RACE=<days to go>`; `AMSWS_SUGGEST=jump`; `AMSWS_HURTS=reply`; `AMSWS_HURT_FOLLOW=ask|yes|twice|no`; `AMSWS_ZONES_OLD=1`; `AMSWS_ACTIONS=1` (four invented lines on Today); `AMSWS_SINCE=1`; `AMSWS_PAIR=1`; `AMSWS_CONNECTIONS_PAGE=1`; `AMSWS_CONNECTIONS=mixed`; `AMSWS_GARMIN_OLD=<hours>`; `AMSWS_CLOUD_UPLOAD=waiting|day|full|offline|fetching`; `AMSWS_CLAUDE_DEVICES=1`; `AMSWS_RESET` clears the action lines.
* **New test files.** `Ill249Tests` (rule table row by row, never less careful than 2.48, three weeks away, second illness, history, Not well after all on every step, no double cut, a card per 7 days, race note cases, a 2.48 file read by a 2.48 build); `Train249Tests` (easy means, week jump at 31 % and not 29 %, first opened later, silences, two Yes, easy spin, optional keys, old zones at 12 weeks plus a day and before a long illness); `See249Tests` (action words and Undo, one line per session, Next sentences, today's session not owed, old pause file, Since yesterday lines, six then the rest, way-back step lines, arrived changes, Sunday pair, undo of own day change, undo of Done never wipes figures, illness back beats older feel-well); `Conn249Tests` (every state of a row, Garmin line, iCloud truth, Claude spend join in both orders, cap over all devices, offline, new month, older build file, meeting rules, Settings lines); `Words249Tests` (banned words, done/less than planned, Take it, step names, week line, missed is gone).
* **Known limits.** The hurt follow-up (taps, places, answers) and the list of ways back are per device. The T2 card for a missed main session was removed in 2.49.1, and the missed-session notice lost Move to today in 2.49.3; nothing offers to make a missed session up. The action lines are per device. A device still on 2.48 shows the shorter old way back and its own Claude limit until updated.
* **Words in the app.** What's new "2.49 (131)". How this works: parts "Not well after all", "How long the way back lasts", "Ill close to the race", "The line that says what you just did", "Since yesterday", "Next week, on Sunday and Monday", "A big week after a quiet time", "Something hurts, asked again" and "Connections" are new; Today, A session's page, Suggestions and away, Stop sign, Your zones, Settings, Claude, The same plan on all your devices and Signs in this app are changed. Pictures of the new parts are not yet taken.
* **Current state, in short.** Everything else is as in 2.48.1 (130).

## New in 2.48 (129) — Not done after all, list of ways back, gentle note on Today, safer connections (14 Dec 2026)

* **Gentle note on Today.** On an easy-only step (two easy days, cold, week 1), the newest session of this way back rated effort 7 or more gives one line in the green band, with `exclamationmark.circle` in the caution colour: "Yesterday an easy session went hard (effort 8). Keep the next ones gentle: easy only on this step." ("Today" / "Yesterday" / the day.) Identifier `ill-hard-now`.
* **List of ways back.** `ReturnLadder.history`: every finished way back, newest first. With more than one, the Progress row reads "Your ways back · N" with "See all ›"; it opens the list "Your ways back" (Done, Escape), each line "Back on ..." / "Ill since ... · way back took N days", opening the figures (`WayBackFigures`). A way back cut short by the next illness is not listed. An illness tapped by mistake brings the earlier one back (the day it replaced it is kept). Identifiers `wayback-history`, `wayback-history-done`, `wayback-history-<illSince>`.
* **Not done after all.** On a done session, a red-outline button (`session-not-done`); alert "Take this session back to not done?": logged time, distance, effort and heart rate removed, note stays ("and note are removed" where the plan is an Excel file). Also for ticks made by Garmin, Workout Companion or Magic Morning; a taken-back mark keeps them from ticking it again, until the session is logged or marked missed again. A session not done or missed is left as it is.
* **Cold.** Today title "You have a cold · step 1 of N"; button "The cold is gone" (`ill-cold-gone`) asks "Since when have you felt well?".
* **Rest days skipped.** `ReturnLadder.restDays`: sessions on the rest days of the illness are not under "Behind you, not recorded" and not "behind" in This week; line `ill-rested-line`: "N sessions fell in your rest days. They are skipped, and gone for good." Rest card and folded row: "skipped while you rest".
* **Lighter or not.** `ReturnLadder.cardWords` replaces "A lighter time while you come back from the illness.": "The card that makes your plan lighter is on your iPhone. The plan here shows what you chose there." / "Your plan is not changed yet. A card to make these days lighter comes here on Today." / "Your plan is not changed yet. The card below makes these days lighter when you tap Take it." / "Your plan is made lighter for these days." / "You kept your plan as it was. Train easy anyway: easy pace and shorter."
* **Week cards** run to the end of the step: "Next N day(s) at half, all easy" (week 1), "... at three quarters, one quality session" (week 2).
* **Coach** (`CoachChange`): while ill or on any step of the way back, lengthen, set intensity and add session are refused: "nothing gets longer, harder or added while you are ill, paused or on the way back."
* **Fixed.** Coral rest card stays when ill for weeks; "Days away" no longer 0 when trained on the morning of falling ill; plan changes cannot be undone by a device with a late clock (marks always later than the one replaced); Garmin errors are not "no data", saved figures kept, a read left mid-way no longer blocks the next for 30 minutes; photo list, diary and Coach chat never overwritten when unreadable (kept as `name-unreadable-<date-time>`); failed weather read keeps today's forecast; Claude refusing the question itself shows "Claude no longer answers this version of the app. Update the app."; monthly cap counts questions on their way; "Log it" says why when it cannot log ("No length is known for this session. Open it and log it there.").
* **Words in the app.** What's new "2.48 (129)". How it works: When you are ill, A done session, Progress, Signs in this app extended; three wrong lines corrected (Coach sends notes and Garmin morning numbers; check-in when the app is opened, iPhone from Sunday 17:00, iPad/Mac from Monday 06:00; green tick = done, applied or chosen; tick clearing points to Not done after all).
* **Course.** `021-ill.js` teaches the note on Today, the list and Not done after all (not published).
* **Current state, in short.** Everything else is as in 2.47 (128).

## New in 2.47 (128) — "Your way back" row in Progress; gentle note when an easy session went hard (13 Dec 2026)

His picks of two ideas after 2.46.

* **Progress row.** After a way back after illness has ended, Progress shows a row "Your way back" (with the end date) that opens the same summary page (`wayback-summary`, Done `wayback-summary-done`; Escape on the Mac). Not shown while the way back is still running or if there was never an illness. The row therefore works after the one day of the note (`ill-back-note`). Identifier of the row: `progress-wayback`.
* **Gentle note.** On the summary page, if at least one session done on the easy-only steps (two easy days, cold, week 1 back) was rated effort 7 or more, one orange-ish caution line is added: "On Mon 2 Nov an easy session went hard (effort 7 or more). Next time, keep it gentle on the easy steps." For several days: "On N days an easy session went hard (effort 7 or more). Next time, keep it gentle on the easy steps." Caution colour, no red, no icon of alarm. Absent when all such sessions were rated 6 or less or carry no effort. Identifier `wayback-hard-note`.
* **Counting.** Only sessions with status done on the easy-only steps count, by the effort the athlete gave. Week 2 back and later, rest days and dropped sessions are ignored. One day with several hard sessions counts once.
* **Words in the app.** What's new has "2.47 (128)". How it works: part Progress gets the row line; part "When you are ill" gets the line for the gentle note; Signs in this app gets the orange line and the row. Invented example values only.
* **Course.** Chapter `021-ill.js` teaches the Progress row and the note (not published).
* **Current state, in short.** Everything else is as in 2.46 (127).

## New in 2.46 (127) — "See how it went" on the Back-on-your-plan note; step picture on the Today tab mark (13 Dec 2026)

His picks of two ideas after 2.45.

* **Tappable note.** The green "Back on your plan" note (`ill-back-note`, shown on Today for one day, the day after the last step) is now a button. It shows a small line "See how it went ›" under its text. A tap opens the page "Your way back" (`wayback-summary`) with Done (`wayback-summary-done`); on the Mac Escape is Cancel/Done.
* **The page.** Only figures, each with its name beside it: Ill since (day and date); Back on your plan (date); Days away from training (days from the first ill day until the first session done again); Easy sessions trained (sessions done on the easy-only steps: two easy days, cold, week 1); Sessions trained on the way back (all sessions done on the way back); Days the way back took.
* **Core.** `ReturnLadder.Summary` and `ReturnLadder.summary(health:settings:sessions:today:) -> Summary?`; returns nil unless today is the note day (same condition as `finished`). Counts only sessions with status done that count (not rest, not dropped).
* **Today tab mark.** The small green mark (iPhone tab bar; the Today row on iPad/Mac) used to read "2/5" during the way back; now it shows the current step's white picture on the green: icon-walk (two easy days), icon-breathing (cold), icon-run (week 1), icon-progress (week 2), icon-plan (back). The coral "Rest" word mark while resting is unchanged. The spoken label is unchanged: "Back from illness, step 2 of 5".
* **DEBUG.** `AMSWS_LADDER=done` shows the note with invented figures; `AMSWS_LADDER_SUMMARY=1` opens the page.
* **Identifiers.** `ill-back-note` (now a button), `wayback-summary`, `wayback-summary-done`.
* **Words in the app.** What's new has "2.46 (127)". How it works, part "When you are ill": the tab mark line names the step picture; new lines for See how it went and the page. Signs in this app: the green 2/5 line becomes the step picture; new line "See how it went ›".
* **Course.** Chapter `021-ill.js` teaches the tappable note, the page and the new mark (not published).
* **Current state, in short.** Everything else is as in 2.45 (126).

## New in 2.45 (126) — step picture on the illness card and band; "Back on your plan" note (13 Dec 2026)

His picks of two ideas after 2.44.1.

* **Step picture.** The coral "Resting after illness" card and the green "Back from illness · step k of n" band each carry the current step's hand-drawn picture at the left (`ill-step-icon`). Same pictures as on The way back list (`ReturnLadderCard.icon(_:)`): rest/paused = icon-rest (moon), easyDays = icon-walk, cold = icon-breathing, week1 = icon-run, week2 = icon-progress (rising bars), back/outLong = icon-plan. `ReturnLadder.Status` gains `step` (the current step) to choose it.
* **Back on your plan note.** Core: `ReturnLadder.finished(health:settings:today:) -> Bool` is true only on the day after the last step, when yesterday's step was one of rest, easyDays, cold, week1, week2 or back; false on every other day. On that one day the green band turns into a small green note (`ill-back-note`): the plan picture (icon-plan), the bold words "Back on your plan" and the line "Your way back after illness is done. Train as your plan says." No button; it goes away by itself the next day (finished is false then). It is a word note, no emoji. The Today tab carries no mark that day (`IllnessTabMark` shows only while resting or on a step).
* **Identifiers.** `ill-step-icon` (the picture on the card and band), `ill-back-note` (the note).
* **DEBUG.** `AMSWS_LADDER=done` shows the note.
* **Words in the app.** What's new has "2.45 (126)". How it works, part "When you are ill": two new lines (step picture; one-day note). Signs in this app: two new lines (step picture on card and band; green Back on your plan note).
* **Course.** Chapter `021-ill.js` teaches both.

## New in 2.44.1 (125) — I feel well again shows at once; Today row mark; guide part (13 Dec 2026)

His report: "I pressed I feel well again, but I couldn't see any change" — the tap stored `symptomFreeSince`, but the rest step lasts until 2 full symptom-free days, so the card stayed identical.

* **Core:** `ReturnLadder.Status` gains `wellSince` and `backOn` (the next stair's `from`, only when `wellSince` is set — unknown dates are filled with a pretend "today" inside `stairs`, never shown). `status(_:illSince:today:wellSince:)`. `ReturnLadder.wellWords(_:today:)`: "You feel well since today|yesterday|Sat 12 Dec. Easy training starts again tomorrow|Wed 16 Dec." (or "Rest 2 full days more before the next step." when the next day is not known). Test `WellAgain2441Tests` (ill 1 Nov, well 7 Nov → Tue 10 Nov).
* **App:** resting card shows the green tick line `ill-well-line` instead of the "next step starts…" line once `wellSince` is set; the button reads "Change since when" (pale coral, illInk) instead of "I feel well again" (full coral); same dialog.
* **iPad/Mac:** `IllnessTabMark` beside "Today" in the side list (`WideRoot.rowButton`).
* **Guide:** new part `ill` "When you are ill" (picture guide-ill-day/night, marks 1 card, 2 button, 3 step bars, 4 on hold); the three illness lines moved there from "Today, further down".
* **The way back rows:** `ReturnLadderCard.icon(_:)` — rest/paused → icon-rest, easyDays → icon-walk, cold → icon-breathing, week1 → icon-run, week2 → icon-progress, back/outLong → icon-plan; 18 pt before the title, Theme.today (onGreen on the current row); number circle unchanged.
* DEBUG: `AMSWS_LADDER=well` (ill 6 days ago, well since today).

## New in 2.44 (124) — illness status on Today (13 Dec 2026)

His asks: "how could I see in the main app that I'm getting back from an illness?" and "if I'm sick, I don't need the rest of the screen that much". His yes to the picture of two Today screens.

* **Core:** `ReturnLadder.Status` + `ReturnLadder.status(_:illSince:today:)` — resting (step is rest: title "Resting after illness", line "Day N · step k of n") or back (title "Back from illness · step k of n", line "<step title> · day d of D" when the step has known dates and lasts more than a day); `easyOnly` for easy days, cold and week 1; `lighter` for easy days to week 2. Test `IllStatus244Tests`.
* **App:** `IllnessStatusView.swift`. `IllnessNow.status(keeper)` uses the same rule as The way back on Today (ladder line shown, or step back). `IllnessStatusArea` at the top of Today under the header: coral card (`ill-status-card`, Theme.ill / illInk / illSurface, rest mark "icon-rest", "No training today.", "I feel well again" `ill-well-again` → confirmation dialog Today / Yesterday / 2 days ago, never before the ill day → `keeper.symptomFree(since:)`; step bar + "Show the steps back" `ill-steps-toggle`) or green band (`ill-status-band`, tap = Show steps). Open → `ReturnLadderCard(onToday: true)` under it; its old place under the sessions is gone, as is its "Felt well again?" hint.
* **While resting:** WeekCard, today's session cards (folded under "Planned today, on hold · N sessions", `ill-on-hold`, Show/Hide), Behind you, Week so far and Tomorrow are hidden; one line "The week and tomorrow are hidden while you rest." The morning question, suggestion area, Extra workout and the rest stay.
* **Steps 2-4:** `EasyOnlyTag` (`easy-only-tag`) on today's session cards when easyOnly; line `ill-lighter-line` above This week when lighter.
* **Tab:** `IllnessTabMark` on the Today tab (`ill-tab-mark`): coral "Rest" or green "k/n". On the iPad/Mac side row since 2.44.1.
* **LadderLine** (grey) hidden while a return runs; still shown for a pause.
* DEBUG: `AMSWS_LADDER=rest` (still ill, day 7) or any other value (step 2).

## New in 2.43 (123) — the way back, readable; Take it solid (11 Dec 2026)

- **The way back card.** Thin green rim; first line in plain words with step X of N; a bold line for what it means for today (rest, later steps, back); numbered straight list with dates on the right; done = green circle with tick, now = filled green row, to come = number in a green ring; plain words per step. While resting: a small "Felt well again?" line. Words in `ReturnLadder.plain`, `.intro`, `.todayLine`; test `WayBack243Tests`. See D.3, the way back (pick 43).
- **Suggestion card.** "Take it" is solid blue (`Theme.plan`, white text); "Keep my plan" stays outlined.
- **Words in the app.** What's new has "2.43 (123)". How this works: Today, Suggestions and Signs in this app updated.

## New in 2.42 (122) — the Coach chat on every device, the Sunday check-in, Ask the Coach from a session (10 Dec 2026)

### A. The Coach chat on every device
- **File.** `coach.json`, beside `diary.json` in the iCloud Sync folder. `format` 1. Fields: `format`, `messages`, `clearedBefore`, `seenCheckins`, `checkinOff`, `checkinOffAt`. A message that cannot be read is passed over, never the whole file.
- **Older apps.** 2.41 and before never read `coach.json` and keep their own chat on the device.
- **Newer file.** A file with a `format` above 1 is never written over. The app says "Update Triathlon on this device." and keeps its own chat on that device meanwhile.
- **Merge rules** (`CoachDoc`, same result whichever way round): messages are joined by message id (union). The same id on two sides: the copy whose card is further along wins (open < cancelled < applied < undone: a card only moves forward, so a late Cancel from a device that had not seen the Apply never hides a change the plan has); the same state → the later mark (`changedAt`, else `at`), then the longer text. Every time is kept in whole milliseconds, so a copy read back equals the one written (no rewrite at every meeting). Sorted by time, the newest 60 kept. `clearedBefore`: the later date. `seenCheckins`: union. `checkinOff`: the newer setting (`checkinOffAt`). A file of a newer format is never written over ("Update Triathlon on this device").
- **First start of 2.42 on a device.** The chat that device kept alone (2.38 to 2.41) joins the shared chat once. The old copy stays on the device as a backup and is not read again.
- **New chat.** Sets `clearedBefore` to now. Nothing is deleted; every message before that moment is hidden on every device, so none returns from another device. The Coach still learns from his last 12 card answers after New chat (they are read from the messages, hidden or not).
- **Card state on every device.** Applied, cancelled and undone are written into the card with `changedAt`, and the step further along wins (see Merge rules). A card applied on another device says "Applied on your Mac" (or iPhone, iPad); on its own device "Applied to your plan".
- **Undo readiness** (`ready`, `notArrived`, `undoneElsewhere`, `changedAgain`). `ready`: Undo shows. `notArrived`: the changed plan has not reached this device yet; the card says "Undo shows here once the changed plan has reached this iPhone." (or Mac, iPad). `undoneElsewhere`: it was undone under Plan changes; "Already undone under Plan changes." `changedAgain`: the same sessions changed again since; "Changed again since — undo it under Plan changes."
- **Waiting line.** "The Coach is thinking…" shows only on the device that asked. While a check-in is written: "The Coach is writing your Sunday check-in…" on that device.

### B. The Sunday check-in
- **Window.** The same as "Your week with Claude": Sunday 17:00 until Monday night.
- **Message.** One message per week, kind `checkin`, headed "SUNDAY CHECK-IN" with the Coach mark: what went well, what to watch, what next week should focus on, in at most 120 words, and at most one change card.
- **Id.** From the week: `C4EC1000-0000-4000-8000-0000yyyymmdd` (the week's Monday as digits). Two devices that both write it before they meet produce the same id, so the join keeps one.
- **Who writes when.** The iPhone from Sunday 17:00. An iPad or Mac waits until Monday 06:00 and normally just shows the iPhone's message. Never after Monday. A device without iCloud has nobody to wait for and may write at once.
- **Tries.** 3 per week per device when no answer came (network, a hiccup).
- **Skip reasons** (`Skip`): switch off, Claude off (both say nothing); no plan on this device yet ("No Sunday check-in this week: the plan is not on this device yet."); monthly limit reached ("No Sunday check-in this week: this month's Claude limit is reached.") shown on Today's week card.
- **Next week only.** The card may name only sessions from next Monday to the Sunday after. Otherwise the card is marked "Not allowed: the Sunday check-in only changes next week."
- **Lighter only.** If he answered Unwell this morning, or his notes of the last three days hold pain or illness words (the same words as the doctor line), the card may only drop, shorten, make easier or add a rest day; longer, harder and new sessions are refused ("while you are unwell or sore, the check-in only makes next week lighter."). Claude is told to say that pain or illness is a question for a doctor, and the doctor line is added.
- **Race or taper week.** If next week is a taper, race or wrap-up week, words only, no card.
- **Stand-in question.** The chat is sent on with the stand-in "Sunday check-in, please: look back at my week and tell me what next week should focus on." in his place, so later answers know the check-in.
- **Dot.** A small filled dot in the Coach colour (indigo) on the Coach tab (iPhone) or the Coach row (iPad, Mac) while a check-in is unread (`unreadCheckin`). Opening the Coach adds the id to `seenCheckins`, which clears the dot on all devices. VoiceOver: "New Sunday check-in".
- **Today.** "Your week with Claude" has a button "Open in Coach", or "Open your Sunday check-in in Coach" once written, with the dot while unread.
- **Settings › Claude.** Switch "Sunday check-in", on by default, the same on all devices (`checkinOff`). Disabled without a key. Each check-in costs like any Coach answer and counts toward the 12 US dollars a month.

### C. Ask the Coach from a session
- **Button.** "Ask the Coach" on each session page, indigo, with the Coach's walking mark, while Claude is on. It opens the Coach (tab on iPhone, side row on iPad and Mac).
- **Strip.** "About Run · Tue 8 Dec" with "Clear". Clear puts the strip away.
- **Chips by state** (`CoachAsk`). Open: "How should I do this one?", "Make it lighter", "Move it to another day". Done: "How did this go?". Missed or past: "Should I make this one up?" with the line "Words only: this session can no longer be changed."
- **What Claude is told.** Before his words: "[He is asking about session KEY (Tue 2026-12-08, run, 50 min planned, zone Z2; done: Duration 45:10, Effort 6 / 10).]" on its own line, then his words. The key, day, sport, planned minutes and zone; for a done session up to six logged figures; "missed" or "in the past, not logged" for those. Never the title or his notes. For a session that cannot change: "Words only: this session can no longer be changed, so give no change card."
- **In the chat.** His question shows "About Run · Tue 8 Dec" above it.

### D. Words, tests, course
- **Words in the app.** What's new has "2.42 (122)". How this works: Coach, A change from the Coach, A session's page, Today further down, Claude; Signs in this app has one new line: "Small indigo dot on Coach: a Sunday check-in you have not read yet."
- **Course.** The Coach chapter (`071-coa.js`) teaches the chat on every device, the Sunday check-in with its dot, Open in Coach and the switch, and Ask the Coach.
- **Current state, in short.** Everything else is as in 2.41 (121).


## 2.50.1 (139) — Today tighter (16 Dec 2026)

* **Done in the card.** `TodayDoneButton250(inCard: true)` sits in the session card's bottom-right corner (padding 12, height 34, sides 14) when the card has no photos and the button shows (`TodayDoneButton250.shows`: canLog, state todo, not rest, not waiting, planned > 0); the card keeps `cornerRoom` 140; at accessibility text sizes the button stays under the card so the pills never run under it. With photos the button stays under the card (2.50 layout). Identifier unchanged: `today-done-<day>-<sport>`.
* **Not well on the title row.** `IllnessStatusArea` now draws the page's title row (`title` closure from `TodayView.header`) and puts `ill-not-well` (height 30, fixed size, layout priority 1) at its right while a way back runs (not resting, choices not empty). The row under the band is gone; `ill-not-well-line` stays under the band.
* **+ Extra workout in the week card.** `WeekCard(extraButton:)` shows `today-add-extra` at the right of the title row (after Key). With no week card (empty plan or resting) it keeps its own row above where the card would be. This replaces item 8 of the Today list (2.19 placement: still directly at the week).
* **Extra words.** Under Show sports: "+<time> in extra workouts, outside the plan" (`week-extra-words`, amber).
* **Gap fix.** `SuggestionArea` counts the ladder line only when `LadderLine` draws it (ladderStatus set and no illness status); otherwise the empty branch (height 0, top −14) is used, so no empty VStack takes two row gaps.


## 2.51 (140) — morning strip, Tomorrow line, Next: from 30 minutes (16 Dec 2026)

* **Morning strip.** `MorningLine(weather:mapping:)` takes today's first outdoor session (not while resting) and draws `TodayWeatherLine(inStrip: true)` as its first rows (no top gap, no room when empty); the per-session weather line under each session card is gone. Then the Health line or `GarminMorningRow` (`alone` only without weather). Garmin names: HRV · Sleep · Pulse · Battery (before: Resting pulse, Body Battery). `morning-dot` (dot + caption) only when the numbers are not from this morning; a tap on `morning-garmin` opens the full numbers as before.
* **Tomorrow line.** `TomorrowLine251`: one row on `Theme.tomorrow`, radius 14, padding 14/12: "Tomorrow" (subheadline bold) + `TomorrowWords251.summary` ("Strength 30m · Run 45m"; no training → the rest row's title, else "Rest day") + chevron; identifier `tomorrow-line`; folded by default, `@AppStorage today251.tomorrowOpen`; unfolded it shows the session cards (identifiers unchanged) or the rest card. DEBUG `AMSWS_TOMORROW_OPEN=1`. The TOMORROW tab is gone.
* **Next: line.** `WeekPace.showsNextLine` = 30 minutes (1800 s) or more behind (`nextLineFrom`); before `isBehind` (5 minutes), which still decides the week line's words. `TodayNext.weekBehind`: "Next: mark done what you did; missed time is gone, and a new week starts on <Mon 21 Sep>."
* Tests: `Today251Tests` (data), `Today250UITests.testTomorrowIsOneLineThatUnfolds` (screen).


## 2.51.1 (141) — small fixes (16 Dec 2026)

* **Gap under the session card.** `TodayActionsArea` draws NO view when there are no lines (before: `Color.clear.frame(height: 0).padding(.top, -14)`, which still took two of the page's 14-point gaps — about 28 points of nothing between the session card and the morning strip). In DEBUG the old empty row is kept only while `AMSWS_ACTIONS` is set, for its sample lines. Measured on the guide picture (iPhone 17e): card → strip 30 pt before, 16 pt now. The same empty-row trick is still used in `SinceYesterdayCard`, `NextWeekPairArea`, `Train249Views`, `SuggestionCard` and `MorningLine`'s empty branch; inside `TodayNotes250` and when the morning strip is empty these may also cost a gap.
* **Paths in words.** Every line that names a place in Settings uses `›` and the place as it is since 2.50: `Settings › Connections › Claude` (`SwimCheck.notOn`, `ClaudeTrouble` card and rest lines, the plan maker's Claude-off line, the week review's kept line), `Settings › Your plan is safe › Safety copies` (plan maker's switch page), `Settings › Your plan` (Today with no plan, Waiting for plan, the guide), `Settings › Photos`, `Settings › Sleep need, under Your zones` (Body's sleep note). Apple's own Settings app paths keep `→`.
* **More, then Change.** Empty Changes to the plan: "No changes yet. Open a session, tap More, then Change."; empty Favourite sessions: "No favourites yet. Open a session, tap More, then Save as favourite."
* **The week's Key.** Its amber line: "Show sports unfolds the card; an amber line like “+31m in extra workouts, outside the plan” is the time of the extra workouts you added this week that count as training."
* **Your plan needs a look.** See the table above: the line gives the reason and what to do, never the title again. Data test: `PlanSafe250Tests` (the line never contains the title).
* **Remove, not Delete.** Plan maker: "Remove draft" (`pm-delete`), dialog "Remove this draft?" with "Remove draft". Photo viewer: "Remove", dialog "Remove this photo? It is the only copy." with "Remove". Settings › Photos: "Remove all" (`photos-delete-all`), dialog "Remove every photo? They are the only copies." with "Remove all N". Identifiers unchanged.
* **Taken out (unused).** `ClaudeSettingsEntry`, `GarminSettingsEntry` (the rows before Connections), `GearItem.countWords`.
* **Guide.** Pictures `today` and `ill` retaken (iPhone 17e, day and night); `today` circles 3–5 up 14 pt (218, 292, 354). The pictures cut further down Today (`todaydown`, `suggest`, `sinceyesterday`, `bigweek`, `sore`, `nextweek`) were left as they were: their cut-outs show none of the changed words, and their `AMSWS_TODAY_OFFSET` values no longer match the 2.51 page (re-tune them when those parts change).



## 2.52 (142) — Training tile on AMS Walk Through's Board; today note through iCloud Keychain (21 Dec 2026)

### The Walk Through file `training.json`
* **Where.** Walk Through's iCloud container `iCloud.com.schabbauer.AMSWalkThrough`, file `Documents/Glance/training.json` (contract: Walk Through's `GlanceFile`, Walk Through 0.6). The container is in both `com.apple.developer.icloud-container-identifiers` and `com.apple.developer.ubiquity-container-identifiers` (project.yml and `AMSWorkoutSync.entitlements`), beside the app's own.
* **Who writes.** `App/Sources/WalkGlanceWriter.swift`, called from `TodayNotePublisher.publish` (so: on appearing, on coming to the front, one second after any plan change, at midnight and the five-minute day check) and one second after a change in `Diary` or `Neighbours` (a feel answer). iPhone and iPad only — never on the Mac (`isiOSAppOnMac`). Written off the main thread, the folder made when missing, atomically, and only when the content changed (`WalkGlanceMaker.sameContent`, everything but `updated`; remembered only after a successful write, so a failure or a missing container is tried again next time). No container (iCloud off, entitlement not yet assigned) → nothing written, one `notice` in the log (`walk-glance`).
* **Content.** Pure in Core: `WalkGlanceMaker.make(note:minutesByDay:feelWaits:)` from the today note (`TodayNote`) and `WalkGlanceMaker.minutesByDay(plan, mapping, extras:from:to:)`. Sorted keys, no emoji, no health numbers.

| Field | Meaning | Example |
|---|---|---|
| `tile` | always `training` | `training` |
| `figure` | the first session of today still to do, as `<sport> <length>` (sport alone without a length); with none to do, the first session of today; `Rest day` when today holds only rest; `Free day` when the plan has nothing today | `Run 35 min` |
| `line` | to do: `Then <sport> <length>` when a second one waits, else the session's title (cut at 30 letters with …) when it is more than the sport's name, else the week words; all done: `Done · 38 min` (minutes trained today) or `Done`; a missed one left: `Missed`; rest or free day: `Tomorrow: Bike, 1 h` or `Nothing planned tomorrow` | `Easy run, zone 2` |
| `week` | minutes trained on each of the last 7 days, oldest first, today last: done sessions (the watch's time where known, else the planned time) plus extra workouts with minutes (also those still being written) | `[0,30,0,0,0,45,38]` |
| `doneToday` | every non-rest session of today is done; a rest day or free day counts as done | `false` |
| `needsYou` | today's How do you feel? has no answer and no answer of another app is waiting to be taken over | `true` |
| `change`, `trend` | minutes trained today minus yesterday: `+8 min` / `−7 min` / `±0 min`, trend `up` / `down` / `flat`; left out until today has trained minutes (so a morning never reads as a drop) | `−7 min`, `down` |
| `details` | up to 5: `Today: <sport> <length>, to do/done/missed` (first two sessions; `Today: Rest day` without one), `Tomorrow: <line>` or `Tomorrow: nothing planned`, `This week: 40 min done of 3 h 35 min planned`, and `How do you feel? Not answered yet` while it waits | |
| `updated` | moment of writing, ISO 8601 | `2026-12-21T07:15:00Z` |
| `day` | the local day the figures are for (`yyyy-MM-dd`) | `2026-12-21` |

* Test: `WalkGlance252Tests` (data; to do, done and rest day; seven days oldest first; change left out; same content).

### The today note also through iCloud Keychain
* `TodayNoteKeychain.write` now writes two copies: the device-only one as before (service `ams.training.today`, account `v1`, group `D24ENP83QQ.com.schabbauer.AMSWorkoutSync`, after first unlock), and — on iPhone and iPad only, never from the Mac (it runs hidden all day and could carry an older note) — a second one with `kSecAttrSynchronizable` true in the data-protection keychain (same service, account and group, after first unlock), so PARAGON on a device where this app did not run today still finds today's note. PARAGON 408 reads both and takes the newest `written`. Needs iCloud Keychain on. A query without `kSecAttrSynchronizable` touches only the device-only copy, so the two never overwrite each other.

### Settings and guide
* Settings › Your two neighbour apps › Today's session is shared: the line adds "AMS Walk Through's Board gets today's session, your minutes of the last seven days and whether How do you feel? waits."
* How this works › Your two neighbour apps: one new line about Walk Through's Board. No new marks or colours (Signs unchanged).


## New in 2.53 (143) — the watch marks by itself, coming back after a break, five tabs with Week, Month and Year, honest figures, Phases and Race result (24 Dec 2026)

Where this section and an older one differ, this one wins. All examples are invented. Data tests are in `Core/Tests/WorkoutCoreTests` (files and classes ending in 253). The guide inside the app (How this works, Signs in this app) is not brought up to date in this version apart from its lines about the Coach and Not well; the rest follows after 31 December 2026.

### Coming back after a break, illness

#### A1 — a named break
- Rule: `Core/…/Breaks253.swift` (first commit `ac74b24`). Kept in the device notes (`SuggestionKeep.breaks`) and shared in `pause.json` (`PauseShare.breaks`, joined item by item; format number stays 1; a 2.52 device that writes the file without them cannot take them away — the next 2.53 device writes them back).
- "Not well › I am ill" starts one by itself (the illness taps are read as a break "Ill · 2–23 Dec"; still running: "Ill · since 2 Dec").
- For the PAST, on the Welcome back card: "You did not train from 17 to 23 Dec. What was it?" with four equal buttons "Ill" · "Travel" · "Other" · "Not now". A kind opens the sheet "A break": the same question as heading, a three-way picker (Ill · Travel · Other), "From" (date), "Still running" (switch), "To" (date), footer "The days of a break are named, not counted. Nothing in them is owed.", Cancel and Save (Escape = Cancel).
- Change or remove one he entered: on the page "Breaks", or on "While you were away". "Change" opens the sheet "Change the break" with that break's own dates and "Remove this break"; "Remove" asks "Remove this break? Its days are counted again." › "Remove" / "Cancel". Both are off while the app's notes cannot be read.
- **Page "Breaks"** (`BreaksPage253`; opened from a row on Progress: "Breaks" · "None entered" / "1 entered" / "3 entered" · "See and change"; the row shows when the plan lives in the app or any break is known): "Breaks you entered" (each with "Change" and "Remove"; "You have entered no break."; "The days of a break are named, not counted. Nothing in them is owed."), then, when there are any, "From Not well" ("These follow what you answered under Not well, the button beside the title on Today.", not changeable here); button "Done".
- **A running entered break ends by itself** (`Breaks253.settled`): an entered, not removed break of any kind with no end ends the day before the first done day after its first day and up to today (`BackPlan253.doneDays`, see A2). The break keeps two marks, `endedBy` (the day of the session that ended it) and `auto` (how often the app rewrote this version), written to the shared note only when set. The app's end never changes the moment you saved the break, so your own Change or Remove, before or after it, always wins on every device, also with a slow clock. An earlier session that turns up moves the end earlier. Undo or "Not done after all" of the very session that ended it lets the break run again (or end before your next session): only on a device that has heard from iCloud, and only within 7 days of that session. A break you ended or changed by hand is never touched.
- **What it says:** on the Welcome back card (`break-ended-line`, button "Change" `break-ended-change`, which opens Breaks): "Your break ended on Tue 11 Feb, the day before your first session.", shown the day the app saw it and the day after, on every device, then never again (kept as `breakend|<id>|<day>` in the shared notes). Under the break on Breaks (`back-break-ended-by`): "It ended by itself: you trained on Wed 12 Feb. Change it if that is not right." On the break sheet under "Still running", when a counted session already lies after the first day (`break-running-ends`): "You trained on Wed 12 Feb, so this break ends on Tue 11 Feb, the day before."
- **The list** (`Breaks253.list`): the illness running now comes first and keeps its id `ill|<first ill day>`, then the entered breaks, then past illnesses whose id is not yet there. A past illness with no well day ends the day before the next illness began.
- **The same on every device:** past illnesses are joined into the shared breaks (`Breaks253.records` / `missing`: when an illness is put aside, when `pause.json` is read from iCloud, and once when the way back is first looked at); a record only grows, and one he removed is not added again.
- **Still on their way:** while the notes cannot be read, or iCloud is in use and has not been met since start, one line stands on Progress (`progress-breaks-pending`) and on Breaks (`breaks-pending`): "Breaks from your other devices may still be on their way. These figures can change." or "The app's notes cannot be read here, so breaks are not counted on this page."
- The pages read the list through `BreaksNow.list`, `BreaksNow.days` and `BreaksNow.label(on:)` (`App/Sources/Breaks253Store.swift`). It is joined to Progress and the wide Plan page (`ProgressBreaks.list`), the Week, Month and Year views (`BreakDays253`, set at start-up; the word is "Ill", "Away" or "Break" when every break is of that kind, "Break" when kinds are mixed, "Ill" when there is none), the phase line and the Sunday recap (`SeasonNow253`: a running Travel break reads "away", Other "on a break").
- Before: no break existed anywhere; an illness was only a state on one device's list of ways back.

#### A1b — ill since / well since (fault)
- Illness page: new row "Since when?" with a date picker (today back to 60 days), above "Fever, or chest / body aches?". Before: an illness always began on the day of the tap.
- "I tapped this by mistake" still works on the day of the tap when the first ill day is earlier.
- "Well since" can no longer be a day he answered "Not well" in the morning, nor a day before the last such day (date picker and the three choices Today / Yesterday / 2 days ago). When he answered Not well today: "You answered Not well this morning. Say you feel well tomorrow, or change this morning's answer first." and Save is off.

#### A2 — Welcome back card (iPhone, iPad, Mac — wherever the plan lives in the app)
- Shows after 4 or more days with nothing recorded (a session logged or an extra that counts), and for 7 days from the first session back. Never when nothing was ever recorded, and never when the plan had no session in those days.
- **What counts as done** here, for the lighter days and for the steps (`BackPlan253.doneDays`): a done run, ride, swim, strength, brick or race session, or an extra he entered himself as training. Mobility, stretch, yoga and breathing ticks and walks or hikes the watch saw do not count (the load rules still count the walks).
- Words: "Welcome back. Last session: Wed 16 Dec. Today is day 1." · on the day of the first session back: "Day 1 done. First session in 8 days." · later: "Day 3 back. Your first session in 8 days was on Thu 24 Dec."
- Under it, as they apply: "The app has made the coming days lighter. One Undo takes it back." · "The lighter days follow when iCloud and your watch have caught up." with the full-colour button "Make the days lighter now" (when the last look at Garmin had no answer the line reads "Garmin did not answer. The app cannot yet see what you trained while away.") · the question about the days away (A1) · the full-colour button "See the lighter days" (or "While you were away" when nothing was made lighter).
- Week line while the card shows, and on the way-back steps: "From today: 6 sessions · 4h 03m" (open sessions from today to Sunday and their planned time; "From today: nothing more planned this week" when there are none). The line "… less than planned" and the "what next" line under it are then not shown. Before: "1h 10m of 6h 30m · 3h 30m less than planned".

#### A2b — "While you were away" (sheet; two columns side by side on a wide window, one column on the iPhone)
- Left, "WHAT PASSED": "7 days with nothing recorded, 17–23 Dec." · the break's label if named · "14 sessions passed while you were away. Nothing to do." · "They are gone, not owed. Nothing to make up." · "Look at them" · the last three breaks he entered, each as he entered it, with "Change" and "Remove" (illness breaks from Not well are on the page "Breaks").
- Right, "THE LIGHTER DAYS": by day ("Thu 24 Dec"), one line per session: "Steady run   50 min → 25 min, easy", "Strength A   35 min → rest"; "1 session you changed yourself stays as it is."; button "Undo" (takes back only the changes on sessions of today and later, days that have passed stay as they are; asks "Take the lighter days back? Your plan reads as before." › "Take them back" / "Cancel"); after it "You took the lighter days back. Your plan is as it was." or "The lighter days are taken back. 1 session you changed since stays as it is."
- While nothing is made yet, the empty state carries the same waiting line, also "Garmin did not answer. …".
- Done closes (Escape on the Mac).

#### A3 — one line with a button
- The cards "Earlier days, not marked" on Today are gone (were up to 14 cards, each asking for a mark; with the line "earlier-next").
- Now one quiet line: "14 sessions passed while you were away. Nothing to do." (when he was away) or "3 sessions passed without a mark. Nothing to do." (last 7 days otherwise), with the button "Look at them", which opens Sessions on its Missed list (on the wide layout: Plan on List, Missed). Sessions › Missed already lists past sessions without a mark by itself.

#### A4 — the lighter days, by itself, with Undo
- Engine `Core/…/BackPlan253.swift`, written through the plan's own change list (`SuggestionApply.take`), saved by `Store.changeByTheApp`, on whichever device sees it first (iPhone, iPad or Mac).
- After days away (no illness tapped), scaled: 4–6 days away → 7 days: two easy days at half length, then easy; 7 or more → as many days as he was away, 14 at most: the first half at half length, all easy, main sessions and bricks rest; the second half at three quarters with one hard session. One session a day for the first 2 to 4 days (the shortest stays, strength last). Every test in those days rests.
- **Days away come first on a way back** (`BackPlan253.due`): on the steps two easy days, week 1 and week 2, when the days-away set has something to change and was neither made nor answered, it is made first; the step's own set follows and touches only sessions not yet made lighter. In it no day is treated less carefully than its step: week 1 = half length, all easy, main sessions and bricks rest; easy days = half length, easy; week 2 = three quarters with one hard session.
- On the way back after an illness: what was a card at each step (two easy days, a cold, week 1, week 2) is now made by itself, plus every test up to 7 days after the last lighter step (a test that is also a simulation or the race is left as it is, and the rest of the set is still made).
- One set: each change is named "back253#<set>#<session>", so two devices making it the same morning write the same lines and the plan's merge joins them; the first set of a gap is named `away|<last day before>`, and a set named in the change list (taken back or not) or in the shared answers is never made again under that name; one rule, three cases (`BackPlan253.awayName`, fix round 3): (1) he took the newest set of these days away back: one Undo holds, whenever he trains afterwards: never made by itself again, only offered under `away|<last>|again<n>` (before: a first session one day after the set was made brought the lighter days back by themselves); (2) the newest set ran out (no line on today or later) while he was still away, was never taken back, and his first session back came after its last day: that return gets its own set `away|<last>|back<first day back>`, made by itself and scaled to the whole gap (before: nothing made, nothing offered); (3) otherwise the set stands, or it covered his return: nothing is due. A set's last day is its own: the day it was made plus the length it was scaled to then (7 to 14 days), not the day of its last changed session. A first session back on one of the set's last two days gets the same `…|back<day>` name, but only offered (the set was scaled to the days away when the app was opened; from the next day the plan would be at full length). After his Undo on a way back after an illness NO days-away set is made by itself while that way back runs (still ill, or up to 7 days after its last lighter step: `RuleBook.testFree`; for a gap that began in that time, to the gap's end); it is offered. His Undo is kept (`stop|<ill since>`) also in the week after a cold or short fever, when no step shows any more. Once the way back is over, a new gap is treated as any other. A session marked late inside the days away gives the gap another last day and name: a set made for the same days under the older name still counts (taken back → the new name is only offered; still standing → nothing is due). Sets made on the same day: an `again` set is newer than the `back` or first set it followed. An empty look while he is still away is not remembered, so the day he trains again is looked at afresh. The offer, shown until the day after his first session back: "The coming days are as planned. One tap makes them lighter." (`back-offered-line`) with "Make the days lighter now"; a session he changed himself is left alone and counted on the page; done and missed sessions are never touched; sims, the race and race week never.
- **Picture round, 25 Dec 2026** (found on real screens before the upload):
  - *Change sheet, main button.* "Move the session", "Swap these two" and "Shorten it" are never disabled. Pressed before the choice is complete they change nothing and one line under the button says what is missing (`change-missing`): "Pick another day first." · "That day has passed. Pick today or a later day." · "Tap the session to swap with first." (Mac: Click) · "Pick the new length first." The line shows only under the button that was pressed.
  - *Settings on the iPhone* is laid over Today and ends at the top of the bottom bar: the last row of every Settings page, and of every page pushed inside it, can be reached and tapped (screen tests `Find253UITests.testTheEndOfSettingsCanBeTapped`, `PlanMaker30UITests.testMakingADraftFromThePlanPage`). Settings' "Done" is green, the main button's full colour (before: slate, which read as grey).
  - *A rest day is never Missed* (`Workout.look`): once its day has passed it is drawn as a rest day still; inside a break it is the break's grey. Only a rest day he marked missed himself reads Missed.
  - *Welcome back card:* one full-colour button. While "Make the days lighter now" is shown, "While you were away" is the quiet (outlined) one.
  - *Week card, wide:* "Done so far" with nothing planned up to today reads "Nothing was planned up to today" (before: "Nothing planned yet", beside "7h 00m planned").
  - *Today card:* "Mark done" keeps clear of the "Last time" line. *Adjust photo:* white words on its black page, by day and by night. *Your weeks:* every row keeps its height.
  - *"Not done after all" on a session the watch brought back:* the question says "It came back because your watch recorded it. Not done after all removes its logged numbers and makes it rest again. To correct a number, use Log details instead."; Today's line then reads "… · it is rest again · to bring it back: Settings › Changes to the plan".
  - *Ask about your plan:* the illness record is passed only while `needsDoctorLine()` is true (ill, resting, coming back). When he is well nothing about an illness goes with a question.
- Made only when iCloud has caught up (or is really off) AND the watch is settled: no Garmin key on this device, or a look at Garmin ended in the last 15 minutes (`GarminStrengthTick.settledForBack`). A look without an answer (no internet, Garmin down, key refused) counts as ended and stays so until one is answered or the Garmin key is removed, asking again at most once a minute; then the lighter days are not made by themselves (the card says "Garmin did not answer." and has the button), and the question about the days away is still asked. What he trained while away is so marked before the app decides he was away. While it waits: "The lighter days follow when iCloud and your watch have caught up." with the button "Make the days lighter now" (his own tap makes the set at once), and a look at Garmin is started. The question "What was it?" also waits for the watch.
- Why-line in the change list: "Welcome back: Lighter days after 8 days away" (or the step's line, e.g. "Welcome back: Next 7 days: half the minutes, all easy"). A session turned to rest is titled "Rest (lighter days)" (a card he takes himself still says "Rest (your choice)").
- After Undo on a way back, later steps of that illness are not made lighter by themselves; the band then shows "You took the lighter days back. Train easy anyway: easy pace and shorter." and the button "Make the days lighter now".
- The band's line is the same on every device: "Your plan is made lighter for these days." Before on iPad and Mac: "The card that makes your plan lighter is on your iPhone. The plan here shows what you chose there." The step's "Today" line: "Today: the app makes the coming days lighter by itself. One Undo takes it back." (was: "Today: the app offers a card … Your plan changes only when you tap Make it easier on that card.")
- The two way-back suggestion cards (after illness, after a break) are no longer offered; every other card (tired, long too far, big week, week jump, hurts, away, back to back) works as before, iPhone only as before.
- Respects the Suggestions switch: off → no lighter days are made (the Welcome back card still shows).

#### A5 — the way back (fault)
- A step you train on (two easy days, week 1, week 2) whose days passed with no session done on it WAITS: it lasts its own number of days from the first session done on it; everything after moves back. Before: steps moved on by the calendar alone.
- Only the sessions that count as done (A2) end the wait: a walk or a stretch does not.
- While a step waits, under the band: "This step waits for your first session on it. Nothing is lost by waiting." with the full-colour button "Move on" (his own tap ends the wait that day; shared with his other devices).
- No test — swim, bike or run — on a way back or in the 7 days after its last lighter step: they are turned into rest by the set "No test in your first week back" ("A test is an all-out effort. It waits until you are back on your plan for a week."). Before: tests were protected and a run test could stand on the first day "Back on your plan".
- The Monday-swim limit (L9) no longer blocks a way-back set.
- Week jump: a week of an illness or its way back now counts with what he did in it (nothing included); the check also runs in the week "Back on your plan". Before: such weeks were left out, so the first full week was measured against the weeks before the illness.

#### A5b — tests offered again
- Card on Today in the week before: "Your tests were dropped by the break. Do them in the week of 11 Jan?" then one line per test ("Wed 13 Jan: TEST — threshold run, in place of Run with short Z3 reps"), buttons "Yes" (full colour, plan blue) and "Not now" (equal width).
- The week: the first loading week (not easy, taper or race week) that starts two weeks or more after the last lighter day. Each test takes the place of a session of the same sport in that week; nothing is added on top. A sport the plan tests again anyway is left out. Asked once; "Not now" is shared.

#### A6 — one button, one sheet
- ONE button "Not well" (thermometer, pale coral, as the old "Not well after all") at the right of Today's title, on every day, wherever the plan lives in the app. Before: the button was there only on a way back; otherwise the red face was the only door.
- Its sheet "Not well": "Rest today — Today's sessions become rest. Nothing is owed." (after the tap: "Today is a rest day now."; off, with "Nothing is planned for today that could become rest.", when nothing is open) · "I am ill — Training stops, and the way back starts when you feel well." · "When to see a doctor — The signs that need a doctor before you train again." (red; opens the existing Stop sign page, its words unchanged). On a way back the answers to "What is it?" stand in the sheet (was a separate dialog), then "Illness".
- The red face only records. Under the morning question, when he answered Not well and no illness runs: "Recorded. If you want to rest or are ill, tap Not well beside the title."
- Pointer texts: `NotWellWords.whereStopSign` = "the doctor list is under Not well, the button beside the title on Today" (was "the Stop sign page is under Not well, the first face at the top of Today"); `EasyMeans.stopLine` = "… stop, and tap Not well beside the title on Today."; `ClaudeAsk` and `ClaudeCoach` use the constant.

#### A7 — Coach
- Claude is told the break and the step (`CoachBreak253.lines`), that missed sessions are gone and never "behind".
- An entered break of kind Ill that is still running counts as resting (see "What is sent to Claude, from 2.53").
- While he rests, a card of only rest moves passes; anything else: "Not allowed: while you rest, a card can only turn sessions into rest."
- Card buttons: full-colour "Change my plan" first, outlined "Train as planned" second, equal width (kept his 2.49.6 words, not "Take it"). A refused card: the reason, "Nothing changes. Your plan stays as it is.", "Close".
- "I've been ill": Claude is asked (training only) and the app adds "For the illness itself, ask a doctor. In the app, the doctor list is under Not well, the button beside the title on Today." Red-flag words get the fixed doctor line only, nothing sent. NEW: plain illness questions and the step and break lines now go to Claude.

#### A8 — reminders
- Laid 2 evenings ahead (was 7); none while the stop sign, an illness or ANY break runs (also Travel, Other).
- **One last quiet notice** (`Reminders.lastAfterDays` = 2): on the third evening, today counted as the first, at the evening reminder's time, without sound: "No more reminders on this Mac until you open the app here." (iPhone and iPad alike). It is laid only when the evening reminder or the morning question is on, not with the Sunday notice alone. Not when reminders are off, when that day lies in a break or illness rest, or when no open session is left from that day on. Opening the app before then moves it. A tap opens Today.
- One morning question at most: "Yesterday: Run. Done or missed?" / "Yesterday: Run and Swim. Done or missed?" / "Yesterday: 3 sessions. Done or missed?", buttons "Done" and "Missed" (were "It is done", "Skip it"; "Yesterday's Run was not logged."). Several sessions: no buttons, a tap opens Today. Never for a day in a break or an illness rest day.
- Settings › Reminders words follow ("Yesterday: Run. Done or missed?" with Done and Missed. One question a morning at most."; "Nothing is sent while the stop sign, an illness or a break is on. Each time you open the app, reminders are set for today and tomorrow. If you do not open it, and the evening reminder or the morning question is on, one last quiet notice on the third evening says that they stop on this <iPhone / iPad / Mac> until you do.").

#### Identifiers
- New: `back-welcome`, `back-welcome-line`, `back-lighter-line`, `back-waiting-line`, `back-lighten-now`, `back-note`, `back-gap-question`, `back-gap-ill`, `back-gap-travel`, `back-gap-other`, `back-gap-skip`, `back-open-page`, `back-tests`, `back-tests-question`, `back-tests-yes`, `back-tests-no`, `passed-line`, `passed-look`, `back-page`, `back-page-gap`, `back-page-gone`, `back-page-look`, `back-break-row`, `back-break-change`, `back-row-<day>`, `back-page-kept`, `back-page-note`, `back-page-empty`, `back-undo`, `back-lighten-again`, `back-page-done`, `break-entry`, `break-kind`, `break-question`, `break-from`, `break-running`, `break-to`, `break-remove`, `break-cancel`, `break-save`, `not-well-rest`, `not-well-rested`, `not-well-<answer>`, `ill-since`, `ill-well-refused`, `ill-step-waits`, `ill-move-on`, `ill-lighten-now`, `feel-unwell-line`, `coach-card-refused`, `breaks-link`, `breaks-page`, `breaks-page-empty`, `breaks-page-done`, `breaks-ill-row`, `breaks-pending`, `progress-breaks-pending`, `back-break-remove`.
- Kept: `ill-not-well` (now the one Not well button, always shown), `ill-button`, `stop-sign`, `not-well-close`, `week-line`, `ill-lighter-line`.
- Gone: `earlier-next` and the earlier days' `today-session-<day>-<sport>` cards on Today; `week-next` on Today is hidden while the week counts from today.

#### Picture switches (DEBUG only, invented values)
- `AMSWS_BACK=welcome` (card + question + quiet line + week line) · `=done` ("Day 1 done…") · `=waiting` (waits for iCloud) · `=tests` (tests offered again) · `=step` (a waiting step; needs the existing `AMSWS_LADDER` for the band).
- `AMSWS_BACK_PAGE=1` opens "While you were away" (with `AMSWS_BACK=done` or `welcome`). `AMSWS_BACK_ENTRY=1` opens the break sheet (with `AMSWS_BACK=welcome`). `AMSWS_NOTWELL=1` opens the Not well sheet.
- `AMSWS_BREAK_ENDED=1` shows the Today line of a break that ended by itself, with an invented day.
- `AMSWS_BREAKS_PAGE=1` opens the Breaks page with two invented breaks.
- Coach: `AMSWS_FAKE_CLAUDE=1 AMSWS_TAB=coach` with `AMSWS_COACH=card | refused | ill`.

### What is sent to Claude, from 2.53

- **Coach (and whatever uses its background: also the Sunday check-in).** As before, plus, only when there is something to tell, a block headed "ILLNESS AND BREAKS (the app's own record, from his own taps):" (`CoachBreak253.lines`): the Stop sign and its day; the step he is on ("step 2 of 5", its name, its last day, the app's own words and the next step), or that he has a cold or is resting, since when, and since when he feels well or that he has not said so yet; a break of kind Ill he entered himself that still runs ("no training until he says he is well"); his ILLNESS breaks of the last 30 days by label and length (dates); the rule that passed sessions are gone and nobody is behind; while resting, that the only card accepted turns sessions into rest; on a way back, that a lighter step takes only lighter cards, and no test until a week of normal training. His answers to past change cards go too, a refused one with its reason.
- **Travel and Other breaks are never sent**, well or ill: the Coach does not need them.
- **An entered break of kind Ill, still running, counts as the rest step** (`CoachBreak253.enteredIll`, `judged`): the Coach is told to propose no training, and a card that is more than rest is refused with the same reasons as on the rest step. The app's list of breaks has the last word on whether it still runs. A cold from the Not well taps keeps its own step.
- **Coming back after an entered illness** (`CoachBreak253.comingBack`): when a break of kind Ill you entered ended (by itself or by hand) 1 to 7 days ago and no illness runs, the Coach is told "He was ill until <day> (he entered it himself) and is coming back: treat the days until <day + 7> as the first week back, easy and no longer than planned.", only shorter or dropped sessions pass, no test is proposed, and the doctor line follows every answer. Not for Travel, Other or a removed break.
- **The gate on a Coach question (`ClaudeAsk.gate`).** A plain illness word (ill, illness, sick, sickness, fever, feverish, flu, cold, covid, cough, sore throat, unwell, not well): the question IS sent, with a note to answer about training only. NOTHING is sent, and the app answers "That is a question for a doctor. In the app, the doctor list is under Not well, the button beside the title on Today.", for: pain, an injury, a niggle, medicine or antibiotics; chest; dizzy, faint, passed out, blacked out; vomiting, threw up; a headache; cannot breathe, trouble breathing, short of breath, or any word of breath beside a plain illness word; a racing or uneven heart; blood; a fever of 39 or more (102 in Fahrenheit), one that lasts days, or one that came back; an illness getting worse. These always win over a plain word. A swim question about breathing is asked as usual. Also held back: a high fever without a figure (high, very high, bad, high grade; "the fever is high"); a temperature with a figure of 39 or more, also without "my"; a heart that skipped or missed beats or raced; "I nearly collapsed". "Gone" is read only beside the fever. "Cold water" and the like are no illness. Your own temperature is a plain illness word. It is a word list: other wordings can pass, and What is sent says so.
- **The word "doctor".** "My doctor has cleared me, how do I start?", or a doctor beside a plain illness word, goes to the Coach. A doctor who said no ("has not cleared me"), or the word alone ("Should I see a doctor?"), gets the app's doctor line only.
- **The app's own line under the answer**, "For the illness itself, ask a doctor. In the app, the doctor list is under Not well, the button beside the title on Today.": after a question with a plain illness word, and after EVERY Coach answer and check-in while the Stop sign is on, he rests, has a cold or is on a step of the way back (`CoachBreak253.needsDoctorLine`).
- **Ask about your plan**: a question with an illness or pain word is answered by the app and nothing is sent, as before. While the app has you ill, resting or coming back, any other question goes with the same illness record as the Coach's (without the card rules), and the app's line "For the illness itself, ask a doctor. In the app, the doctor list is under Not well, the button beside the title on Today." stands under the answer.
- The words shown in the app (`ClaudeCoach.sentWords`) list all of this. They stand on the Coach page while the chat is empty; with a chat, "What is sent" under the field opens the same words (`coach-sent-open`, page `coach-sent`, Done `coach-sent-close`).


### Recording: the watch, effort, the log, two devices, photos

#### B1 — Mark it done by itself (Garmin)

**Before (2.52):** only a strength session was ticked from Garmin (today and 13 days back); the line on Today said "Ticked from Garmin". Run, ride, swim: he logged by hand.

**Now:**
- A Garmin run, ride or swim on a day with that session in the plan marks it done, with the watch's time (whole minutes), distance (km with 2 decimals; a swim in metres) and average pulse. Strength as before (time only). A brick takes one multisport activity, or a ride plus a run that did not start before the ride (time and distance added, pulse weighted by time).
- Rule (Core `GarminMark`): same day, same sport family, at least 10 minutes and at least a third of the planned time (no upper limit); one activity for one session, the closest in length first; bricks are served before single sessions; a walk, a hike or a motorcycle ride marks nothing.
- Only an open session: never one he logged himself, never one that ever had a log (so not after Undo / "Not done after all"), never one marked Missed, never a day still to come, never one still waiting to be written.
- Looks back 35 days (today and the 34 before), so the days he trained while away are marked when he comes back. Garmin's list is now read page by page (99 at a time, at most 5 pages = 495 activities); before, one page of 99.
- Runs when the app comes to the front and when Today appears, beside the screen (never holds Today up); asks Garmin at most once in 10 minutes, counted from an answer (no internet: the next look tries again). After the read it waits up to 15 seconds for this device to hear from iCloud, then marks one session at a time.
- No key, refused key, no answer: nothing is marked, nothing breaks; Settings › Connections says why, as before.
- The mark is recorded in the plan itself (source `garmin:<id>`, a brick of two `garmin:<id1>+<id2>`), so every device knows the activity is used and "Since yesterday" lists it.

**Words on Today** (new area right under "what he did today"):
- one or two marks: `Marked from Garmin: Thu run, 44m · 8.1 km · pulse 141.` + button `Undo` (one line each)
- three or more: `Marked from Garmin: 9 sessions.` + button `Show them` (not "Look at them": that button on Today opens the sessions that passed) → sheet titled `Marked from Garmin`, first line `Your watch recorded these, so they are marked done. Undo puts one back to not done.`, each row = name, numbers, `Undo`; when all are undone `Nothing is marked from Garmin today any more.`; button `Done` (Escape closes).
- Undo = "Not done after all": the session is open again and Garmin never marks it a second time.
- **Rested, but done** (`GarminMark.rested` / `bringBack`): a run, ride, swim, strength or brick session that a standing set of lighter days turned into rest, still untouched, whose day has come within the 35 days, comes back when an activity fits it (after the open sessions took theirs; never a test; once only). It returns with its old sport and title at the watch's length (why-line "Welcome back: you did this session, so it is back in your plan", change id `back253done#<session>`) and gets the usual mark and line. Every "not done" (Undo on that line, More › "Not done after all") takes the mark back AND turns the session into rest again (`GarminMark.restAgain`, `Store.notDone`); Today's line then reads "Marked not done: <session> · it is rest again · to bring it back: Settings › Changes to the plan". When two devices both brought it back and you undo on one, it comes to rest on whichever device sees it. Garmin is also asked when only rested sessions are left.
- A line is shown on the day the mark was made (by the mark's own time, so adding an effort later does not bring an old line back).
- All three tick lines now read "Marked from …" (before "Ticked from Magic Morning / Workout Companion / Garmin") — one word for one thing.

**Identifiers (new):** `garmin-marked-0…`, `garmin-marked-undo-0…`, `garmin-marked-all`, `garmin-marked-look`, `garmin-marked-list`, `garmin-marked-list-says`, `garmin-marked-list-empty`, `garmin-marked-row-0…`, `garmin-marked-row-undo-0…`, `garmin-marked-list-done`.
**Picture switches:** `AMSWS_GARMIN_MARKS=1` (one line), `=2`, `=9` (the summary line), `=list` (the sheet open). `AMSWS_FAKE_GARMIN=1` stays as in 2.17 (one invented strength activity); with `AMSWS_FAKE_GARMIN_MARK=1` as well, an invented activity for each of today's open sessions.

#### B2 — How hard was it? in one tap

**Before:** only on the session's own page: ten numbered buttons (kept as they are, identifiers `effort-<n>`).
**Now, on Today** (same new area, under the Garmin lines): card `How hard was it?` · `Thu run · 44m` · button `Skip`, and five equal buttons, word above figure: `Easy 2` · `Steady 4` · `Firm 6` · `Hard 8` · `All out 10`. One tap saves the figure as the plan's own effort (1–10) and the card goes.
- Asked for one session at a time: done (by him or the watch), of today or yesterday, no effort yet, not skipped; the newest first. Never a rest day, never mobility, never an older day (what the watch marks after a break is not turned into a list of questions). Rule in Core: `LogPick.effortAsk`.
- Skip is remembered on this device only (the other devices may ask once more).
**Identifiers:** `effort-ask`, `effort-ask-question`, `effort-ask-session`, `effort-ask-skip`, `effort-ask-step-2|4|6|8|10`. **Switch:** `AMSWS_EFFORT_ASK=1`.

#### B3 — Log form on one screen (pick, don't type)

**Before:** title "How did it go?" / "Adjust logged data"; typed boxes for time, distance, pulse, RPE; button "Save 1 change" / "Done"; "Show 3 more fields"; heading "Notes beside the log".
**Now:** title `Log this session` / `Edit this session`; `Cancel` top left (Escape on the Mac); one card with four rows:
- `Time` — value e.g. `45 min`, `1 h 05 min`; opens two wheels (0–12 h | 0–59 min)
- `Distance` — `8.2 km` or `1500 m`; wheels km (0–300) + tenths, or metres in steps of 25 (0–10 000); `km | m` switch (the number follows the unit)
- `Average pulse` — wheel 40–220, starts at 130
- `Effort` — the same five steps as on Today; the row shows e.g. `Hard · 7 of 10`
- an empty row shows `Pick`; an open row has `Clear` and `Done`; one row open at a time.
- A session not yet done opens with the plan's time in. When Garmin has the activity of that day and sport (not used by another session), time, distance and pulse are filled in and a line says `Filled in from your watch: 44m · 8.1 km · pulse 141.`
- The other boxes (pace, power, highest pulse … and the note) are still typed; `Show 3 more boxes`. Heading of the extra notes: `More about this session`.
- Above the button, what Save will change: `Saves: time 1 h 05 min · distance 8.2 km · average pulse removed · effort Firm 6`. The button always reads `Save`, full colour, sits on top of the keyboard.
- Nothing changed: `Nothing has changed, so there is nothing to save. Cancel closes this page.` (page stays).
- This device may not log just now: `The plan cannot take a log on this iPhone just now, so nothing was saved. Try again in a moment.` (page stays; before, it closed as if saved).
- "Apple Health is not connected" is shown the first time only.
- Saved with the watch's numbers still in → Today shows the "Marked from Garmin" line (with Undo) instead of "Marked done".
**Identifiers new:** `log-picks`, `pick-actualDuration`, `pick-actualDistance`, `pick-avgHr` (each also `-clear`, `-done`), `pick-actualDuration-hours|-minutes`, `pick-actualDistance-unit|-km|-tenths|-metres`, `pick-avgHr-wheel`, `pick-rpe-value`, `pick-rpe-clear`, `log-effort-step-2…10`, `log-from-garmin`, `log-saves`, `log-nothing`, `log-cancel`, `log-show-more`, `field-<id>-problem`.
**Kept:** `log-save`, `log-problem`, `health-use-<sport>`, `health-turn-on`, `health-empty`, `field-<id>` for the typed boxes, the brick / stomach / gear identifiers.
**Gone as text fields:** `field-actualDuration`, `field-actualDistance`, `field-avgHr`, `field-rpe` (now rows). `UITests/WorkoutSyncUITests.swift` changed to read the row (`pick-actualDuration`, label "Time, 47 min").
**Switches:** `AMSWS_PLANNED=<sport>` + `AMSWS_LOGFORM=1` (existing) open it; `AMSWS_LOG_OPEN=actualDuration|actualDistance|avgHr` opens a row's wheels; `AMSWS_LOG_GARMIN=1` fills invented watch numbers.

#### B3b — the Save that saved nothing

**Before:** emptying a box, or letters in Time, said "Save 1 change" and saved nothing; "1.30" meant 1.3 minutes.
**Now:**
- An emptied box is really emptied in the plan (the log entry names the boxes to empty; older devices ignore that field safely).
- Time, distance, pulse and effort cannot be entered wrongly any more (wheels and steps).
- A typed box he changed that is not a number stops Save: red under the box (`Not a number.` / `Not a pace. Write it as 4:52.`) and above Save e.g. `Average pace: Not a pace. Write it as 4:52. Nothing was saved.` Only boxes he changed are checked.
- "1.30" and "1,30" where a time is still typed (brick parts, extra workout) mean 1 h 30 min; "45,5" is still 45.5 minutes. A stored time is shown as whole minutes.
- The line above Save says exactly what will change, also "… removed".

#### B4 — two devices log the same session

**Before:** the later device's log replaced the whole log: a note typed on the Mac and a number on the iPhone → one of them gone on every device.
**Now (Core `LogMerge253.swift`, used by `BookMerge.combine`):**
- Each box keeps its own time; the newer one wins box by box. A note on one device and an effort on the other both stay; a box one side never had is kept; an emptied box stays empty against an older value, and against a value a watch or a neighbour app filled in, however late (his own later typing still comes in).
- What he typed beats what a watch or neighbour app filled in at the same box; a note and an effort always count as his own.
- One side Missed, taken back, or without a log: the later log wins as a whole, as before — but his newer note is kept (unless a side is Missed), and what was emptied stays known.
- A watch's mark made by itself never beats his own "Not done after all" or his Missed, however late it comes.
- A log you save yourself after "Not done after all" stands against that Undo, also with only the watch's numbers in it, and the boxes that Undo emptied do not keep its numbers out; a later Undo still wins. The log form hands in the watch's untouched boxes first and what you changed right after, so a corrected number is your own hand.
- No change to the plan's stored shape: the times live in the marks list the plan already has, named after the log's own mark (`log:<session>#<mark in ms>:*`, `:<box>`, `:=` a check sum). They are believed only while the log's mark is that one and the check sum fits; otherwise every box counts as written at the log's mark — exactly the 2.52 meaning. They are carried, never dropped. A joined log that is not the later side's own log gets a mark 1 ms later, so 2.52 and 2.34 pick the joined log too and no device writes the plan again (tests `OldRound253Tests`, which run the real 2.52 join: three more meetings change nothing, three devices in four orders, 240 random histories). Plans from before 2.53 read as before.
- Tests (Record253Tests): note kept, effort kept, newer number wins; one box edited on each device; emptied box; Undo on one device against a later edit on the other, both ways; Missed as a whole; hand beats watch; an older app's log joins safely; a late watch mark never beats Undo or Missed; Undo + own log against an old copy brings nothing back; note and effort saved with watch numbers are his own; box times mixed up by an older app are not believed.

#### B5 — photos: take, add several, order, adjust

**Before:** one button "Add photo" (one at a time from the library), viewer with Remove; no camera, no order, no crop.
**Now:**
- `Add photo` is a menu: `Take a photo` (camera) · `Choose from my photos` (up to 12 at once, kept in the order picked).
- From 2 photos a button `Change order` → page `Photo order`: `Drag a photo by its handle to change the order.` `The first photo is the one the cards show.`; `Cancel` / `Save`; the order is saved.
- Viewer: `Close` (Escape on the Mac), `Adjust`, `Remove` (asks first). `Adjust photo`: `Drag a corner to crop. Drag inside the frame to move it.`; `Turn left`, `Turn right` (a quarter each), `Reset`, `Back to the original` (asks: `Go back to the original photo? Your crop and turn are undone.` → `Keep it`), `Cancel` / `Save`. The original is kept beside the adjusted picture.
- Caption under the strip: `Kept as soon as you add one, on this iPhone only. Save them all in Settings › Photos.`
- The owner API (`PhotoOwner`, `PhotoStrip(owner:canAdd:onAdded:)`) is unchanged; new store functions `ordered`, `setOrder`, `replace`, `restoreOriginal`, `hasOriginal`.
**Identifiers new:** `photo-change-order`, `photo-adjust`, `photo-viewer-close`, `photo-thumb-<n>`, `photo-add-problem`, `photo-order-page`, `photo-order-row-<n>`, `photo-order-handle-<n>`, `photo-order-cancel`, `photo-order-save`, `photo-order-problem`, `photo-adjust-page`, `photo-crop-frame`, `photo-crop-<corner>`, `photo-turn-left`, `photo-turn-right`, `photo-adjust-cancel`, `photo-adjust-save`, `photo-adjust-problem`. Kept: `photo-add`, `photo-remove`.
**Switches:** `AMSWS_FAKE_PHOTOS` (existing), `AMSWS_PHOTO_ORDER=1`, `AMSWS_PHOTO_ADJUST=1`.

### Finding and changing things, marks, Mac

#### C1 · Five tabs, gear for Settings (iPhone)

- **Before:** six tabs — Today, Sessions, Body, Coach, Progress, Settings. A second tap went back to the first page on Today and Sessions only.
- **Now:** five tabs in this order — **Today · Sessions · Progress · Body · Coach**. Settings is a **gear at the top right of Today** (beside the new "Key"). A second tap on any of the five tabs goes back to that tab's first page.
- Settings opens as a page over Today; the bottom bar stays. Its title row has **"Done"** at the right. Tapping any tab also closes it.
- A new phone without a plan (Today draws no title row): the gear stands alone at the top right, so Settings is always in reach.
- Everything that pointed at Settings still lands there: the link `amsworkoutsync://settings`, Spotlight and reminder links, Today's own `goToSettings`, and the picture switch `AMSWS_TAB=settings`. The rule is one Core function, `PhoneTabs253.landing(page:)`, with a data test.
- Wide layout (iPad, Mac): side bar unchanged, Settings stays a side row.
- Identifiers — new: `today-settings` (gear), `settings-done`. Removed: `tab-settings`. Kept: `tab-today`, `tab-plan`, `tab-progress`, `tab-body`, `tab-coach`, `settings-title`.

#### C2 · Week, Month and Year on the iPhone

- **Before:** the iPhone's Sessions tab was a list only.
- **Now:** under the heading "Sessions" a switch, four words equally wide: **List · Week · Month · Year**. The choice is remembered on that device (`amsws.phonePlanView`).
- **Week:** heading "The next seven days" (or "16 Sep – 22 Sep" after stepping) with "5h 30m planned · 1h 10m done". Three equal buttons **Earlier · Today · Later**. Then seven day rows, today first: the date ("· Today" in green on today), each session as a row (bar in the sport's colour, SPORT, title, length, "Done" / grey "Missed" / "Ill"), "Rest day" or "Nothing planned", extras dotted. A **+** on each day from today on adds a session there. Each session of today or later has **Change**.
- **Month:** heading "December 2026" with the hours, **Earlier · This month · Later**, a calendar Mon–Sun; each day shows its number and one small bar per session (three at most, then "+2"); today has a green number on pale green, the picked day a blue outline. Under it the picked day's sessions as rows, and the line "Tap a day to see its sessions here."
- **Year:** the season, two months abreast. Key under it: "Done", "To do, today or later", "Missed", "Ill, not counted" (only when a break is known), "Rest day", "Race day", "Today"; "Colour = the day's main sport · Tap a month to open it". A tap on a month opens Month on it.
- No drag on the iPhone anywhere: everything goes through Change.
- `WeekBoard`, `MonthGrid`, `YearView` take `breakDays: Set<String>` and `breakWord`; those days are drawn plain grey with the word. Fixed 9-point text is gone (Apple text styles).
- Break days come from `BreakDays253.source` and `BreakDays253.word` (`App/Sources/Look253.swift`), set once at start-up from the shared list of breaks.
- Identifiers — new: `phone-week`, `phone-week-title`, `week-day-<day>`, `week-row-<day>-<sport>`, `week-add-<day>`, `phone-month`, `phone-month-title`, `phone-month-grid`, `month-day-<day>`, `phone-month-picked`, `month-row-<day>-<sport>`, `month-add`, `phone-extra-<day>-<activity>`, `week-break-<day>` (wide). On the iPhone `week-prev/this/next` and `month-prev/this/next` are the same names the wide layout uses. Existing `plan-view-switch`, `plan-view-list|week|month|year`, `year-view`, `year-month-<month>` now also exist on the iPhone.

#### C3 · Four filters in a row, one More menu

- **Before:** Upcoming · Done, with Missed and All behind a "More" chip; a row of buttons Print · Table · + Session.
- **Now:** **Upcoming · Done · Missed · All** side by side, equally wide, each with its count under the word. At the top right of the heading: **Key** and **More**. More holds "New session", "Table of done sessions", "Print" and, when Claude is connected, "Ask about your plan".
- **The numbers add up:** every session is in exactly one of Upcoming, Done and Missed, and All is their sum (`LookBack.listed`, `listCounts`). What a list holds beside its number stands in one grey line (`sessions-list-note`): "Also listed, not counted: 22 extras, 4 that passed in a break, rest days." (only the parts that apply). When Upcoming has more than 120 rows: "The next N are listed." A session marked missed for today counts as Missed at once, here and on Progress.
- "Look at them" opens Sessions on Missed on every device (the ask is kept until the page takes it), with the search box cleared and, on the wide layout, an opened session closed.
- Wide layout: the side row says **Sessions** (it said "Plan"); the List page's heading says "Sessions".
- Search: the group "To come" is now called **Upcoming**.
- Identifiers — new: `sessions-filter-missed`, `sessions-filter-all`, `sessions-menu`. Removed: `sessions-more`, `sessions-more-missed`, `sessions-more-all`. Moved into the More menu (same names): `sessions-add`, `sessions-table`, `plan-print`, `claude-ask-open`. Kept: `sessions-filter-upcoming`, `sessions-filter-done`, `sessions-title`, `side-plan`.

#### C4 · One Change button

- **Before:** Move sat in the session's More menu, Swap in another place, the length only on the edit page; a past session without a mark could still be moved, swapped and dragged.
- **Now:** every session of **today or later** that is neither done nor missed carries **Change** — on its page (beside More), on its card in the Sessions list, in the iPhone Week and Month rows and under each card of the wide Week. One sheet, the same on iPhone and Mac, title "Change", four equal choices: **Move · Swap · Shorten · Rest day**.
  - **Move:** "New day" date picker (from today on), a quick button **Tomorrow**, main button "Move to Thu 17 Sep". Line: "Only the day changes; the session stays as it is."
  - **Swap:** the sessions of today and later near it; main button "Swap these two". None: "No other session of today or later is near enough to swap with."
  - **Shorten:** picks of ¾, ½ and ⅓ of the planned length rounded to 5 minutes (60 min → 45 · 30 · 20); main button "Shorten to 45m". Nothing to type.
  - **Rest day:** "This session leaves the plan and <day> becomes a rest day. Nothing is owed for it." Main button "Make it a rest day".
  - After each: one line saying what happened ("Moved to Thursday 17 September."), a full-width **Undo** and **Done**. Cancel and Escape close it before.
  - Shorten and Rest day show only on a device that may change the plan.
- **The fault, closed:** one Core rule, `SessionRules253.canChange` (today or later, not done, not missed, not a rest day), with a data test. Used by the Change button, the sheet, the swap list (`Sync.swapCandidates(…today:)`), and the Mac Week and Month drag. Dragging a past session, or dropping on a past day, does nothing and a line says why for 6 seconds: "This day has passed. The session stays where it was." / "That day has passed. Pick today or a later day."
- **The edit page too** (`SessionRules253.dayStays` / `refuseDay`): a session whose day has passed (done or not), or one marked missed, shows its day as text (`edit-day-fixed`, reason `edit-day-why`; no picker): "This day has passed. The session stays where it was." / "This session is marked missed. It stays on its day." A coming session cannot be moved to a past day. Only a session done today or on a coming day may have its day corrected. When saving or "Take out of the plan" fails the page stays open and says so: "This session is no longer in the plan. Nothing was saved." / "The change could not be saved. Nothing was changed." / "The session could not be taken out. Nothing was changed."
- **The sheet stays open** after a change: there is one Change sheet per page (`PageDoor253`, on the session page, on Sessions and on the wide Plan page), not one per button. While it or the Key is open, Space does not mark the session done.
- The session's More menu: "Move to another day" is gone (it is in Change); "Change" there is renamed **"Edit the session…"** (same page as before).
- Identifiers — new: `change-open-<day>-<sport>`, `change-sheet`, `change-picker`, `change-pick-move|swap|shorten|rest`, `change-move-day`, `change-move-go`, `change-swap-<day>-<sport>`, `change-swap-go`, `change-swap-none`, `change-shorten-<minutes>`, `change-shorten-go`, `change-shorten-none`, `change-rest-go`, `change-missing`, `change-result`, `change-undo`, `change-done-main`, `change-cancel`, `change-done`, `change-problem`, `change-not-possible`, `week-refused`. Kept: `move-tomorrow` (now the "Tomorrow" button in the sheet), `session-change` (the More entry). Removed: `session-move`.
- **Left out on purpose:** no Change on Today's cards (the session page one tap away has it), none on the wide Month's small chips (a click opens the session, which has it), and no "Change" for a whole week at once — "on the week" is done per session in the Week views. A whole-week change was the risky part; say if it is wanted.

#### C5 · A Key button on each page

- **Now:** a small **Key** button at the top of Today, Sessions (its own for List, Week, Month, Year), a session's page, Progress and Body. It opens "Key · <page>": only the marks that page draws, each drawn with the page's own drawing, each with ONE meaning. "Done" closes it (Escape too).
- The Key is data: `Core/Sources/WorkoutCore/KeyTable253.swift` — 8 pages, 22 marks, each meaning written once, so one mark can never get two meanings. A data test checks: every page has rows, no meaning twice, none longer than 12 words. The app's drawing switch covers every mark, so a mark without a drawing does not compile.
- The meanings (exact words): Full colour, green tick = "Done." · Pale = "To do, today or later." · Hatched, grey frame = "Missed. It is gone; nothing to make up." · Plain grey = "A break: ill or away. Not counted." · Thin grey line or empty square = "Rest day." · Dotted outline, paler tick = "Extra workout, outside the plan." · Green outline or green day = "Today." (see below for the Year) · Race colour = "Race day." · The colours = "Each sport has its own colour." · Green pill with an arrow = "Marked done by itself, from the app it names." · Round grey pen = "Correct what you logged." · Coloured pill with › = "The zone. Tap it for what it means for you." (Mac: Click) · Small heart on a button = "Your watch has numbers for this session." · ★ = "A main session of the week." · Blue to warm red = "The phase: cool at the start, warm near the race." · Amber line = "Time of this week's extra workouts." · Six faces = "How you feel: red is not well, green is great." · Coral = "Resting while ill." · Orange circle with ! = "Have a look: something wants your attention." · Thin dark line = "Yesterday's curve." · Shaded band = "Your normal range." · Dot on the load bar = "Your load now; the darker part is steady."
- **Faults fixed in the code:**
  - **Today differs from Done:** the iPhone Month marks today with a green number on pale green, with no green outline (as Week); the Year marks it with a dark outline. Green round a card means Done only.
  - The Key names each mark as its page draws it (`KeyMark.name(on:)`): List "Green frame, green tick", "Grey frame", "Pale grey frame", "Paler tick"; a session "Green tick"; Year "Full colour", "Empty square", "Dark outline"; elsewhere rest is "Thin grey line". "Missed" is no longer in the session page's Key (it is a word there).
  - A past session without a mark now looks **Missed** everywhere (hatched, grey frame, grey word "Missed") — never pale "to do". One Core rule, `SessionRules253.look`, with a data test; used by the session cards, Today's week strip, the wide Week and Month, the Year, the iPhone Week and Month, and the search groups. The Year key no longer says "To do" for it.
  - **Red is no longer used for Missed:** the "Missed" pill, frame and word are grey (`Theme.missed`). The "Mark missed" button in the question is no longer red.
  - **Orange exclamation circle = one meaning** ("Have a look"). The one place that used it for "not read lately" (Connections) now shows a grey clock.
  - **"✓ Done · 35m" read as a status:** on the session page and on Today's card it now says **"Mark done · 35m"**, without the tick, as a full-colour button.
  - **No teal:** the app's grounds were teal-tinted (night ground "dark teal"); they are a neutral slate now, day and night. Rowing was teal `0x0d9488`; it is a warm brown `0xa0714f`.
- "Signs in this app" in the guide is untouched (paused).
- Identifiers — new: `key-open-<page>` (today, sessionsList, sessionsWeek, sessionsMonth, sessionsYear, session, progress, body), `key-sheet-<page>`, `key-row-<mark>`, `key-done`, `session-passed`, `session-marked-missed`, `zone-sheet-done`.
- **New signs (two):** grey for Missed and for a break (was red / none); a grey clock for "not read lately" on Connections.

#### C6 · Search

- **Before:** "ride" also found "strides"; a past session without a mark stood under "To come".
- **Now:** a word is found only at the start of a word ("ride" finds "Ride" and "rides", not "strides"). Groups follow the look: Done, Upcoming (today and later only), Missed. Data test in Find253Tests.

#### C7 · Old version warning

- **Now:** Settings, right under its title, and iCloud › Your devices show one line per device that runs an older version than the newest one seen: **"Your iPad ran 2.34 when last seen, 18 Dec. Update it."** (for the device in hand: "This Mac runs 2.51.1. Update it."), with "An older version can show the plan differently. Update it in TestFlight on that device." An orange exclamation circle stands before it (its one meaning: have a look).
- A device not seen for **60 days** leaves the list of devices; the empty text adds "One not seen for 60 days leaves the list."
- A link to Settings opens it from any tab; only turning to a tab other than Today closes it (`PhoneTabs253.closesSettings`).
- Rule: Core `DeviceVersions253` (compare by number parts, so 2.9 < 2.34 < 2.51.1), with a data test.
- Identifier — new: `settings-old-version`.

#### C8 · Mac and wide layout

- **Reminder click / "It is done":** the wide layout now reads the reminder's own link (`…session?key=…&log=1`) and opens the session, with the log form when asked. One place: the shared link reader in `SpotlightIndex.swift`. Before, the click only brought the window forward.
- **A Mac left open turns to the new day by itself:** one watcher (`DayWatch253`, in `App/Sources/DayWatch253.swift`) notices midnight, a clock change and the app coming forward; the roots observe it (`.followsTheDay()`), the plan is read again and the reminders re-planned. A Week or Month that showed "this week / this month" moves on with the day; one the user stepped to stays (Core `DayTurn253`, data test).
- **On a session:** "Mark done · 35m" is the biggest button (full colour, takes the width), "Log details" beside it, "Missed" the smallest, grey. Under them, equal halves: **Change** and **More**.
- **Escape** closes the pool card, the zone sheet, the Key, the Change sheet, and goes back from an opened session on the wide layout (not while typing).
- **Words:** "Click" instead of "Tap" and no "this phone" on the Mac in the pages changed here (one Core function `DeviceWords253.words`, app side `Words253.here(…)`; data test). Settings › Suggestions on Mac/iPad now says: "On — the cards show on your iPhone; what you take there changes the plan here too".
- No `#if os(macOS)` was added; `Device.isMac` throughout.

---

#### Picture switches (DEBUG only)

`AMSWS_TAB=settings` (Settings open over Today) · `AMSWS_PLANVIEW=list|week|month|year` (iPhone Sessions) · `AMSWS_KEY=today|sessionsList|sessionsWeek|sessionsMonth|sessionsYear|session|progress|body` (that page's Key opens when the page shows) · `AMSWS_BREAK=2026-12-01..2026-12-20` (grey "Ill" days) · `AMSWS_OLD_DEVICE=iPad:2.34` (old version line) · `AMSWS_MOVE` (Change sheet on an opened session; `=swap|shorten|rest` opens on that choice) · `AMSWS_PRINT` (Print sheet from Sessions) · existing `AMSWS_LIST`, `AMSWS_TABLE`, `AMSWS_EDIT=new`, `AMSWS_PLANNED=<sport>` still work.

### Looking back: honest figures

#### The one definition of each figure

- **Done** = every session of your plan you recorded as done, whatever its day. Extras are named beside it, never inside it.
- **Missed** = a planned session before today that is not recorded as done (marked missed, or never marked) and did not fall in a named break.
- A session marked missed for today counts as Missed at once.
- **A day of the Year:** something done that day = done, in the colour of the longest session done; else the main session by its look; a day without a session is a break day inside a break, else a rest day (`LookBack.yearDay`).
- **A break** = a session that passed on a break day is in no count at all; a session you did on a break day still counts (nothing logged is lost).
- **Training done** (hours) = your plan's sessions done plus the extras that count as training, and the line says both parts.
- **A week trained** = a week with at least one session or training extra done. A week with four or more break days and nothing done in it is a break week: grey, it neither adds nor takes away. A week he trained in stays "trained", whatever break is entered later (on the Twelve weeks chart a week with four or more break days is still drawn grey, its hours counted).
- **Load** = minutes × how hard (1–10), this week. One figure, the same on the Progress tile, the Load card and the wide Plan page. Garmin's own figure on Body is called **Garmin load**.
- **Is it working?** = only easy sessions with a distance, a time and a pulse, six or more on each side, no rides on a trainer or slower than 12 km/h, no break days; it names the dates it compares.
- **This week by sport** (Today, "Show sports") = the plan's sessions only, so the sport rows add up to the week line above them; extras stay in their own amber line.

All of these are functions in `Core/Sources/WorkoutCore/LookBack253.swift` (`LookBack.done`, `.missed`, `.chip`, `.soFar`, `.keys`, `.season`, `.built`, `.grew`, `.weekMarks`, `.weekTally`, `.month`, `.monthPlan`, `.stretch`, `.twelve`, `.loadThisWeek`, `.trends`), every count taking `breakDays: Set<String>`.

#### Progress page, top to bottom — before → now

| Where | Before (2.52) | Now (2.53) |
|---|---|---|
| First card | The chart "Hours, week by week" | **What you built** (purple head): "WHAT YOU BUILT · SINCE 7 SEP", "96 sessions · 89h 47m", one chip per sport "Run 137 km", "Bike 211 km", "Swim 16 km" (a sport with no distance logged shows its time, e.g. "Strength 6h 20m"), then in grey "Done 96 · +22 extras that count as training, 12h 48m, included." |
| Chart "Hours, week by week" | Bars only, no numbers; letters in a fixed tiny size | New line in words under the heading: "This week 1h 15m of 3h 40m · December 4h 42m" ("of …" left out when the week holds break days). Break weeks are one grey block without the planned outline; under the chart "▪ Ill · 2–23 Dec: grey weeks, not counted". Letters are Apple's caption size. |
| Tile "Done" | "96 of 130" | "96" — the same Done as on So far and on the Sessions list |
| Tile "Load" | this week's hours, e.g. "1h 20m" | the Load figure, e.g. "288" — the same number as on the Load card |
| Tile "Is it working?" (before 14 days of fitness) | "+4%" | one word: "Better", "Steady" or "A little lower" |
| Tile "Month" | only a finished month | the running month too ("December") |
| Race card, under the bar | "96 done so far, of 130 in the plan", hours "done of … planned so far"; red line "32 earlier sessions have no mark, and count as missed." | "96 sessions done, of 130 in the plan"; hours "done of 81h 10m planned so far" (break days left out of planned); new line "Training done 89h 47m · plan 76h 59m + extras 12h 48m"; grey "▪ Ill · 2–23 Dec: left out of planned so far". The red line is gone. |
| Is it working? | "↑ +4%" green / "↓ −3%" red; "Aerobic efficiency is up/down" | No per cent, no red. Arrow purple (better) or grey. "Better. You cover more ground for the same heartbeats." / "Steady. Speed and pulse are holding." / "A little lower. Heat, tiredness and hills all do this. One stretch says little." Under it "7 easy runs from 9–30 Sep against 6 from 2–28 Nov." Foot note says what is compared and what is left out. |
| Fitness and freshness | fatigue line red | fatigue line grey (dashed) — red is for alarm only |
| Twelve weeks | "… of the … the plan asked for — 71%" | "31h 05m done over the last twelve finished weeks. 3 of them were break weeks." Break weeks are grey columns with no plan line; "▪ Ill · 2–23 Dec: grey weeks, not counted". |
| So far | figures done / missed / still to mark, a per cent "followed" | Two figures: "96 done", "2 missed"; with a break a third in grey words "32 passed in a break, not counted" and the line "▪ Ill · 2–23 Dec: not counted. Outside it, 92 of 94 planned sessions were done; in it, 4 were done all the same and count." Planned = every session outside a break that is done (whatever its day) or missed, so done + missed = planned. Foot: "A past session with no mark counts as missed. If you did it, open it and mark it done. If you did not, there is nothing to do: it is gone." |
| Consistency | "0 in a row", "The run ended …", "… of those answered" | **Card removed.** Its growing figure is "Weeks trained" below. |
| Which sport you do least | "Mobility is done least: 25 %" with bars in per cent | **Card removed.** Sessions, hours and km per sport stand under "Where the hours went". |
| Missed, or moved | a second "missed" number (only the marked ones) beside "moved" | **Moved**: "3 sessions were moved to another day rather than lost." Hidden when nothing was moved. "on this device only" (was "this phone"). |
| Month in review | Only a finished month. Tiles Hours, Sessions, "Plan followed 11 %", Longest. Closing line with a per cent. | Head "THIS MONTH SO FAR" / "MONTH IN REVIEW" / "AN EARLIER MONTH". Tiles: Sessions "6 · done of 9 planned so far", Hours "3h 47m · done of 5h 30m planned so far · + 1h 02m in 1 extra that counts", **Days trained** "5 days · 22 days ill, not counted", Longest. Closing: "December so far · 6 sessions · 3h 47m · +1 extra 1h 02m · 22 days ill. Longest: Bike, 1 Dec, 1h 10m." and "▪ Ill · 2–23 Dec: not counted". |
| Month report (PDF) | Fact "Plan followed 74 %", head line with a per cent | Facts Sessions done, Hours done (+ extras), Days trained ("22 days ill, not counted"), Longest session. Head: the month line + "Not counted: Ill · 2–23 Dec." A session that passed in a break shows "Ill" in the Done column, not a dash. |
| Steady weeks | "Steady weeks 0" — weeks in a row with 90 % of the plan done; full / faint / outlined squares | **Weeks trained**: "Since 7 Sep" · "12 weeks trained · 3 weeks ill". Twelve squares: full purple = trained, grey = break week, outlined = no training; "now" under this week. Key under them: "trained · break, not counted · no training". No 90 % rule. |
| Your bests | Longest ride, run, swim, Biggest week, **Longest row of weeks** | Longest ride, run, swim, Biggest week (the row is gone). New inside the card: **How the long ones grew** — "Longest run: Sep 55m · Oct 1h 03m · Nov 3h 11m", same for ride and swim (months with break days grey; shown from two months on; "The longest one of each month, by time."). |
| Where the hours went (foot of the page) | "Run 39 % · plan 41 %" per sport | "Run 34h 10m · 41 sessions · 137 km" per sport — no per cent; says that extras that count are in the hours and kilometres. |
| Season tile "done" | hours done of planned so far + "92 % done" | the same two figures as the race card, no per cent; "+ 12h 48m extras that count" |
| Season tile "★ main sessions" | missed counted break days | counted by `LookBack.keys`: break days left out |
| Hint above the tiles | "Tap a tile to jump to that part" | on the Mac "Click a tile …" (also the two "Tap …" lines on the fitness score card) |

Kept as they were: Your bests' four tiles, every Why line, the Table, the Load card's weeks, Zones, Routes, Tests.

#### Other pages

- **Wide Plan page, numbers beside the plan** (`PlanNumbers.swift`): card "Plan followed · 6 of 28 · 21 %" → **Done so far** "6 of 15 sessions planned so far · 3h 47m done", in grey "22 days ill, not counted", and "2 more done ahead of its day". "By sport" leaves the break out the same way. "Load" now shows the one Load figure.
- **Sessions list chips** (`PlanTab.swift`): "Done" and "Missed" now come from `LookBack.chip` — the same two numbers as So far on Progress (before: Done 118 on the list against 96 on Progress; Missed 2, 10, 32, 34 in four places).
- **Today, "Show sports"** (`WeekSoFar.sums`): the sport rows no longer add the extras, so they add up to the week line; the extras stay in the amber line.
- **Body page**: the card "TRAINING LOAD" and its sheet title are now "GARMIN LOAD" / "Garmin load" (words only; identifier `body-training-load` unchanged). The Load card on Progress says "Body › Garmin load is Garmin's own figure, counted differently."

#### Identifiers

- New: `built-card`, `built-total`, `built-sport-<id>`, `built-extras`, `grew-card`, `grew-<ride|run|swim>`, `grew-break`, `glance-week-line`, `glance-break`, `glance-sport-<id>`, `road-training`, `road-break`, `trend-word-<sport>`, `trend-dates-<sport>`, `twelve-chart`, `twelve-break`, `sofar-done`, `sofar-missed`, `sofar-break`, `sofar-break-line`, `moves-card`, `weeks-trained`, `steady-break`, `month-days`, `month-break`, `month-review-kind`, `plan-done`.
- Removed: `month-followed` (now `month-days`), `plan-followed` (now `plan-done`). `steady-square-12` only exists once the plan is twelve weeks old (squares start with the plan).
- Kept: `steady-weeks`, `steady-square-N`, `steady-key`, `month-review`, `month-hours`, `month-sessions`, `month-closing`, `bests-card`, `glance-sports`, `glance-chart`, every `progress-tile-*`, `body-training-load`.

#### Picture switches (DEBUG only)

- `AMSWS_BUILT253=1` — What you built alone.
- `AMSWS_SOFAR253=1` — the So far card alone.
- `AMSWS_STEADY=1` — Weeks trained; `AMSWS_MONTH_REVIEW=1` — the month (now the running month); `AMSWS_BESTS=1` — Your bests with How the long ones grew.
- `AMSWS_BREAK253="ill:2026-09-21:2026-09-27"` (kind:first day:last day; several with a comma; no last day = still running) — gives every card above, and the whole Progress page, an invented break.

### The season and races

#### E1 · The phase line on Today and the Phases page

**Before:** Today's title was the phase name when the plan had one ("Base 2 — Aerobic Development"), else "Today". No page for the phases on the iPhone.

**Now:**
- Today's title is always **"Today"**.
- Under it ONE row (id `today-phase-line`), grey words left, amber **"Phases ›"** right. Words, joined with " · ":
  - `Base 2 · Aerobic development · easy week · race in 29 weeks`
  - kind of week: `normal week` / `easy week` / `test week` / `race week`
  - while he rests ill: `resting while ill` instead of the kind of week; on a way back: `on your way back` (never "easy week" over a rest)
  - race: `race in N weeks` (more than 14 days), `race in N days`, `race tomorrow`, `race today`
  - before the plan starts: `Your plan starts Mon 7 Sep · race in 13 weeks`
  - a plan with no phase names: `normal week · race in 29 weeks`; no phases and no race: the row is not shown.
- A tap opens the **Phases** page (sheet, title "Phases", button **Done**; Escape closes it on the Mac):
  1. Amber head card: `YOUR SEASON` · the phase (`Base 2 · Aerobic development`) · `You are here · week 16 of 45` (weeks are counted to the race week, as on Progress; plan weeks after the race are not in the count until the race week has passed, then the plan's own count stands) · the kind of week (`Easy week`, or `Resting while ill`) · `Race in 29 weeks · Sun 18 Jul`.
  2. One bar: every phase as wide as its weeks, each in its own colour; caption **"The dark line is this week."**
  3. Card `WHAT THIS PHASE BUILDS`: 2–3 one-sentence lines. For a phase the app knows (Base, Build, Peak, Taper, Recovery/Post-season …) the two lines the Coach page already uses for that block, then the plan's own facts: `5 weeks in your plan, with 1 easy week and 1 test week.` For a phase name the app does not know, only facts: `2 weeks in your plan.` `A usual week holds about 6h 05m.` No coaching claim is made up. In an easy / test / race week one more line: `This is an easy week: …`, `This is a test week: the tests give your zones fresh numbers to work from.`, `This is race week: …` (not shown during a break).
  4. Card `WHAT COMES NEXT`: `Next: Build 1 · VO2 work starts Mon 9 Nov, in 4 days.` and `What changes: a few sessions are firmer and the long ones get longer.` (the second line only for a known kind). In the last phase: `This is the last phase before the race.`
  5. `ALL PHASES` — "Tap a phase to read what it builds." (Mac: "Click a phase …"). One row a phase: colour band, name, `Mon 5 Oct – Sun 8 Nov · 5 weeks`; the running one has an amber frame and `You are here · week 4 of 6 in this phase`; another one unfolds its lines on a tap (chevron down/up). Last row: **Race** · `Sun 18 Jul · in 29 weeks` with the race's red band.
  6. A plan without phase names: `Your plan names no phases. When it does, they are listed here.`

Rule: Core `Phases253` (`Core/Sources/WorkoutCore/Phases253.swift`); screens `App/Sources/PhasesPage253.swift`.

#### E2 · "Last time"

**Before:** the card and the session page had the "Why:" line only.

**Now:** under the Why line, on today's session card and on the session page (id `session-last-time`):
`Last time: Wed 16 Dec · 30 min · effort 2`
- "Last time" = the last DONE session on an earlier day with the same sport AND the same sort (long with long, test with test, hard with hard, easy with easy, brick, technique, strength, mobility …).
- Shows the day, the time done, then the effort if logged, else the pulse (`· pulse 131`), else neither (`Last time: Mon 2 Nov · 45 min`).
- No last time → no line. A missed session is never a "last time".

Rule: Core `LastTimeRule253`; drawn in `SessionPurposeLine.swift` (mine). No hook needed.

#### E3 · "Your week", every Sunday

**Before:** nothing looked back at the week on the device (only Claude's Sunday review, when asked).

**Now:** a card on Today (id `recap-card`), under the action lines, from **Sunday 17:00 until Monday midnight**. Made on the device from the plan; no Claude, no network, nothing stored.
- Title: `Your week · 9–15 Nov`
- A full week: `4 sessions · 5h 30m · your biggest week so far · longest: run 3h 11m · plus 1 extra workout · 30 min · felt Good 4 mornings.`
  ("your biggest week so far" only when at least 3 earlier weeks exist to measure against.)
- An empty week: `No sessions recorded this week.` + `Nothing to do.`
- A week inside a break (4 or more break days): `You were ill this week.` (7 days) or `You were ill for 5 days this week.` + `Nothing to do.` — or, if he did train, the figures: `1 session · 45 min.`
- 1–3 break days: `1 session · 45 min · 2 days away.`
- Then green: `Next week: 9 sessions; the main one is Saturday’s long run.` — not shown while he rests ill.
- Two equal buttons: **Earlier weeks** · **Put away**. Under them: "Put away hides this card on this iPhone. It stays under Progress › Your weeks." (hidden per device, for that week only).
- No missed counts, no per cents, no red.

**Progress** gets one card (id `progress-season-rows`): row **Your weeks** · "A recap of every week, newest first" → page **Your weeks** (id `recaps-page`, Done): "One recap a week, made from your plan each Sunday at 17:00. Newest first." and one card a week. Empty: "Your first week is still running. Its recap comes on Sunday at 17:00."

Rule: Core `WeekRecapRule253`; screens `App/Sources/WeekRecap253.swift`.

#### E4 · "Plan tomorrow tonight"

**Before:** the Tomorrow line showed tomorrow's sessions; nothing could be said about when.

**Now, in the pale Tomorrow card** (always visible, also folded; id `tomorrow-when`):
- `When?` and three equal buttons **Morning · Midday · Evening** (outlined green; the chosen one full green with white words). A second tap on the chosen one takes it back.
- Unanswered, small: "A note for yourself, on all your devices. It changes nothing in the plan."
- Since 2.57 (his ask) nothing stands under the buttons, answered or not; the filled button is the answer. Before: `Tomorrow morning: run 48 min.` (also `Tomorrow at midday: …`, `Tomorrow evening: …`) and small: "Tomorrow Today starts with this line. Tap your choice again to take it back." (Mac: "Click …").
- Not shown when tomorrow is a rest day, and not while he rests ill.

**On the day** (until 2.65; since 2.66 a heading without a menu), above today's sessions (id `today-when-line`), green: `This morning: run 48 min` / `At midday: strength 30 min, run 45 min` / `This evening: swim` with a small chevron: a menu with Morning, Midday, Evening and **Remove this note**. Shown only while a session of today is still to do; never while he rests.

- One answer a day, the same on all devices; yesterday's and older answers are dropped the next time an answer is given. It changes no plan.
- **Reminders: left alone.** The answer times no reminder; the reminders keep the times from Settings › Reminders.
- If a newer version of the app keeps this answer: "A newer version of the app keeps this answer. Update the app on this iPhone to answer here." — nothing is written over it.

Rule: Core `DayPartPlan253` + `TomorrowWhen253` (shared entry `today/when253`, format 1); screens `App/Sources/TomorrowWhen253.swift`.

#### E5 · The Race result page

**Before:** after a race there was only the Garmin race report (when Garmin had held the race as one multisport activity). No place to enter a result, T1/T2, place, conditions, comments or photos.

**Now:** one **Race result** page per race (the plan's race and every tune-up race, from race day on).
- Ways in: a red card **Race result** · race name · `Sat 18 Jul · 5h 41m 45s` (or `· enter your result`) on the Race page and, for 7 days after a race, on Today's race cards (id `race-result-card-<day>`); on Progress a row `Race result · <race name>` (id `progress-race-result-<day>`).
- The page (id `race-result-page`, Done):
  1. Red head: `RACE RESULT` · race name · `Sat 18 Jul 2026` · the total, big: **`5h 41m 45s`** · "Your total time".
  2. If the splits add to something else, quietly under it: `Splits add to 5h 41m 05s.` (with T1/T2 missing: `Splits add to 5h 33m 50s without T1 and T2.`). If he entered no total, the big figure is the sum, labelled "Total time", with `Added up from your splits.` (or `… without T1 and T2.`). Never two totals without the reason.
  3. Card `THE FIVE PARTS`: one bar (swim, bike, run in their sport colours; T1, T2 grey) and five rows `Swim 38m 05s` · `T1 4m 30s` · `Bike 3h 02m 10s` · `T2 2m 45s` · `Run 1h 53m 35s`; a part without a time says "not entered".
  4. Two tiles: `PLACE OVERALL` **412 of 1,280** · `PLACE IN M55–59` **18 of 64**.
  5. `CONDITIONS`: `Sunny · breezy · air 24 °C · water 19 °C`.
  6. `COMMENTS`: his words.
  7. His photos (the same photo strip as on a session).
  8. Full blue button **Enter your result** (empty) / **Change the result**; under it: "Times, place, conditions, comments and photos. The same on all your devices; photos stay on the device they were added on."
  - Empty: "No result yet. Enter your times, your place and how the day was."
- **Your result** (the entry page, id `race-result-edit-page`): **Cancel** (Escape) and **Save**.
  - `TIMES` — "Tap a time and turn the wheels." Six rows: Total time, Swim, T1 (if you have it), Bike, T2 (if you have it), Run. A tap opens three wheels (hours · minutes · seconds; T1/T2: minutes · seconds) and **Clear this time**. The note about the sum shows under Total time as he turns.
  - `YOUR PLACE` — Overall: Place `of` Finishers; Age group: Place `of` Finishers; Your age group (e.g. M55–59). Number pad.
  - `CONDITIONS` — Weather: Sunny · Cloudy · Rain; Wind: Calm · Breezy · Windy (three equal buttons each, a second tap takes it back); Air and Water: pick the degrees.
  - `COMMENTS` — a note box (Return = new line): "How it went, what to keep, what to change next time."
  - Photos: add, as on a session.
  - If Garmin held the race and nothing is entered yet, the times start from the watch: "Filled in from your watch. Change what is not right." (saved only with Save).
- Saved in iCloud's shared entries (`race/<day>/result253`, format 1). Save writes only what he changed on this page over what is there now.
- A result from a newer version of the app: shown, with "This result was saved by a newer version of the app. Update the app on this iPhone to change it." — no button to change it, never written over. One that cannot be read at all: "… and cannot be shown here. Update the app on this iPhone. Nothing was changed."

Rule: Core `RaceResult253`; screens `App/Sources/RaceResult253.swift`; cards hooked in `RaceWeekViews.swift` (mine).

#### Identifiers

New: `today-phase-line`, `phases-page`, `phases-head`, `phases-now-name`, `phases-here`, `phases-week-kind`, `phases-race-line`, `phases-strip`, `phases-this`, `phases-build-N`, `phases-week-line`, `phases-next`, `phases-next-N`, `phases-row-N`, `phases-race`, `phases-none`, `phases-done`; `session-last-time`; `recap-card`, `recap-title`, `recap-line-N`, `recap-next`, `recap-earlier`, `recap-put-away`, `recaps-page`, `recaps-week-<monday>`, `recaps-none`, `recaps-done`, `progress-season-rows`, `progress-your-weeks`, `progress-race-result-<day>`; `tomorrow-when`, `tomorrow-when-morning|midday|evening`, `tomorrow-when-line`, `tomorrow-when-newer`, `today-when-line`; `race-result-card-<day>`, `race-result-page`, `race-result-head`, `race-result-total`, `race-result-total-note`, `race-result-splits`, `race-result-leg-swim|t1|bike|t2|run`, `race-result-place-overall`, `race-result-place-group`, `race-result-conditions`, `race-result-comments`, `race-result-empty`, `race-result-newer`, `race-result-unreadable`, `race-result-edit`, `race-result-done`, `race-result-edit-page`, `race-result-cancel`, `race-result-save`, `race-result-times`, `race-result-time-<total|swim|t1|bike|t2|run>`, `race-result-wheels-<…>`, `race-result-clear-<…>`, `race-result-edit-total-note`, `race-result-places`, `race-result-place-overall-box`, `race-result-field-overall-box`, `race-result-place-group-box`, `race-result-field-group-box`, `race-result-age-group-box`, `race-result-conditions-edit`, `race-result-sky-sun|cloud|rain`, `race-result-wind-calm|breezy|windy`, `race-result-air`, `race-result-water`, `race-result-comments-edit`, `race-result-comments-box`, `race-result-from-watch`, `race-result-not-saved`.
Moved or removed: none. (Today's title keeps its place; it now always reads "Today".)

#### Picture switches (DEBUG only)

- `AMSWS_PHASES=1` — an invented season of 24 weeks in six phases, today in an easy week of Base 2; `=ill` → "resting while ill"; `=back` → "on your way back". With `AMSWS_PHASES_OPEN=1` the Phases page opens by itself.
- `AMSWS_RECAP=1` — the recap card at any hour. `AMSWS_RECAPS=1` — opens "Your weeks" from Progress.
- `AMSWS_WHEN=morning|midday|evening` — the Tomorrow row answered, and MORNING, MIDDAY or EVENING on today's cards (2.73).
- `AMSWS_RACE_RESULT=1` — the Race result page with an invented result (shown only, never saved); `=empty`; `=edit` (entry page, filled); `=edit-empty`; `=newer`. With `AMSWS_RACE_RESULT_WHEEL=1` the bike's wheels are open.

### New signs and changed signs
- Grey block, column, square, month or day = a break (ill or away), not counted. Grey frame and hatching, or a grey "Missed" = Missed. Red is no longer used for Missed or anywhere on Progress; red and coral stay for alarm and resting.
- A grey clock = "not read lately" on Connections (was the orange exclamation circle, which now only means "Have a look").
- The arrow "→" between before and after on "While you were away" = "becomes".
- The five effort steps, word above figure: Easy 2 · Steady 4 · Firm 6 · Hard 8 · All out 10 (the effort figure out of 10); the chosen step is filled green.
- Weeks trained: full purple = trained, grey = break week, outline = no training.
- Phases bar: the dark line = this week. Race result bar: grey = T1 and T2, the sport colours = swim, bike, run.
- One "Not well" button, a thermometer in pale coral.
- "Marked from Garmin" replaces "Ticked from Garmin" (same meaning).

### Known limits in 2.53
- Built and data-tested; the new screens had not been looked at, and no screen test had been run, when these words were written. No real Garmin answer, real iCloud between two devices, notification or real Claude answer was tried.
- **Older versions.** A device still on 2.52 does not know the lighter-day sets (its own way-back card can cut the same days again) and joins two logs the old way (the later log whole); a 2.53 device that holds the other copy joins again and the result comes back at the next meeting, so numbers settle after one round. Limits that stay: two older devices between themselves take the later log whole; a log changed ON an older device loses its box times, so a number typed there can count as the watch's; box-time marks of earlier log marks stay in the plan (a few short marks per changed log); a watch mark and a typed entry in the very same millisecond on two devices cannot be told apart. All devices should be on 2.53.
- **Lighter days.** If one device makes the set while another holds a session of those days already logged but not yet in iCloud, the plan side of that session may be shortened although it was done (its log is kept). A session already made lighter is not cut further by a later set. A second return inside the same days away makes no new set.
- **Breaks.** Breaks he enters (Travel, Other) do not change the week-jump check. Breaks cannot be checked against each other on screen (touching breaks of one kind show as one). A future day inside a break with a session still to do is drawn grey but can still be changed.
- **Sessions › Missed** still lists sessions that passed in a break, while the number on the filter leaves them out, so the list can be longer than the number. The All number counts rows, so it need not equal the other three added up as figures on Progress do.
- **Watch.** Whether Garmin lists the legs of a multisport activity separately as well is not known; if it does, a leg could mark a separate session of that day. Each mark is saved one at a time. An empty row of the log form shows `Pick`; opened, its wheels stand at a start figure that is NOT written (45 min, 5 km, 20 km for a ride, 1000 m, pulse 130): `Leave empty` / `Use 130`, one line under the wheels ("Not set yet. Turn the wheel, or tap Use 130. Until then Save leaves this empty."), and the line above Save says "… · average pulse stays empty" (identifier `pick-<id>-unset`). A stored effort outside 1–10 shows as "12 · not 1 to 10" with `Clear`.
- **Two devices.** Three devices that all change one session without meeting, with an Undo or Missed in between, can end on a result that depends on which two met first; all agree once they have met. Two devices changing one race result offline: the later Save wins as a whole. Skip of "How hard was it?" is per device.
- **Photos** stay on the device they were added on, with their order and adjustments (race photos too). For a tune-up race, Settings › Photos counts them among photos of a changed session; they still show and are exported.
- **Change** is not on Today's cards or the wide Month's small chips, and there is no Change for a whole week.
- **Two Key buttons on Today:** the week card keeps its own "Key" (`week-key`) beside the page's Key.
- **Words.** Some lines on the Mac still say "Tap" or "this phone". The HRV colour on Body (`BodyHues.swift`) is still teal. The new week line writes "4h 03m" where the usual week line writes "4h 3m".
- **Session page** keeps its own small "Not well" pill, which opens the same sheet.
- **Reminders** are not timed by the Tomorrow answer.
- **Is it working?** tells an indoor ride by words in its title or description; one without such a word is caught only by the 12 km/h rule.

## New in 2.54 (144) — the way back in pink, a phase card, an (i) for the Key, no morning question, a watch workout outside the plan (25 Dec 2026)

His asks from his first look at 2.53 on the iPhone (one screenshot of Today, 25 Dec 2026), his two picks by button the same morning ("Remove the question", "Offer it on Today"), and his pick "1, pink" from one picture of the real app with both colours by day and by night (`Triathlon Training/check-24-dec-2026/shots-254/today-254-choice.png` in his notes folder, not in this repository). Everything in this section wins over older sections where they differ.

### The way back's own colour (`Theme.wayBack`, `Theme.wayBackFill`)
- **Before:** the band "Back from illness · step k of n" on Today, its line, "Show steps", its five-part strip, the steps of The way back, the mark on the Today tab and the tag "Easy only" were all Today's green (`Theme.today`), the colour of done and of today. **Now:** they are pink — `Theme.wayBack` (= `Theme.body`, light `C21E6E`, dark `F472B6`) for words, lines, outlines and pale grounds (opacity 0.16 for the band, 0.13 and 0.20 for a step still to come and a step done), and `Theme.wayBackFill` (= `Theme.bodyFill`, light `C21E6E`, dark `B81868`) for what is filled and carries white. Pink says "still not full training". It is the Body tab's colour on purpose: health.
- **The band's mark** (`IllnessStatusArea.wayBackMark`, identifier `ill-step-icon` as before): the three rising bars (`icon-progress`, 22 points, white) on a round ground of 38 points in `wayBackFill`. Before: the step's own picture (walk, breathing, runner, bars, plan), 26 points, green, no ground. The mark is the same on every step; the steps keep their own pictures in the list of The way back (`ReturnLadderCard`).
- **The Today tab's mark** (`ill-tab-mark`): the bars, white on a pink pill, on every step of the way back; "Rest" on coral while resting, as before.
- **The way back's list** (`ReturnLadderCard`): heading, rim, step pictures, rings and ticks in pink; the step he is on is filled `wayBackFill` with white words by day and by night (before: green, with dark words at night).
- **The rest card** (coral, resting): the steps still to come in its strip have a pink outline (before green).
- **Unchanged, still green:** "I feel well again" on the way-back sheet's buttons, the card "Your way back after illness is done", the green tick line "well since …", every Done.
- For pictures: `AMSWS_LADDER=week2` shows step 4 of 5 ("Three quarters"), with nothing else tapped.

### The phase card on Today (`PhaseLine253`, `SeasonBar254` in `PhasesPage253.swift`; rules in `Phases253`)
- **Before:** one grey line of words under the title ("Base 2 · Aerobic development · on your way back · race in 29 weeks") and "Phases ›". **Now:** a card on the page's white ground (`Theme.surface`, corner 14), three rows: (1) `Phases253.todayHead` in bold — the phase's short name and what it is about ("Base 2 · Aerobic development"), or "Your plan starts …" before the plan — with "Phases ›" in the season's colour at the right; (2) the season as one bar, 10 points high: each phase as wide as its weeks, in its own colour (`Theme.phase(i, of: n)`), 2 points apart, and a dark line 3 points wide and 18 high on this week (`Phases253.placeInSeason`: the weeks before this phase plus the week in the phase, less a half, over all weeks; nil outside the plan, then no line); the bar shows only with two phases or more; (3) `Phases253.todayRest` in grey — the kind of week or the pause, and the race ("on your way back · race in 29 weeks").
- The two lines together say exactly what `todayLine` said (tested), so nothing is said that was not said before, and no figure is new. The dark line and the colours are the same signs as on the Phases page.
- The whole card is one button (identifier `today-phase-line` as before; its spoken label is the old line plus "Phases"); it opens the Phases page.

### An (i) for the Key (`KeyButton253`)
- **Before:** a small bordered button with the word "Key". **Now:** Apple's `info.circle` (title-2 size, about 22 points, at least 32 by 32 to tap) in the page's colour, in the same place on Today, Sessions (List, Week, Month, Year), a session, Progress and Body. VoiceOver says "Key"; the identifiers `key-open-<page>` are unchanged. The week card on Today keeps its own small "Bar key" (from 2.55 drawn as an (i), see below).
- **The Key of Today** (`KeyTable253`): the row "Six faces" is gone (`KeyMark.feelFaces` removed); new row `KeyMark.wayBack`, drawn as the pink round mark with the bars: "Pink, three rising bars — Back from illness: lighter days, not yet full training."; and the row `phaseColours` ("Blue to warm red — The phase: cool at the start, warm near the race.") is on Today's Key too, for the season bar.

### Not well, quiet
- **Before:** the button beside Today's title (`ill-not-well`) was pale coral with coral words. **Now:** the gear's grey (`Theme.settings`) for the thermometer and the words, on the same grey at opacity 0.14. His words: "I don't want the Not well button to pop (I only use it seldom)". It opens the same one sheet. Coral stays for the rest card and for alarm.

### No morning question on Today
- **Before:** Today asked "How do you feel?" each morning (six faces, then "Anything to add?", then a folded row "Feeling OK … Change"); when Magic Morning or Workout Companion had answered, Today showed "Feeling good — from Magic Morning" with a small Not well button. **Now:** none of it is drawn (`TodayView`: `FeelCard`, the neighbour's line and the grey "only records" line are no longer used; `MorningLine` keeps the weather and the night's figures). Not well beside the title is the one health control.
- **What is kept:** every earlier answer and its words stay in the diary and keep reaching the Coach, Your week, the month review and Load. An answer another app gives is still taken over into the diary (the neighbour rules are unchanged); it is only not shown on Today.
- **What follows:** this app writes no new answers, so over time: the Coach is told no morning word; "Your week" leaves out its feeling words; Progress › Load leaves out the row "Mornings" (it already hid itself with no answer in 14 days); the month review's tile "How you felt" and the first part of the month report ("How you felt each morning") are left out for a month with no answer (new; before: the tile said "No morning answers this month" and the report listed a dash per day; the report's heading is then "The sessions"). The suggestion of the morning no longer waits for an answer: it is made from 07:00, as it already was without one, or earlier when another app has answered. The days he answered "Not well" in the past still bound "well since" as in 2.53.
- **AMS Walk Through:** `WalkGlanceWriter` always writes `needsYou` false, so the Triathlon tile on Walk Through's Board never lights up for the question, and the detail line "How do you feel? Not answered yet" is never written.
- The code of the card (`FeelViews.swift`: `FeelCard`, `FaceMark`) and the rule `MorningQuestion` are left in place, unused by Today.

### A watch workout that is not in the plan (`Core/…/WatchExtra254.swift`, `App/Sources/WatchExtra254Today.swift`)
His pick "Offer it on Today". Before: since 2.53 the watch marked a run, ride or swim done only when the plan held a session for it that day; a workout outside the plan showed only on Body, as a plate "Not in your plan and not among your extras for this day.", until he added an extra workout by hand.
- **The offer** (one card on Today, right after the "Marked from Garmin" lines; `WatchExtra254TodayArea`, identifier `watch-extra`): `Your watch recorded a ride, 45m. It is not in your plan.` (yesterday's: `… a ride yesterday, 45m. …`), and two equally wide buttons, **Count it as an extra** (full green, `watch-extra-count`) and **Not this one** (outlined, `watch-extra-not`).
- **What is offered:** a Garmin workout of today or yesterday, at least 10 minutes, whose sport is swim, ride, run, strength, rowing, mobility or yoga; that matches no session of the plan and no extra by Body's own rule (`BodyTap`, so the plate on Body and the line on Today never disagree); that was not used by a 2.53 watch mark and is not about to bring a rested session back; and that he has not put away. Not offered: walks and hikes (Load already takes them from Health, they do not count as training, and the watch records one most days), "other", multisport, motorcycling; anything while the plan still lives in Excel or Dropbox. A Workout Companion strength extra hides the watch's strength workout. An extra he added by hand for the same day and sport hides every watch workout of that sport that day, whatever its length. **Known limit, on purpose:** a day that holds a planned session of a sport takes every watch workout of that sport, as on Body, so a second run on a day with a planned run is not offered (he adds it with Extra workout); a Brick or Race keeps all its legs. Offering it was built and taken back the same day (25 Dec 2026): the watch mark chooses its workout by length a moment later, so the planned run itself could be offered as "not in your plan", and a ride recorded on two devices would be offered twice.
- **Count it as an extra** writes an extra workout of that day into the plan: the day, the kind, Garmin's name for it, minutes, km, average pulse, "Counts as training" as its kind says, the note "From Garmin"; no effort. Its reference is `garmin-<the watch workout's id>`. Extras are joined across devices by reference, so two devices that both count the same workout end with ONE extra. The week card's extra time and Load pick it up like any other extra. A counted watch extra belongs to its own workout only, so a second ride of that day is still offered.
- **A day early** (`WatchExtra.nextDayWords`): when the plan holds a session of that sport, still open, on the day after the workout, the offer adds one line, `Tomorrow’s ride is still open in your plan.` (for yesterday's workout: `Today’s ride …`; identifier `watch-extra-next-day`). Only on the single offer, not in the list, and not while he rests ill (the plan's sessions are skipped then).
- **After it:** `Counted as an extra workout: Wed bike, 45m · 18.2 km · pulse 124.` with **Undo** (`watch-extra-undo`), on the day it was counted and only for a workout of today or yesterday (so an extra he changes a week later does not bring the line back), on every device. "Counted" is read from the extra's last-written mark: if he changes yesterday's counted extra today, the line and its Undo show again today, and Undo then removes the extra with that change. Undo removes the extra and the workout is not offered again. After that day there is no Undo on Today.
- **After Not this one** on the single offer (not in the list), on the device where it was tapped, until he leaves Today or the app, or a new offer appears: `Put away for good. If that was a slip, add it yourself with Extra workout in the week card.` (`watch-extra-put-away`).
- **Not this one** and **Undo** leave the plan's own "taken out" mark for that reference: a workout with that mark is never offered again, on any device. If one device says Not this one and another, still offline, counts it later, the later answer wins.
- **Several:** two or more offers are one line, `Your watch recorded 2 workouts that are not in your plan.` with **Show them** (`watch-extra-look`), which opens the list "From your watch" (Done closes it): each workout with its own two buttons, counted ones with Undo. Two or more counted: `Counted as extra workouts: 2 from your watch.`
- **When something fails:** a save that fails says `That could not be saved just now. Nothing was changed. Try again in a moment.` Garmin off, no key, no internet or a slow answer: no line and no error; the read is tried again after 2 minutes, otherwise every 10 (Settings › Connections says what is wrong with Garmin from its own morning read, not from this one). The words of a failed save go when the lines they stood under change. At the largest text sizes the two buttons stand one above the other.
- **While ill, resting or on the way back** the offer is made as on any day, with no comment and no advice. An extra never stands for a planned session: missed sessions stay gone.
- **Touched besides:** `GarminStrengthTick.run` starts the read first (a counted workout can no longer also mark a session added later), `GarminActivityReader.forget()`, `BodyTap` (the counted extra belongs to its own workout).
- **For pictures:** `AMSWS_WATCH_EXTRA=1` (an invented indoor ride of 45 minutes; with `AMSWS_HOME=app` the buttons really work), `=2` (the line for two), `=list` (the list open), `=counted` (shown only).
- **Tests:** `Core/Tests/WorkoutCoreTests/WatchExtra254Tests.swift` (14), `UITests/WatchExtra254UITests.swift` (4).
- **Known limits:** yesterday's offer goes away silently after that day; photos added to a counted extra are left behind by Undo; after Undo on one device another shows the existing notice "1 thing was taken out by … — see Safety copies"; no real Garmin answer and no real round between two devices through iCloud was tried.


### Signs, added and changed
- Pink band with three white rising bars, and the same small mark on the Today tab = back from illness, not yet full training. Pink tag "Easy only". (Before: green.)
- (i) at the top of a page = the Key of that page. (Before: the word Key.)
- Grey "Not well" with a thermometer = the one health button. (Before: pale coral.)
- The six faces are no longer shown anywhere on Today.
- The season's small bar on Today: the phases' colours, the dark line = this week (the same as on Phases).
- Known and said in Signs: the three rising bars stand for the way back (on the pink band and the Today tab) and, as before, for Progress (its tab) and, in 2.54 only, for step 4 "Three quarters" in The way back's list (2.55 gave it its own picture); pink is the Body tab's colour and the way back's. Both were his picks (25 Dec 2026).

### Also in this build (made after 2.53 was uploaded)
- `MenuWords` (`App/Sources/MenuWords.swift`): before iOS 27 a menu entry built with one of the app's drawn icons showed its words but did not exist for VoiceOver (found because GitHub's tests run on iOS 26). "Send it to somebody…" and "Ask the Coach" in a session's More, and "Take a photo" and "Choose from my photos" under Add photo, are words alone before iOS 27 and can be reached.
- Tests: `Season253Tests` compiles on Xcode 16.4; the night test of the iCloud page skips itself, with words, on a simulator that will not turn to night.

### Tests
- `Core/Tests/WorkoutCoreTests/Today254Tests.swift`: the card's two lines equal the old line; the mark's place; the Key of Today names the way back and no faces.
- Screen tests changed, not added: `WorkoutSyncUITests` (Today does not ask), `SuggestionUITests` (the Not well button without the faces), `NeighbourUITests` (Today says nothing about another app's answer); `FeelNote210UITests` removed.

### Known limits in 2.54
- How this works still shows the pictures of 2.52; the two numbered lines about the faces (parts "Today" and "The two questions") now say that Today no longer asks and that the picture is older. Pictures are redone after 31 December.
- The Settings page's line under Colours and shapes says "The (i) at the top of a page …" (before: "The Key button …").
- A device still on 2.53 or 2.34 does not know that a counted watch workout is taken: if a session of that sport is later added or moved to that day, the old device can mark it done from the same workout (extra and session both). Update every device.
- `HURT_FOLLOW`, the Coach's check-in and the rule book still read the diary's morning answers; with none, they behave as on a morning that was not answered.

## New in 2.55 (145) — today's workouts stand out, buttons under Not well, a quicker Phases page (25 Dec 2026)

What he said while he was led through 2.54 on his iPhone, step by step. Everything in this section wins over older sections where they differ.

### Today's workouts (`SessionCard`, `isToday`)
- **Before:** the same white card as on any day. **Now (his pick "Look 1: pale colour with a frame, and the workouts stay where they are now"):** a session of today that is still to do and is not rest (`standsOut`) has the line "TODAY · SPORT" (`Theme.todayInk`), its title in title-3 bold, a ground of the sport's colour at 0.16 over the surface and a frame of 2.5 points (`Theme.todayFrame`); a sport the app does not know is grey. The run's frame is a lighter green than Done's; Done has the tick and no pale ground. The title may take 5 lines. Done, missed and rest cards of today look as before. Only the cards on the page Today; the order of the page is unchanged. The tag "Easy only" stands in the sport's line inside the card, on a surface ground, and goes under it when the words are too big for one line (before: laid over the corner).

### Back from illness (`IllnessStatusView`, `ReturnLadderCard`)
- The band's title has the full width and wraps; before it was cut beside "Show steps".
- "Show steps" / "Hide steps" is a pink capsule with a chevron down / up (`Theme.wayBackFill`), in the title's row, no words. The whole band is still the button (`ill-status-band`); VoiceOver hears the hint "Shows the steps" / "Hides the steps".
- Step 4 "Three quarters" has the picture `icon-three-quarters` (AMS-Icons mark `triThreeQuarters`, revision `7d451df`), a circle three quarters round. Before: the three rising bars, which are the band's own mark.
- **Welcome back** (`BackPlan253`, `welcome(_:today:onWayBack:)`): while a way back runs the line leaves out the day number ("Today is day 1.", "Day 3 back."). Without a way back it counts as before.

### The key of the week's bars
- The button `week-key` beside This week is `info.circle`, filled while the key is open (title-2, 32 by 32); VoiceOver says "Bar key" / "Hide bar key". Before: a small button with the words.

### Not well (`NotWellPlate`)
- Opens at full height (`.large` only); before at half height, where "When to see a doctor" was cut.
- Each choice is a framed button with a white sign on a filled round of 42 points: Rest today = moon, blue; I am ill / Illness = thermometer, the illness coral (`Theme.illInk`, round `C4502A`); The illness (cold) is back = circling arrow, the same coral; Just not right yet = hourglass, pink; I said it too early = arrow bent back, pink; When to see a doctor = stethoscope, red. A chevron at the right = opens a page (Illness, doctor); none = the tap acts at once. What each choice does, its words and its identifiers are unchanged.

### Speed (`QuickDay` in `Xlsx.swift`)
- `parseDayKey`, `dayKey`, `PlanView.addDays` and `PlanView.weekStart` read a plain key ("2026-12-25", years 1600 to 9999) with whole-number sums instead of a pattern search and the calendar. Anything else goes the old way, so what is accepted and refused has not changed. `SeasonNow253.weeks` walks the plan once instead of once per week.
- Measured on the iPhone 17 Pro simulator with an invented plan of 44 weeks and 440 rows: the Phases page's figures 743 ms before, 4.6 ms now; 420 week starts 33 ms before, 0.27 ms now. Not measured on a real phone.

### Tests
- `Core/Tests/WorkoutCoreTests/QuickDay255Tests.swift` (the quick sums equal the calendar for every day of 1999 to 2041 and samples from 1601 to 2500), `Welcome255Tests.swift`; `UITests/Band255UITests.swift`.

### Known limits in 2.55
- How this works still shows older pictures; they are redone after 31 December.

## New in 2.56 (146) — Not well asks only which days he is sick; a tidier Today (25 Dec 2026)

His words after the guided try of 2.55: "You shall never ask what's wrong with me. Only ask which day I'm sick and when I'm back." His pick "Days only": when he is back the plan goes on in full. Everything in this section wins over older sections where they differ; every older section about kinds of illness, the steps back (the ladder, the pink band), Rest today, the Stop sign and "When to see a doctor" no longer applies.

### Being sick is a break (`Sick256` in Core, `Sick256Views` in the app)
- A sick stretch is a `TrainingBreak` of kind `.ill` with the id `sick|<first day>`, kept in `keep.breaks` (pause.json) like the breaks he enters himself, so it syncs through iCloud and shows on the Breaks page. The same id on two devices is one break; the later stamp stands.
- The app never ends or shortens a sick break (`Breaks253.settled` skips `sick|…`, `Sick256.isSick`): only I am back, Change days or the last day he set. A session done on a sick day stays done and the card stays. An end made by a device still on 2.55 is undone at every refresh and meeting with iCloud (`Sick256.unended`): running again, `auto` + 1, `endedBy` kept so that 2.55 leaves it alone.
- The word shown for the kind is **Sick** (before: Ill): on session cards of break days, in break labels ("Sick · 2–23 Dec"), in the Key.

### The page Not well (`not-well` → `sick-page`)
- Cancel in the bar (`sick-cancel`; Escape on the Mac). The one Save is the coral button at the foot (Return on the Mac).
- **First sick day:** Today (chosen at first) · Yesterday · Pick a day (`sick-first-today`, `-yesterday`, `-pick`; a graphical picker `sick-first-date`, never after today).
- **Last sick day:** Today · I don't know yet (chosen at first, his word) · Pick a day (`sick-last-today`, `-open`, `-pick`; picker `sick-last-date`, never before the first day, may lie in the future).
- One line (`sick-line`): "No training on these days. Nothing counts as missed."
- The coral button at the foot (`sick-save`, `Theme.ill`, white words) says what it does: "Save: sick today", "Save: sick from today", "Save: sick from yesterday", "Save: sick 24–26 Dec".
- Nothing else is on the page: no kinds of illness, no symptoms, no Rest today, no When to see a doctor.
- The grey Not well button stands on Today only and is hidden while a sick break runs; then Change days is the one door.

### Today while he is sick (`sick-card`)
- A card on `Theme.illSurface` with words in `Theme.illInk`: "Sick since Fri 25 Dec" (`sick-card-title`) and "Day N. [Last sick day: Sat 27 Dec. ]Training is paused. Nothing counts as missed." (`sick-card-line`).
- Two equal buttons: **I am back** (`sick-back`, green `Theme.today`, white words) and **Change days** (`sick-change`, coral outline), shown only where the plan lives. Change days opens the page filled in; saving replaces every sick break that shares a day with the one opened. A failed write keeps the page open with "Could not save. Try again." (`sick-save-failed`; on the card `sick-card-failed`) and shows nothing that is not on disk.
- A last sick day set ahead: the days up to it (60 at most) are drawn as paused, cards and week bars grey with the word Sick, and Tomorrow says "Sick: training is paused" (`Sick256.daysAhead`); no counted figure reads them.
- On the Breaks page, Change on a `sick|…` row opens the Not well page; Remove is unchanged. The block of older illnesses is headed "Illnesses from before version 2.56".
- Session cards of sick days look as on any break (grey, the word Sick, no Done). The week card and Tomorrow stay visible. The Today tab carries a small coral mark "Sick" (`sick-tab-mark`).
- While sick: no suggestion cards (an open one is put away), no "still sore" question, no reminders, the phase line says "sick, training paused", and the Coach is told "sick, training paused; plan goes on in full when back".

### I am back
- The break ends yesterday; a break that began today is removed, so today is a training day again. `said["sickback|<today>"]` is stored and Today shows "Welcome back. Your plan goes on from today." (`sick-welcome-back`) for that day; also on the day after a last sick day he set himself. I am back ends every sick break that covers today. The mark is stamped 1 second after the tap; after every meeting with iCloud `Sick256.heldBack` ends each sick break covering that day whose stamp is older than the mark, and a Save or Change days made after it stands (it relies on the devices' clocks).
- **After sick days nothing is ever made lighter.** `RuleBookInput.sickDays` stops `BackPlan253` (Welcome back with lighter days, and the question "What was it?") for days away that END in sick days: fewer than 4 days between his last sick day in them and their end (`Sick256.endsInSickDays`). Sick at the start of a long gap: Welcome back works as for any gap, and the days away then begin the day after the last sick day (`Return253.sickUntil`): their count, the span shown, the passed sessions and the lighter set are measured from there, so sick days add nothing.

### Removed
- `NotWellPlate`, Rest today, I am ill / `IllnessView` with the kinds of illness, The illness is back, Just not right yet, I said it too early, `StopSignView` ("When to see a doctor") and each of its doors (the Not well sheet, a session's More menu, "Open" on the paused line, the Niggles card's doctor line), the pink band `IllnessStatusView`, `ReturnLadderCard`, Core `ReturnLadder`, the Easy only tag, the illness suggestion card (rule book section 5), the card "Ill close to the race", Progress's row and pages "Your way back".
- Still there: the Coach answers a medical question with "That is a question for a doctor." That is the Coach declining, not the removed page.
- "Zones are old" now reads sick breaks of 14 days or more.

### Old data and older devices (`Sick256.takeOver`, `Sick256.setsToTakeBack`)
- Once iCloud has caught up (or is off for good), and at every meeting with iCloud, never from the local file alone, old illness taps are turned into a break once and cleared, with a stamp so that older devices take the clearing over. Still ill → a running break `sick|<first ill day>`. Already well → a closed break `ill|<day>` as the list showed it, ending yesterday at the latest. A Stop sign tap → nothing. No running break is made where a break already names the first ill day. A later "well" from an older device removes the open `sick|<same first day>` unless he changed it afterwards. While old still-ill taps wait to be taken over they read as a running sick break everywhere (`Sick256.waiting`): the coral card "Sick since <first ill day>", the rule book says sick. I am back, Change days or Save take them over on the spot. Only a break of kind Sick over the first ill day stops the take-over from making a running break; Travel or Other does not.
- A way back that was running ends. Lighter days an older version made (`ill|…`, `tests|…`, and `away|…` whose days away ended in sick days) are undone from today on, through the existing Undo path: only with iCloud caught up, never a set he asked for himself (`said["asked|<set>"]`, written from 2.56 on), and said once on Today: "Your plan is back in full. The lighter days from before are taken back." (`sick-taken-back`). Old files still decode.
- Limits: a device still on 2.55 or 2.34 can show its ladder and make lighter days until it is updated. Changes he took from an illness suggestion card before 2.53 are not undone.

### Today, his graphical asks
- **Morning numbers** (`MorningCard256`; `morning-garmin` when Garmin's numbers show, a tap opens the page; else `morning-line`): a white card under the title, above the sick card and the phase card. Equal columns HRV · Sleep · Pulse · Battery, the figure in title-3 bold, its name under it, the difference from his normal in brackets in its colour. With no normal yet one line "Your normal: in N days". Nothing is drawn without numbers. Before: one grey line under the session card. The weather line stays under the session card.
- **Phase card** (until 2.65; since 2.66 a grey (i))**:** the words "Phases ›" are a filled pill of 44 by 22 with a white chevron to the right, in the card's top right corner (`Theme.seasonFill`, by night `C2570A`); the heading is one line.
- **Session cards** (`CardWords256.title / why / facts`): the sport is said once. A title that starts with the sport's own name and a colon loses it ("Mobility: hips…" → "Hips…"); a Why line that starts with the sport and a dash loses it. Stored titles are unchanged. The pills "30m" and "Easy" are one plain grey line "30m · Easy" (`session-facts`; the app's usual form, "1h 15m"), on every session card.
- The (i) beside Today's title: title-2 → title-3; the tap area stays 32 by 32.
- **This week:** "+ Extra workout" in subheadline, in the card's top right corner, less padding in the head.
- `PassedLine253` ("N sessions passed while you were away") is gone from Today; the page "While you were away" keeps its own line.
- `Theme.bg` by day `f6f7f9` → `eceff3`; by night unchanged.
- `Theme.sportHex` for a sport the app does not know: teal `22d3ee` → slate `64748b` (the lighter slate by night).

### Debug switches for pictures
- New: `AMSWS_NOTWELL=1` (the page), `AMSWS_SICK=<day number>` (the card), `AMSWS_SICK=back` (the welcome line). Gone: `AMSWS_LADDER*`, `AMSWS_STOP`, `AMSWS_ILL`, `AMSWS_ILL_RACE`, `AMSWS_BACK=step`, `AMSWS_SUGGEST=ill`.

### How it works
- The parts "ill", "notwell", "waylength" and "illrace" are removed; "Not well" is rewritten and has no picture until the guide round after 31 December; Signs has the coral card and mark, the green I am back, the Welcome back line, the orange pill and the grey facts line, "Full-colour button: the main step on that screen; green everywhere, coral on the Not well page" and "Coral: you are sick".

### Tests
- `Core/Tests/WorkoutCoreTests/Sick256Tests.swift`, `CardWords256` tests; `UITests/Sick256UITests.swift` (Not well → Save → card → I am back). Removed with their features: WayBack243, IllnessFlow248, Ill249, IllnessGate253, CoachBreak253, Welcome255 tests.

## New in 2.57 (147) — photo buttons on the workout's own page (25 Dec 2026)

- **Why:** he could not find where to add, rearrange or remove photos. From 1.1 (50) to 2.56 `PhotoStrip(canAdd: true)` was only in `LogFormView`, `ExtraFormView` and the race result form; the pages themselves only showed photos.
- **Session page** (`SessionView`): `PhotoStrip(canAdd:)` is true for every sport but rest, done or not, also when the plan cannot be logged from here (photos are the device's own). It sits under What you did and the notes, above `SessionNotesBlock` and `DoneSessionGarmin`; before, it was the last thing on the page.
- **Extra workout page** (`ExtraDetailView`): `canAdd: true`. The forms keep their strip.
- **Hint** `photo-tap-hint`, shown when the strip can add and has a photo: "Tap a photo to see it big, adjust it or remove it."
- **`PhotoStore.add`** returns nil, and takes the picture back, when `index.json` could not be written; the strip then says the photo was left out or could not be saved.
- Photos still stay on the device they were added on.
- **Swap** (`PhotoMatch.belongs(nameHolds:)`): a photo added while the plan lives in the app carries `named = true`. While its session (same name, same sport) is in the plan, the photo is that session's alone; the match by day is not used. Older photos, and photos whose session is gone or changed sport, match as before. Limit: an older photo can still show on both sessions after a swap.
- **Adding…** on the button while photos are read; the button waits. The Space key does not mark the session done while the camera, picker, viewer or order page is open.
- When `index.json` could not be read, the strip says so.
- Test: `Photo253UITests` opens Photo order from the session page, checks Add photo and Change order, and removes one photo.
- **Landing spot** (`photo-landing`, his ask 25 Dec): wherever `PhotoStrip` can add, its content sits in a dashed frame that is one drop area (`onDrop`: pictures and file addresses are added, at most 12 a drop; films and links are accepted only to say they were left out). Held over: solid thicker edge, green ground, "Let go to add". Reading starts inside the drop (`PhotoDrop.start`); the photos are kept one after the other in the order dropped, through the same path as the picker. A drop while others are still being read is refused with a line.
- **Log form:** the landing spot is right after the four figures (time, distance, pulse, effort), above the other boxes; before, below them.
- **New extra:** the form has the landing spot too. Photos wait under `extra:draft` (`PhotoOwner.draft`); `Store.logExtra(_:takesDraftPhotos:)` hands them to the saved extra. Cancel asks first and then removes them; the form cannot be swiped away while photos load or wait. If the app is ended before Save, they are there again in the next new extra's form.
- **While photos load** Save in a form says "Your photos are still being added. Press Save again in a moment." At most 12 per drop, the rest is said; a photo that does not arrive within two minutes, a video or a link is left out and said. Shrinking runs off the main thread.
- Known limit (older): two extras of the same day, activity and length share one name, so they share their photos.
- Debug switch `AMSWS_PHOTO_DROP=1`: two invented pictures arrive as if dropped.

### The workout page's More (his seven points, 25 Dec 2026)
- **Edit the session** → a round grey pen beside the title (`session-change`, whenever `canChangePlan`), opening `SessionEditView`. The pen beside What you did (`session-adjust`) still opens the log form. One meaning for both: it changes what it stands beside.
- **This block** → a filled orange pill with the block's name and a chevron in the pills row (`session-block-intro`), opening `BlockIntroSheet`; the plain phase pill shows only when its words differ or there is no block.
- **Gone from this page:** Repeat…, Save as favourite, Send it to somebody…, Ask the Coach. Favourites already saved stay in Settings and as tiles on New session.
- **Stays in More:** drill cards, Pool card, Swim video check, No-gym version, Open Workout Companion, Not done after all. With none of these, More is not shown (`hasMore`).
- **"Marked done" line** (his ask with a screenshot): no longer shown on Today or on the session's page (`TodayActionsArea`, `SessionActionLine` leave `.done` out); the action is still recorded. The way back is Not done after all in More. All other action lines stay; a line with nothing after its words no longer ends in " · ".
- **Texts removed from Today** (his ask): `TodayNext.changed` ("Next: Undo stays here until midnight…", also on the next-week card), `Sick256.takenBackWords` ("Your plan is back in full…"; the lighter days are still taken back), and every line under When? in the Tomorrow card.
- **Five-sports button** (his ask): in the week card, "Show sports / Hide sports" with a chevron → a capsule with the marks of `Disciplines.five` (22 pt, 5 apart, each in its sport's colour); open = a green frame. Identifier `week-sports-toggle`; VoiceOver still says Show sports / Hide sports.
- **Order of sports** (his ask), everywhere they are listed: swim, bike, run, mobility, strength, then the rest (`Disciplines.five`, `Extras.defaultActivities`, `DoneTable.Sport`, `Routes31.sports`, `LookBack253.builtOrder`, `PlanOverview.bySport` — by order, no longer by planned time). `Disciplines.all`, the order words in a plan are matched in, and `WeekShape.sports`, the stored week, keep their old order on purpose.
- **Bike, never ride** (his ask): all the app's own texts. Names stored in the plan ("Long ride: steady") stay as stored and are shown through `BikeWord.shown` (`String.bikeWords`): ride → bike, rides → bike sessions, riding → biking. The rules read "long ride" and "long bike" alike. The edit form shows bike and saves an untouched name as it was. New plans and the Thursday sessions are still stored with the old words, so older versions on other devices know them.

## New in 2.63 (154) — his four findings on 2.62 (26 Dec 2026)
- **A day opens as a page** (`DayPage263`, route `DayRoute263`): a tap anywhere in a day's column of This week (`week-day-<day>`, `WeekDayTap263`, replaces `WeekDayTap261`) pushes `day-page`, titled with the long date: every planned session as a card (`day-session-<day>-<sport>`), then "Extra, outside the plan" with the extras; a tap on a card opens it, photos can be dropped on it. The time and zone (or what he did) stand on the card's top line (`SessionCard.factsOnTop`). A rest day or a day with nothing opens too (`day-rest`). A bar in the column no longer opens its own session.
- **Sports button** (`week-sports-toggle`): always the five of `Disciplines.five`, 22 pt; grey, or the sport's colour once it was done this week, in the plan or as an extra (`WeekSports258.performed`; a brick is bike and run, a race swim, bike and run, yoga mobility). In a week with nothing to unfold the marks stand there without a button. Padding 9 / 3 pt (was 14 / 9).
- **When tomorrow** (`TomorrowWhenRow253`): three icons at the right of the Tomorrow heading, under it where the row is too narrow: cup, sun, lamp (`tomorrow-when-morning/-midday/-evening`), 26 pt high, 34 pt wide, finger room 38 pt. The chosen one is filled and the heading says it ("Tomorrow morning"; the date goes where there is no room), so the icons never move; a second tap takes it back. "When?" is gone in sight; VoiceOver says the words. When a newer version keeps the answer, a line under the heading says so (`tomorrow-when-newer`).
- **Tomorrow card:** padding 8 (was 12), rows 8 / 5 (was 10 / 8), 6 between.
- **Not well** (`NotWellFoot`): small capsule at the right with the thermometer alone (his pick, 3 of 10; VoiceOver says Not well), 38 × 28 pt, white on the sick card's coral (C4502A, day and night; his pick, 1 of 4).
- **This week card:** padding 8 (was 16), parts 8 apart (was 12); + Extra workout 28 pt high, 9 pt at the sides, words as before (`today-add-extra`).
- **Key of Today:** new marks `dayPart` (cup, sun, lamp) and `notWell` (coral button, thermometer).
- Tests: `Photo258Tests` (performed), `Pick261UITests` (a day's page, a rest day), `Season253UITests` (small, beside the heading).

## New in 2.62 (153) — his findings on 2.61 (26 Dec 2026)
- **Morning numbers** (`MorningCard256`, `part`): `.row` in Today's title row between the app icon (until 2.67 the word "Today") and the (i): name (footnote) above figure (headline) with the difference from normal in brackets; one VoiceOver element `morning-garmin` / `morning-line`, a tap opens the morning numbers page (Garmin's only). `.lines` under the title row only with something to say: "Your normal: in n days", older numbers (`morning-dot`), "from iPhone" (`morning-from-iphone`). `.card`, the 2.60 card, is used when the text size is above xLarge or the plan does not live in the app (the row then carries the plan or Dropbox button).
- **Weather** (`TodayWeatherCard`): icon and figure side by side, all on one line (two by two where that is too wide); no Air, Wind, Rain, Sunset, Sunrise or Feels in sight. VoiceOver still says them, the feels-like degrees too. Key of Today: new mark `weather`.
- **Marked from Garmin**: gone from Today (line, summary line and list). `GarminMarkLine262` on the session's page: "Marked from Garmin" + Undo (`session-garmin-undo`, `Store.notDone`) on the day the mark was made, by this device's clock; later More › Not done after all. It replaces "Marked from …" (`NeighbourDoneLine`) there; on Today that line shows only as the offer "Log it". Since yesterday leaves out today's sessions. "How hard was it?" stays on Today.
- **Tomorrow** (`TomorrowCard262`, replaces `TomorrowLine251`): pale blue card, heading "Tomorrow" with the day (`tomorrow-line`), one row per session (`today-session-<day>-<sport>`): sport mark, sport, planned time and zone, title (2 lines), up to 2 photos, chevron or the done tick; a tap opens the session; photos can be dropped on it. Rest day: one row. A sick day he set: the words, sessions grey, no When?. Nothing folds; `today251.tomorrowOpen` is no longer read.
- Tests: `Today250UITests` (its scrolling now brings a thing clear of the bottom bar: on GitHub a tap on "2 more notes" had landed on the Today tab), `Record253UITests`, `GarminTick217UITests`, `GarminMorningUITests`, `TodayRound28UITests`.

## New in 2.61 (152) — his eight picks of ten ideas (26 Dec 2026)

### A workout's page (`SessionView`)
- `footBar`: a bottom safe-area bar with `session-done-as-planned`, `session-log-details` and `session-missed`; shown while the session is not done, logging is possible and it is no rest day. Change and More stay on the page under the plan's text. The keyboard's Space still means Mark done while nothing lies over the page.
- Order of a session still to do: head, Why, facts, the plan's text, Change and More, today's line(s), photos. Order of a done session: head, What you did (`figuresBlock`), pulse line, strength lines, Fill from Garmin / pen / More, today's line(s), How hard was it, note, photos, notes block, Garmin, then `session-plan-fold` ("The plan", folded each time the page opens) with Why, the facts and the plan's text (`planTop`, `planText`).
- After his own Mark done or saved log the page scrolls to `page-top`; when it becomes missed, to `session-action`.
- Debug switch `AMSWS_PLAN_OPEN`: the plan unfolded.

### Missed in one tap, with Undo
- `Store.markMissed(_:note:)` without a question. `TodayActions.hasUndo(.missed)` is true; the Undo shows while the session is still marked missed. "Marked missed" as a heading (`session-marked-missed`) shows only when today's line does not say it.
- `LogEntry.notMissed` (with `notDone` too when he had taken the session back before, `TodayActions.closedDetail`) → `PlanBook.takeBackMissed` → `Plan.unmissed`: no result stays, so the session is open for the watch again; only a note stays, then with the taken-back mark, since a note alone reads as a log. The log's mark is set to now, so the Undo wins on his other devices over the older Missed. In Excel the row's result cells are emptied. A mark still waiting on the device is dropped from the waiting list. `stampWithdrawn` keeps the time of the Undo (as the time the taken-back mark was emptied): the session counts as never logged for the watch (`PlanBook.everLogged`), an undone Missed never beats a log made on another device meanwhile, and an old copy of that Missed never comes back. The lines the Missed had replaced (Moved, Swapped …) come back with its Undo. Missed from a notification opens the session's page.

### Today
- Done card (`SessionCard`, `isToday`): `CardWords256.done`, "36m · 6.1 km · 138 bpm", only what was recorded; no Why, no Last time.
- Week line (`WeekLine250.words(done:planned:)`): "1h 15m of 3h 40m". The words "less than / more than / as planned" are gone from Today (Progress keeps its own).
- `WeekDayTap261`: each day column with a session or an extra is a button `week-day-<day>` that opens the first one; a block opens its own.

### Elsewhere
- Settings › Favourite sessions (`settings-favourites`) only with at least one favourite.
- `SideRow`: today, plan, progress, body, coach, settings; Command 1 to 6 follow.
- Tests: `Pick261Tests` (12, every step through the real save, `stamped(after:)`), `Pick261UITests` (3).

## New in 2.60 (151) — seven look changes on Today (26 Dec 2026)
His numbered list on a screenshot of 2.58.1; the look approved from a drawing.
- **Not well** (`NotWellFoot`): full width, grey, the last thing on Today. Hidden while he is sick (the coral card stays at the top; after Save the page scrolls up to it).
- **Morning card** (`MorningCard256`): HRV, Pulse, Battery; name above figure, aligned left. No Sleep; the page a tap opens still has it. With sleep as the only number there is no card.
- **Today's own card** (`SessionCard`, `isToday`): length and intensity at the right of the top line "TODAY · RUN"; under it when they do not fit. All other cards keep them at the foot.
- **Mark done** left Today's cards; it stays on the session's page (and in the Home Screen menu).
- **Weather** (`TodayWeatherCard`, was `TodayWeatherLine`): a card with Air (or "Feels n°" at 3° or more apart), Wind in m/s, Rain ("Dry", or the hours with 40 % or more, first to last: "14–16 h", a single one "15:00") and Sunset (Sunrise before dawn; nothing after dark). Two by two at accessibility text sizes. Icons: thermometer.sun, wind, drop, sunset / sunrise. `WeatherLine.facts` gives the figures.
- **What he did · Undo:** no longer on Today. `SessionActionLine` on the session's page shows moved, swapped, missed, not done, and now also a taken card ("Changed your plan: …") on the page of every session its changes touched; Undo takes all of that card's changes back. If the Undo cannot be done, the reason is said there. A taken card with no session left to open (gone, or a rest day) keeps its line on Today (`TodayActions.leftOnToday`), and so does a session that is a rest day again. The card's line stands beside the session's own line and is never hidden by a newer mark (`TodayActions.lines`). "You kept your plan" shows nowhere.
- **Photos on cards:** the row they stand in is at least as tall as they are, so no words run under them (Today, extras, tomorrow, Sessions).
- Tests: `Today260Tests`; the screen tests of Today, Not well, suggestions and photos follow.

## New in 2.59 (150) — Tri Glossary merged in (26 Dec 2026)
- His pick of 26 Dec 2026 (review of 16 quiet apps): Tri Glossary → merged into this app; his pick the same day for the place: Settings. The web app (marsch124/triathlon-glossary, 3.4) is NOT changed or removed by this release.
- **Terms:** all 450 built-in terms of web 3.4, word for word (name, what an abbreviation stands for, explanation, category), in `Core/…/GlossaryData259.swift`, made by a script from the web page: its main list `TRIATHLON_TERMS` (432) + its second list `EXTRA` (18) + the example lines of `ENRICH` and `EXTRA` (9 terms, "Used like: …"). 13 categories: General 10, Racing 57, Swim 48, Bike 57, Run 41, Training 26, Physiology 16, Gear 39, Nutrition 8, Strength 41, Workout 29, Ultra 40, Longevity 38 = 450. 59 terms have a spelled-out form.
- **Where:** Settings › This app › Glossary (`settings-glossary`), under How this works, above The course. A pushed page (`GlossaryPage259.swift`), nothing to save, so no Cancel/Save.
- **Page:** search field and chip row stay pinned at the top; under them the count line ("450 terms", "12 of 450 terms", "No term fits") and the terms, each a card: name in its category's colour, category tag (under the name at accessibility text sizes), spelled-out form, explanation, example in grey italics. On iPad and Mac the column is at most 680 points wide.
- **Copy:** hold a card (Mac: right-click) › Copy puts "Name (spelled-out form)", explanation and example on the clipboard.
- **Order:** A to Z, capitals and accents ignored.
- **Search (`Glossary.find`):** every word typed must be found in the name, spelled-out form, explanation, example or category. Order of hits: name equals the search → name starts with it → all words in the name → all words in name + spelled-out form → the rest; inside a group A to Z. Empty search = all terms of the chosen category. Any white space separates words; only the first 200 letters and the first 8 different words count; a typed hyphen also finds a long dash ("run-bike-run"). A new search or category scrolls the list to its top.
- **Chips:** All + 13 categories with their counts; one at a time; tapping the chosen one goes back to All. No hit inside a category offers "Search all categories".
- **Colours (`GlossaryLook`):** one per category, by day and by night, each at least 4.5:1 against its ground; they only tell categories apart (Swim, Bike, Run and Strength follow the sports' colours; the others share hues with other parts of the app without meaning them). No teal, no red or coral.
- **Data:** the terms are part of the app; nothing is stored, synced or sent. Works offline.
- **Not brought across (web-only):** favourites, quiz, own and edited terms (they live in the browser's storage of each device and could not be read), the web links on 17 terms, related terms, random term, backup, share, the reference pages.
- DEBUG: `AMSWS_GLOSSARY=1` opens the page, `AMSWS_GLOSSARY=<words>` with a search; `AMSWS_SCROLL=thisapp` opens Settings at This app.
- Tests: `Glossary259Tests` (count 450, every category's count, examples, search, count words), `Glossary259UITests` (row → page → search → chip → no hit).

## New in 2.58.1 (149) — a dropped photo that does not come across (26 Dec 2026)
- His finding on 2.58, iPhone: green frame, let go, nothing added. Not repeated on simulators (iOS 26.5 and 27.0; plain, HEIC and Live Photo all arrive). Suspected: the original is only in iCloud.
- `PhotoDrop.start`: every offered image type is asked for as a file inside the drop; the first that opens as a picture wins. When all files fail: as bytes, then a file address. Nothing after 120 s = it did not come.
- A photo that did not come: "1 photo did not come. Open it in Photos, then drag it again" (on a card 12 s; in the Photos area also "Or use Add photo."). Anything else that fails keeps "could not be read or saved and was left out".
- The last 20 dropped photos are noted on the device and in `Sync/photo-drops-<device>.txt` of his iCloud folder, from the moment of letting go: time, model, iOS, build, types, seconds, sizes, error domain and number. No picture, name, path or workout. Older versions ignore the file.

## New in 2.58 (148) — training photos on all his devices (26 Dec 2026)

### Photos in iCloud (`PhotoCloud258.swift`, `PhotoDoc258.swift`, `Photos.swift`)
- **In the app's iCloud folder:** `Sync/photos.json` (the list) and `Photos/<SHA-256>.jpg` (the pictures, named by their content, never written over). Untouched originals of cropped or turned photos travel too.
- **Each device keeps every photo in its own folder** (`Application Support/photos/`), as before, plus `shared.json`: what the devices last agreed on, removals included.
- **A record** has three groups, each with its own time stamp: place (workout), picture, order. Per group the newest wins. A removal wins for good. Merging is commutative, associative and idempotent.
- **A meeting:** read and join the list (conflict copies included) → send up the pictures iCloud lacks → write the list → take it over here → fetch the pictures this device lacks, newest workouts first → clear away the pictures of removed photos only. A picture is taken only if its SHA-256 is its name.
- **When:** at the end of each of the plan's meetings (only when this device is a member and the plan has no problem), a second after a photo changed here, when pictures move in iCloud, and when the app goes to the background. It runs beside the plan's sync, never inside it.
- **Never lost:** a missing list or picture in iCloud is never read as "removed"; it is sent up again. A list from a newer app version is not touched ("Update this app: your photos come from a newer version."). An unreadable list is parked, then written afresh from this device.
- **Never doubled:** the very same picture on the same workout under two names becomes one (the older stays). Two copies that differ in their bytes stay two.
- Photos of a new extra not saved yet (`extra:draft`) stay on the device until Save.
- 2.57 and older ignore the new files; such a device brings its photos along once it is updated.
- Removing says "It goes from all your devices." while the photos are shared, else "It is the only copy." Remove all names every photo, also those still on their way to this device.
- iCloud full: the Photos line says so. While something is open it is tried again after 20 s, then ever later, up to 5 minutes.

### A photo onto a workout's card (`takesPhotos`, `PhotoPages258.swift`)
- Cards on Today (today, extras, tomorrow), the Sessions list, the phone's Week and Month rows, the week board and the month grid take pictures and picture files. At most 12 a drop. Rest days take none. Held over: a green frame and "Let go to add"; then "Adding…", then "N photos added" or what was left out.
- On the week board and in the month a card also passes a dragged workout on to its day (`CardDrop258`).

### Photos from this workout (`WorkoutShots258`)
- In Log details, inside the Photos area. "Show photos from this workout" (`shots-show`) asks for the Photos permission; once allowed, the photos show at once.
- Window: 15 minutes before to 15 minutes after the workout, by Garmin's start and length, else Apple Health's; nothing found or no time known: the whole day, headed "Taken that day". Screenshots are left out. A photo already added (same moment; by the whole second when the time comes from the picture) is not offered. Photos added before 2.58 carry no time, so they are offered again; the very same picture is still kept once.
- Refused, or only some photos allowed: a line says so, with Open settings.
- `NSPhotoLibraryUsageDescription` is new.

### All training photos (`PhotosPage258`)
- From Progress › Photos (`progress-photos`) and Settings › Photos › See all (`photos-see-all`). Months newest first; under each photo the sport's dot, the day and the workout. A tap opens the session, the extra or the race result; a photo whose workout is gone opens by itself, with a grey dot and "No workout".
- Small pictures are made off the main thread and kept in memory (400 at most).

### This week's sports
- `week-sports-toggle` shows the sports with a session this week, in the one order. Pale (35 %) until all sessions of the sport this week are done, then full colour. A brick counts for bike and run. Sessions on days of a break do not count. A week without sessions shows all five, pale.

### Needless texts
- 77 explaining lines he starred are removed; 40 he did not star stay. The week card's "Next:" line (2.51) is among them.

### Tests
- `Photo258Tests` (9). `Photo258UITests`: two devices through a plain folder, Log details, a real drop on Today's card, and on iPad a photo and a workout dropped on the week board.
- Debug switches: `AMSWS_PHOTO_NONE`, `AMSWS_WORKOUT_SHOTS`, `AMSWS_DRAG_PHOTO`, `AMSWS_PHOTOS_PAGE`.

## New in 2.64 (155) — hardening (27 Dec 2026)
No new feature and no change of look. Found by attacking the app: bad numbers, no internet, iCloud slow or refusing, a full device, two devices at once.

### Saving
- `SaveTrouble264` / `SaveTroubleCard264` (`save-trouble`): "Not saved yet" at the top of Today while a log, the diary, breaks and answers, or the Coach chat could not be written; tried again every 20 seconds while the app is open; gone once written.
- `Store.open`: a plan file that is there but cannot be read (three tries) leaves everything as it is, phase `.failed`, and is read again at the next `refresh`; still not after 20 seconds with the device unlocked, the safety copy is used. The safety copy is put in only when the damaged file has been moved aside.
- `makeHome` copies the old plan aside and then replaces it in one step.
- Gear photos are drawn smaller (900 to 300 px, quality 0.7 to 0.35) until they are at most 44 000 bytes: the shelf takes 64 KB as text.

### iCloud
- A test entry taken back is marked "test:<name>" in the plan's `removed` list; the merge leaves it out on every device. Such names are never used again.
- Undo of a move keeps its move record with `from` == `to`; it counts nowhere and beats iCloud's older record.
- A write that failed four times over more than three minutes: "Your last changes could not be put into iCloud from this <device>…".
- A file from iCloud that cannot be read is parked once, not at every meeting.

### Reminders, weather, Garmin, Health, Coach
- `replan` lays the new reminders over the old by name and removes only those no longer wanted; nothing is removed before the plan is ready. The notification answers are given on the main thread.
- `PlaceAsker264`: the location is asked on its own thread; 12 seconds for the place, 60 for iOS's question, 75 at most in all. No answer: the last rounded place, kept on the device for 12 hours (`weather.lastPlace`).
- Garmin: 429 and 5xx at the sign-in and at file downloads are "busy"; a web page is not a pass; 120 seconds at most per call; an activity whose file failed shows its laps and is not kept; outdoor sessions kept without a map before 2.64 are asked for once more. `GarminStrengthTick` runs in its own task; cut off is not "no answer".
- Health: when a day cannot be read, the shared workouts list stays as it was.
- Coach: a call cut off after the whole question was sent is booked at the cautious estimate; background time is asked for.
- Keys that arrive from another device are looked for when the app comes to the front.

### Numbers and days
- `SafeNumbers264`: limits for lengths, minutes and distances; a session's length outside 0 to 2880 minutes is refused with a reason.
- `PlanView.phoneCalendar`: always our calendar years, whatever calendar the phone is set to.
- `DayWatch253.evening`: the Sunday cards appear at 17:00 and at his own Sunday time without a tap.

### Tests
- `Harden264Tests`: numbers, lengths, calendar headings, the entry taken back, the move taken back.

## New in 2.65 (156) — the Extra workout page (27 December 2026)
- What it was and Duration share one row; Duration is 84 points wide (`durationWidth`, scaled with the text). Before: a row each, full width.
- Counts as training? has two icons without words beside the question, yes (tick) first, then no (cross). Before: a segmented switch with sentences, No first. Spoken labels: "Yes, counts as training", "No, does not count as training". Identifiers unchanged.
- The same form serves Adjust logged data. What is saved is unchanged.
- Test: `WorkoutSyncUITests.testAnExtraDoneYesterdayCountsInThisWeek` taps the tick and checks the row and the order.

## New in 2.66 (157) — Extra workout on two rows, Today in a new order (27 December 2026)
- Row one: kind (`extra-activity`), What it was, Duration (96 points wide, `durationWidth`). Row two: Distance, Average heart rate, Effort, equally wide; not shown for restorative kinds. At the accessibility text sizes the boxes stand under each other.
- No headings. SF Symbols: `text.alignleft`, `stopwatch`, `ruler`, `waveform.path.ecg`, `gauge.medium`, in the colour of the kind. The heart stays Apple Health's sign. Placeholders: What it was, min, km, bpm, 1–10. The hint under Duration is gone; lengths are read as before, and a length that cannot be read is said at Save. Every box has a spoken name.
- `Extras.offered(keeping:)`: Breathing, Walk and Ski are left out of the list; `defaultActivities` still knows them, so saved extras, Excel rows and watch workouts read as before.
- `Extras.firstChoice` = run, so Counts as training? starts on yes.
- Scrolling: `scrollDismissesKeyboard(.immediately)`: any swipe takes the keyboard away; Save 48 points high with 10 above and below (52 and 16 before) and a fade above it; 24 points under the last box (90 before).
- Duration opens the numbers-and-punctuation keyboard.
- Tests: `Extra266Tests`; `WorkoutSyncUITests.testAnExtraDoneYesterdayCountsInThisWeek` checks both rows and the list, `testExtraFormOffersGarminFromHealth` that a walk from Health stays one.
- Today, the When line (`today-when-line`): a heading in the size and colour of Tomorrow and This week, without its menu (Morning, Midday, Evening, Remove this note). When is chosen the evening before, on the Tomorrow card only.
- Today, order under the weather: Tomorrow, This week, the notes, Not well (before: This week, the notes, Tomorrow, Not well).
- Today, the phase card (`today-phase-line`): a grey `info.circle` in place of the orange arrow pill; the whole card still opens Phases.

## New in 2.67 (158) — Extra workout: fewer words, less empty room (27 December 2026)
- Extra workout: no heading When above the date; the question is the one word Counts. The form has no gap of its own under the title bar (16 before).
- `HealthEmptyNote`, on Extra workout and Log details: only "Nothing in Apple Health for …"; the line about where to look is gone.
- `PhotoStrip`, everywhere photos can be added: 8 points above and below inside the frame (12 before), 6 between the lines (10 before), the line Drag photos here only as high as its words (64 before, 32 with photos). The whole frame still takes a drop.

## New in 2.68 (159) — the app icon at the top of Today (27 December 2026)
- Today's title row: the app icon (`AppMark`, a small copy of the app icon, 48 by 48 points, corners 11, a thin light edge so it stands out by night) in place of the word Today. Not a button. Identifier `today-title`; VoiceOver says "Today", heading.
- The row has 2 points above it (12 before) and 8 to what follows (14 before). Everything in it is centred on one line.
- The tab and the side list still say Today.

## New in 2.69 (160) — the app icon leads to This week (27 December 2026)
- The app icon in Today's title row (`today-title`) is a button without any mark of its own (his ask: a hidden link). A tap scrolls the page, animated, until the This week card (`today-week`) stands at the top, or as far as the page goes. If the whole page is on the screen already, nothing moves.
- With no plan there is no week card, and the icon does nothing.
- VoiceOver: "Today", button and heading, hint "Goes to This week".

## New in 2.70 (161) — back to the top, and effort from a list (27 December 2026)
- Tapping Today in the bottom bar (or its row in the side list on iPad and Mac) while Today is open scrolls the page, animated, to its top. With a workout or a day open on top of Today the tap closes that page, as before; with Settings open it closes Settings, as before.
- Extra workout and Adjust logged data: Effort (`extra-field-` + effort) is a menu with a small arrow: "No effort", then `Extras.effortChoices`, "1 · Easy" to "10 · All out", in this order whichever way the list opens. The words are those of Log details (1–2 Easy, 3–4 Steady, 5–6 Firm, 7–8 Hard, 9–10 All out). The box shows the figure alone, or "1–10" in grey.
- A stored effort that is not a whole figure from 1 to 10 is shown as it is, stands last in the list, and changes only when another is chosen.

## New in 2.71 (162) — what Claude costs, in plain words (27 December 2026)
- The cost line at Write my week, at Ask about your plan and before Claude's look at a draft plan (`costWords`): "Costs a few cents from your Claude credit; never more than 12 US dollars a month." Before: "It counts toward the 12 US dollars a month." (his yes, 27 December 2026). Only the words changed, not the limit.

## New in 2.72 (163) — Tomorrow looks like another day (28 December 2026)
- His ask: Tomorrow had the same style as today. His pick of three looks: the calendar leaf.
- At the left of the Tomorrow card a blue leaf (`Theme.tomorrowLeaf`, white words), 50 points wide and at most 76 high: the weekday in three capitals over the date, for example TUE 15. It stays that size with several workouts.
- Each workout is a flat row with a thin line above it: the sport's sign in its colour (22 points, no round ground), the title on up to two lines, how long and how hard in grey at the right (under the title when that is longer than 14 characters, or 40 together with the title), and the arrow. Before: a card on the page's card colour with the sport's name in words. VoiceOver still says the sport.
- A workout done already shows what he did under the title, with the tick. Pills (paused, Missed, waiting, away, source) and photos stand under the title.
- The date stood beside the heading where there was room; now it is on the leaf. From text size xxxLarge on there is no leaf, the row has the whole width, and the date stands in the heading. VoiceOver reads the date with the heading at every size.

## New in 2.73 (164) — less to read on Today (28 December 2026)
- His words: "too much to read" (a test's whole instruction as the name on Today's card) and "it already says it in the next panels" (the heading above the cards).
- Short names (`ShortName273`, shown words only, the plan and the spreadsheet keep theirs): a name of up to 60 characters stays as written. A longer one that begins "TEST —" and has ", then …" becomes "Test: " and what follows, without "TT", up to the first ; ( , . "with" or "on": "Test: 400 m + 200 m", "Test: 20-min max steady effort", "Test: 30 min solo hard". With two or more ", then …" the plain rule below is used. Any other longer name first loses its brackets, then the parts after "; ", then its last part again and again (after " — ", ", ", ": " or " + ", whichever stands last) until it has 60 characters or fewer; at least 8 characters always stay, and a name without such marks stays whole.
- Where: the workout cards (Today, a day's page, Sessions, search results, the Change sheet), the Tomorrow rows, the name on Log details, and the name on the workout's page. When the name was shortened, the workout's page shows the full one in a card "What to do" above the plan's own words, unless those words already are the full name (on a done workout inside the folded plan). Editing a workout still shows the full name.
- The heading "This evening: swim 45 min and mobility 30 min" above today's cards is gone. If he chose when to train, a card still to do says MORNING, MIDDAY or EVENING in place of TODAY: "EVENING · SWIM". Never while he rests.
- A block is never only a number (his ask): `BlockSpan.title` = "Base 3 · Aerobic endurance", the plan's words after the dash, as at the top of Today. On the New block card, its sheet, the pill on a workout's page, the week heading of Sessions and the Plan page, and on At a glance in the Phases list and under the figure of the tile that says where he is now. A block without such words shows its name alone. The names under the season bars stay short: there is no room; a tap opens the sheet with the whole name. On a workout's page the grey pill with the plan's phase shows only when the block is an easy week or the race week inside it.

## New in 2.74 (165) — Write my week answers again (28 December 2026)
- His finding: Write my week said "Claude's answer did not pass the app's check — nothing shown." The answer itself is never kept, so the exact reason of that one is not known. Two faults were found and fixed.
- **Space.** The model may think first, and that counts toward the answer's limit (`maxTokens`). Week review, Ask about your plan and the draft plan had 1200, the swim video check 900; all have 4000 now. Only what is used is paid. The month's cap still holds back the whole limit while a question is on its way, and counts it if the connection breaks after sending.
- **Time.** These four wait up to 75 seconds, as the Coach does. Before: 20. The pick on a suggestion card and Next week, tuned keep their 20 seconds: a later answer is not used there.
- **The check of the week review** (replaces "exactly five lines"): each line is checked as before; a line that fails is left out. With three to five clean lines the review is shown, with fewer nothing is. More than five: the first five. A question that fails is left out and the head shows only YOUR WEEK WITH CLAUDE.
- Claude's instructions now list the words the check refuses.
- The card and the log say the true reason: cut off, declined, or did not pass the check.
- A draft plan made again or removed while Claude looks at it is not written over; the page says so.
- Known: a review is kept on the device it was written on; another device offers the button again (shared since 2.75). Only figures in digits are compared with the week's numbers, not numbers in words. The month's limit is checked before a question, so the last one can go a few cents over. Leaving the app for long while Claude answers can lose the answer; an app closed in that time does not count it in the month. The word check does not know every word about illness (ill, unwell, hurt, sore, flu); Claude is told to write no medical talk.

## New in 2.75 (166) — the written week on all devices (28 December 2026)
- His ask: share the written week between his devices. Before: it was kept only where he tapped, and another device offered Write my week again, to be paid again.
- **Storage.** Shelf (D.1) key `claude/review/<monday>`, one per week, holding the lines, the question and the time. The device keeps its own copy as before (`claude-reviews`). Shown = both together, newest week first, the last twelve; for the same week the shared one counts (`ClaudeReviewShare.joined`). A shared week older than the last twelve is taken off the shelf.
- **Weeks from before** go on the shelf once per launch, after the first meeting with iCloud (`ClaudeReviewKeeper.shareOwn`), so a week that is there already stays.
- **Before paying.** Write my week first meets iCloud (`PlanCloud.lookNow`, at most 8 seconds: it waits for the folder list, and until the shelf was read in its newest version; the numbers for Claude are read after it). If the week is there, it is shown and Claude is not asked. An answer that comes in after another device's week arrived is not shown; the week that is there stays.
- With iCloud off the week stays on the device. The card still needs Claude switched on on that device. The log of answers stays per device; the month's sum was shared already (2.49).
- Known: two devices tapped at the same time, or one that has no connection or has not yet heard from iCloud of the other's week, can still both pay. The newest one then counts on all devices.
- Test: `testAWeekWrittenOnOneDeviceIsThereOnTheOther`.
- **Notes on Today** (his words: "I don't like the 1 more note button"). In place of the line "1 more note" / "3 more notes" and "Show fewer", every waiting note has its own button under the open one (`today-note-<kind>` in `today-notes-waiting`): a 22-point tile in the note's colour with a white sign, its name (`TodayCard250.name`) and a chevron, 28 points high, framed in its colour, as wide as its words; several stand side by side and take the next line when there is no room. A tap opens just that note below the buttons and fills the button with its colour; a second tap folds it. Folded again at the next start.
- Names: Still sore?, Suggestion, Race, Since last time, Changes for next week, Next week, Your week with Claude, New block, Earlier days, New zones, Garmin not read, Shoes and bikes. Signs and colours are those of the part of the app the note belongs to. Which note is open and the order are unchanged.
- Tests: `testEveryNoteHasItsOwnName`, `Today250UITests.testOneNoteIsOpenAndTheOthersHaveAButtonEach`.
- **Tomorrow** (his ask): no blue arrow at the end of a row; a tap on the row still opens the workout. A done workout keeps its tick.
- **This week** (his ask): the Extra workout button is only the plus, 18 points in a round green ground of 28 (`today-add-extra`, room to tap 44). VoiceOver and the Mac's pointer help say Extra workout. Before: the plus and the words. The same button stands alone where there is no week card.

## New in 2.76 (167) — Your week with Claude: one insight (28 December 2026)
Replaces everything said earlier about what the week card sends, shows and checks (2.31, 2.42, 2.74), and the Sunday check-in (2.42). The window, the once-a-week rule, the look in iCloud before paying and the sharing of 2.75 stand.
- **Why.** His words: he did not understand how the card works, and it should give "valuable information for my understanding and future training", not feed him with information. The cause: one week of raw counts was sent and comparing was forbidden, so only a retelling was possible. A coach expert and a design expert shaped the new one; he saw the picture and said yes, also to retiring the check-in and to sending six weeks.
- **What the app works out** (`WeekStudy276.make`), numbered facts, each left out when too little is behind it:
  - F1 this week per sport, sessions and minutes done of planned, and what is still open today (activities outside the plan are not sent: some come from the watch). F2 the block's name, week k of n, kind of week, what it is for, what to watch, weeks to the race. F3 key, hard and long sessions with minutes, felt and asked effort.
  - F4 how hard it felt against the plan (from 3 answers). F5 the same for the 3 weeks before (from 2 weeks and 6 answers) with the app's own verdict: harder or easier than usual when the distance to the plan moved by 1 or more AND it felt so in whole figures or lies 1.5 or more off the plan; when only the distance to the plan moved, that is said in those words; else as usual. The easy sessions are used when there are enough; most plan weeks hold too few, then every session with an asked effort.
  - F6 longest long bike and long run, before, now, planned. F7 done of planned per sport over the last 6 weeks he trained in (from 4), and the weekday with the most not done (from 3). F8 mornings Tired or Bad (Not well and days off left out), how many on the day after a hard or long session, the week before (from 5 answers). F9 minutes trained in 4 weeks, planned last, this and next week; a week off or before the plan is "not known", never 0. F10 next week's open sessions as N1, N2 … with kind, minutes, asked effort, the last one of the kind within 6 weeks, none on a day off, what it is for, and the app's own pick. F11 days off, without a reason. F12 last week's insight, session, question, his answer, whether it was done. F13 what crossed a limit, and last week's lead.
  - Signals: effort (F5 harder or easier than usual); rhythm (a sport at 60 per cent or less while the others are at 75 or more); mornings (3 or more, and 2 more than the week before).
  - Weeks with 4 or more days off are left out of every comparison; a session on a day off, changed by a suggestion, or still open today is never counted as not done.
- **Too little** (one line, no button, nothing paid): 4 or more days off this week; fewer than 2 sessions done; no earlier week to compare with. The reason for days off is never named. A week outside the plan has no card.
- **Sent**: these facts only. Sessions go by kind ("easy run"), never by title; no names, no notes, no pulse, sleep or other health numbers from Garmin. The minutes of a session ticked from the watch are the watch's, and the card says so. Model and route as before, effort medium, up to 6000 tokens.
- **Comes back** (JSON): lead, insight, seen, matters, session (N…), next, question, answers, uses.
- **Checks** (`WeekAsk276.accepted`), part by part; a failed part is left out. Figures of seen and matters must stand in the facts that part names; figures of next in that very session; no figure in the insight except the block's name. Refused: counts as words and causes in seen, anything owed or made up, praise and grades, the known word lists, links and signs, exclamation marks; "ride" becomes "bike". An insight that says the opposite of the app's verdict, or an answer that names no comparing fact for its lead, is not shown at all. A next line that changes the plan is replaced by the app's own words for that session; an unknown session by the app's own pick. Shown with an insight and at least one of seen or matters.
- **The card** (`ClaudeReviewCard`). Before: "What did this week show?", two lines, **Ask Claude** (then "Claude is reading your week…", after a failure Try again), "Up to a minute · a few cents", What is sent (folds out). After: the insight in the green head; the chart (`WeekChart276`; none for long sessions: effort, tired mornings or hours for 4 weeks, or done of planned per sport; full green = now or the sport that gives way most, the line = the plan); the figures in words only where the chart does not say them; WHY IT MATTERS; NEXT WEEK; CLAUDE ASKS YOU with 2 or 3 answers and Something else….
- **His answer.** Kept first, then sent with the same facts; the reply is at most two sentences, passes the same checks, and is refused when it names a change of the plan (`planChanges`) or asks something. Closed or offline in the middle: the answer stays, with Send again. An answer about pain or illness (`WeekAsk276.gate`: the Coach's gate and the parts of the body; a word list, so not every way of saying it) is answered by the app and not sent, also not the next Sunday or through Coach. **Talk more in Coach** opens the chat with "About your week"; the Coach is told the words, the question, the answer and the reply.
- **Kept and shared.** `ClaudeSavedReview.letter` on the same shelf key. A version before 2.76 shows the same week as lines. Of two copies of a week the one that got further (answered, replied) counts, then the one written first, on every device alike once they have met iCloud (`shareOwn` after every meeting); a reply is never put under another question. Another device waits 90 seconds for the reply before it offers Send again. Weeks from before keep their lines. Settings lists the words, the answer and the reply.
- **The Sunday check-in is retired.** Nothing is written any more; its switch is gone from Settings. The shared setting `checkinOff` is set once the Coach's chat has met iCloud (`CoachModel.retireCheckin`), so a device with an older version stops too. Earlier check-ins, their dot and their change cards stay as they are. Next week on Today shows the rules' card; a change by the Coach comes from the chat.
- Tests: `WeekStudy276Tests`, `ClaudeReviewUITests` (ask, answer, Coach; pain stays here; too little).
- Known: the limits were tried on his autumn weeks for sense, but whether an insight is a good one only real use can tell. Word checks can miss a clever sentence. Guide picture of Next week still shows a check-in card until the pictures are made again after 31 December.

## New in 2.77 (168) — Claude's advice on the session's page (28 December 2026)
- His ask, from the idea offered with 2.76. Before: the advice for the one session of next week stood only on Your week with Claude, which shows from Sunday 17:00 until Monday night.
- `ClaudeAdviceBox` on `SessionView`, under the Why line and the pills: heading CLAUDE'S ADVICE, the letter's `how`, in the same blue as NEXT WEEK on the card. Nothing new is asked, sent or paid.
- `WeekAdvice277.words` shows it only while the session is open and today or later, in the week the advice was meant for, still the same sport and kind (a star given or taken away does not count; nor does another length), and not on a day off. When the app's own words stood in for Claude's, nothing shows: they are in the Why line already. Claude must be switched on, as for the card.
- The words come from the shared weeks, so every device with this version, where Claude is switched on (a switch per device), shows them. A device may stay on an older one: 2.75 reads a shared week and never writes over it. A week asked for on the older device itself is written in the old way, as lines, on all devices.
- Tests: `WeekStudy276Tests.testTheAdviceStandsOnItsOwnSessionOnly`, `ClaudeReviewUITests.testTheAdviceIsOnTheSessionsPage`. Picture switch: AMSWS_CLAUDE_ADVICE=1 with AMSWS_FAKE_CLAUDE and AMSWS_SESSION.

## New in 2.80 (171) — the race page as lists (29 December 2026)
- His ask: "Settings / Race and Kit / Race looks like AI slop. Make it more like Apple design rules." Picture shown, his answer: "Build it". This part goes before every older line in this file about the looks of the race page.
- **Measures** (`raceList()`, `RaceParts280.swift`): inset grouped lists, rows at least 34 pt, 5 pt above and below the words, 6 pt between groups, at most 720 pt wide on iPad and Mac, Apple's grouped ground. No pink or fuchsia ground, no capitals.
- **Race page** (`RacePage`), from the top: the race with a red tile and the days to go (`race-countdown`; after the race "Done"); then, only while there is something, rows Race week "3 of 15" (`raceweek-card`), Race report (`race-report-card`; `race-report-none` "Not on Garmin yet"), Race result (`race-result-card-<day>`). Each opens its page as before.
- **Times:** one row for each part (`race-leg-<part>`) and Finish (`race-finish`): likely range, his time, and under the name the distance and his note. A tap opens Your times. Finish says "so far, 3 of 5 typed" until all are typed. Then Type/Change your times (`race-edit-pacing`), Course pacing (`race-pacing-open`), Against your age group (`race-gap-open`, "Bike +28 min" = the part with most to gain). The footer (`race-forecast-note`) says when the likely times were worked out, or what they still need. At the largest text sizes the two times stand under the name.
- **Change before the race** (`rehearsal-change-<part>`): as in 2.78, above Get ready.
- **Get ready:** Dress rehearsal (`rehearsal-card`: its day, "2 of 7 answered" from the day on, "Missed"; `rehearsal-choose` "Choose"), Food and drink (`race-food-open`), Kit (`race-kit-open`), Tune-up races (`tuneup-open`). Each pushes its page: `RaceFoodPage`, `RaceKitPage`, `TuneUpsPage`, `RehearsalPage(onRacePage: true)` (Back, no Done).
- **Against your age group** (`RaceAgePage`): each part against the middle ("28 min behind", "Level" within a minute) and the fastest quarter, the age group and where it comes from, and the likely finish week by week (up to 12 weeks, newest first).
- **Course pacing:** a list; the bar of the whole course stays, each section's colour is a dot beside its word, so the legend is gone. A lowest power of 0 reads "up to 126 W".
- **Adding food:** a failed save now says so (before, the page closed as if it were saved).
- Reads from Garmin (likely times, race report) run on when a page behind a row is opened; a read of the report that was cut off is tried again at the next look.
- `RaceLikely` works out the likely times for both pages; the snapshot of the week is kept as before. Nothing kept on the shelf changed its form: a version before 2.80 reads the same data.
- Outlined buttons (`OutlineButton`: race week, tune-ups, rehearsal) are 28 pt high, before 36; the room to tap is 40.
- Otherwise not changed: the pages Race week, Race report and Race result; the rehearsal's card on Today and on its workout.
- Tests: `RaceGearUITests`, `Raceplan30UITests`, `Rehearsal278UITests` follow the new page. Pictures: AMSWS_RACE_OPEN=pacing, food, fuel, fuelrow, kit, list, age, course, tuneups, rehearsal.

## New in 2.79 (170) — smoother scrolling (29 December 2026)
- His finding: "Scrolling is lagging almost through the entire app." Measured with an invented year (636 sessions) on the simulator at full optimisation; `DebugLagProbe` (DEBUG, AMSWS_LAGPROBE=<seconds>, AMSWS_LAGFILE=<path>) scrolls the page on screen and writes how long each frame took, what one redraw costs, and the number of layers.
- **Sessions, List:** headings and cards are rows of the `LazyVStack` itself, so only what is on screen is made. One redraw 190 → 47 ms, layers 1163 → 115.
- **Progress:** the part on screen and the row of names live in `ProgressSpot`, which only `ProgressChipsRow` observes; the page itself no longer redraws while scrolling. Facts and tiles are worked out once per redraw. Slowest frames while scrolling (99 of 100 are faster) 43 → 11 ms.
- **iCloud news** (`Store.newsSoon`): all changes of `PlanCloud` and `syncStatus` that come together make one redraw, in the run loop's default mode: never while a finger scrolls or the page still rolls.
- **Keys** (`KeySeen`): the yes or no of `GarminKey.isSaved` and `ClaudeKey.isSaved` is remembered (yes 30 s, no 1 s; forgotten at save and remove). The key itself is never kept.
- Tests: `LongList279UITests` (an invented year, `Fixtures/plan-year.xlsx`): far down All, then Missed: rows on screen at once.
- `CoachBlocks.weeks`: one walk through the plan instead of one for every week.

## New in 2.78 (169) — the dress rehearsal (29 December 2026)
- His pick, number 2 of six ideas. One day already in his plan is done like race day. Nothing here changes the plan, asks Claude or reads Garmin.
- **Where.** Race page, between the race's cards and Tune-up races (`RehearsalSection`), while the race is ahead or something was said. Nothing chosen: one line and **Choose the day** (`rehearsal-choose`), or "Your plan has no long day left at least two weeks before your race."
- **Which days** (`RehearsalRules.candidates`, soonest first; only days not gone, sessions still open, at least 14 days before the race): days with a race simulation by name (`Glance.isSim`), and the longest day of a week the plan calls a simulation when no session of that week is named so (once that day is done, no other day of the week takes its place). Only without any of these: days with a brick or 120 minutes and more of swim, bike and run, at most 84 days before the race, the latest eight. "Suits best" = nearest to 28 days before the race; it is chosen from the start.
- **The page to choose** (`RehearsalPick`): the days (the chosen one filled), Start time (empty = as the race, else 08:00), Cancel and Save, and for an existing one **Remove the rehearsal** (asks first; the answers go too).
- **The page** (`rehearsal-page`): head with "In 9 weeks", "Tomorrow", "Today", "3 days ago"; THE MORNING worked back from the start (awake 3 h before, breakfast 2 h 45, kit on and bike ready 45 min, start); seven parts: Breakfast, Kit (without the After group), Swim, Changeovers, Bike, Food and drink on the way, Run. Each shows only what he typed on the race page (note, race-day time, fuel rows, kit names), else "Not on your race page yet".
- **From the day on** each part has Works, Change, Not tried (`rehearsal-<part>-<answer>`); Change opens a box for his words, kept 0.8 seconds after the last letter and at once when the box, the page or the app goes away. On the day the morning stays on top; after it, it is no longer shown.
- **Change before the race** (race page): every part answered Change, with his words and a tick for done.
- **Another day** = a new rehearsal: earlier answers show as "Last time: …" until the part is answered again. A change he has not ticked is never lost: Change starts from its words, Not tried keeps it in the list (`waiting`), Works settles it. The same day with another start time keeps the answers; the day chosen before is always in the list, unless missed. The rehearsal's id is its session and day, so two devices choosing the same day agree.
- **Moving.** The rehearsal hangs on the day's main session (key and name): a moved session takes it along; a removed or renamed one leaves it on its day; a missed one says Marked missed and offers another day.
- **The card** (`rehearsal-card`, fuchsia A21CAF): race page always; Today (in the note Race) the day before, on the day, and up to 7 days after until all seven parts are answered; the session's page.
- **Kept** on the shelf (iCloud): `race/<race day>/rehearsal` and `race/<race day>/rehearsal/<part>`, one entry each, so answers given on two devices do not overwrite each other. A version before 2.78 ignores them. Like the rest of the race page they hang on the race's day: if the plan's race moves to another date, they stay with the old date.
- **Small buttons** (`settingsButton(filled:)`): the filled style never showed, because a button keeps its innermost style. Now one style only, in the darkened colour (`deepHead`) so white words stay readable at night; the chosen `ChoiceWord` is also marked selected for VoiceOver.
- Tune-up races: the line under the heading says "A short race in May or June", before "A short rehearsal race".
- Tests: `Rehearsal278Tests` (8), `Rehearsal278UITests` (4). Picture switches: AMSWS_REHEARSAL=pick, ahead, today, after; AMSWS_REHEARSAL_OPEN, AMSWS_REHEARSAL_PICK, AMSWS_RACE_SCROLL=extras.

## New in 2.81 (172) — a short name for the race (29 December 2026)
- His words: "One heading (short). Some describing text. Some more detail in grey text." and "do Race week, Race report and Race result too". This part goes before every older line about the looks of these pages.
- **The cause:** a plan writes the race's name, date, course and the day's instructions into one cell, and the pages printed that cell as the heading.
- **The name** (`RaceWords281`, Core): "RACE —", "Race day:" in front goes; so do "A race:" and a date with a mark after it; the name ends at the first comma, colon, line break, end of a sentence, dash, slash or bracket ("St. Pölten" is not an end); at most 40 letters. Nothing left: "Race day". The whole cell is still what finds the distance and the course.
- **The course:** the first words in brackets after each part, at most three ("Lake · rolling hills · lakeside"). **The day:** what stands after the first full stop, without a lead like "Execute the plan:", at most 110 letters. Either is left out when the plan has none.
- **The heading** (`RaceHead`) of the race page, Race week, Race report and Race result: the name (two lines at most), alone on its line; under it the date and the figure (days to go, or the total time); then small grey lines over the whole width (on the race page: weeks to go, course, the day).
- The same name stands on the race day's own card and session page (its whole text stays on that page), Today's cards, Progress (The race), Season, At a glance, the PDF and the photos' names.
- **Race week** (`RaceWeekPage`): a list; Kit on top (`raceweek-kit`, opens the kit page itself; before, the whole race page), a group for each day (`raceweek-day-<n>`) with round ticks, then Race morning (`raceweek-morning-<clock>`) and Change the start time.
- **Race report:** Planned and Raced side by side (`race-report-leg-<part>`), distance, speed and pulse under the name; the bars are only in the PDF now. What to keep appears when there are planned times to compare with. Share as PDF as before.
- **Race result:** the total on the right, Enter/Change the result under it, then Times, Place, Conditions, Comments and photos. The coloured bar of the five parts is gone.
- **Your result** (typing it) keeps its form; headings are no longer in capitals.
- The lists stand on the app's own ground (`Theme.bg`): Apple's grey stood as a band down the middle of a wide window.
- Nothing kept on the shelf changed its form.

## New in 2.82 (173) — numbers beside the pulse line (30 December 2026)
- His asks from a picture of a done run: "8.0 and 9.0", "Pulse left of Watts", "Lines with x-axis numbers (and y-axis?)", "What is Niggles?".
- **Laps** (`watch-laps`): the columns are now Lap, Distance, Time, km/h, Pulse, Watts. km/h always has one decimal (`SpeedWords.kmh`), also on Progress (`SamePulse.speedText`, `paceText`).
- **Pulse line** (`watch-pulse`, `PulseChart`, 104 points high, before 52): round minutes along the bottom, five at most, the last with "min"; when the last is two hours or more, hours ("1 h", "1:30 h"). Round beats at the side, two to five, each with a thin line. The drawing spans at least 20 beats. (`PulseAxis`.)
- **The time** (`GarminRecording.pulseSeconds`): from the time stamp of each record in Garmin's file (field 253). A gap of more than 30 seconds (or three times the usual step, where the watch writes seldom) is a stop and counts as one second. The line is laid out by time, at most 150 slices, each the average of its beats (`PulseTime`); a slice before the first or after the last beat is kept as 0 and not drawn. 0 = the file has no time: the line shows without minutes. nil = kept before 2.82: read from Garmin once more when the page opens; an answer without a pulse, laps or route never replaces kept ones, and is not asked for again.
- **Niggle:** the done page (when none is noted) says "Niggle: a small ache or pain."; its own page says "A small ache or pain, such as a tight calf. A note for yourself." (`niggle-meaning`).
- How this works is not updated until after 31 December (his pause): the part "After a session: from your watch" needs a new picture.

## New in 2.83 (174) — two notes on a done session (30 December 2026)
- His words: "maybe we should have two notes 1 with ache or pain and 1 with general notes"; then "Build it but: change 1.00 km to 1km, change 5m 04s to 5:04".
- **The box** "Your notes on this session" (`session-notes-block`) stands above the photos, where the note stood (his arrow of September). It holds the note's words (`session-note-words`, a tap opens it), the ache or pain, and the small buttons **Note** (`session-note`), **Ache or pain** (`niggle-row`), **More notes** (before: Change notes; `session-notes-edit`; Stomach OK? when only that applies) and Fuel notes. A missed session with a note shows the note alone, as before.
- **Note** (`SessionNoteSheet`): free text, Enter is a new line and never saves; Cancel and Save; ⌘ Enter and Esc on the Mac, said in a grey line there. A pull down does not close it once something is typed. It is the plan's own Notes column, the same as in the log form (`SessionNote`, `Store.setNote`): only the note is written; a log still waiting for the session travels with it. Emptied means removed. When another device changed the note while the page was open, both are kept (his added words under the newer note); nothing typed changes nothing. Words not yet saved stay on the device until Save or Cancel (`SessionNoteDraft`), also when the app is closed; the page then says "Not saved last time. Save keeps these words, Cancel drops them." No button when a workbook has no Notes column or this device cannot log.
- **Ache or pain** is the new name of Niggle? everywhere the app shows it: the box, the log form, its page, Progress (ACHES AND PAINS), a shoe's or bike's page, the swap line ("Calf, Achilles or knee sore?"). The kept form is unchanged (`session/<key>/niggle`).
- **Laps:** distance without needless zeros (`LapWords.distance`: 1 km, 1.5 km, 0.13 km; pool laps in metres as before); time as a clock (`LapWords.time`: 5:04, 0:58, 1:02:03).
- Tests: `SessionNote283Tests`, `LogExtrasUITests.testANoteIsWrittenOnADoneSession`. How this works still says Niggle until after 31 December.

## New in 2.84 (175) — a calmer page for a done session (30 December 2026)
- His words: "Delete Something hurts? panel. There is already a hurt info in the panel below", "Put Marked from Garmin Undo in the More button", "Make the Ache or pain info coral so that one understands that something is less than optimal." This part goes before every older line about these three.
- **The panel "Something hurts?"** (`HurtsAsk`) is removed, with its answer "Nothing hurts" and the reply on the spot.
- **Ache or pain takes over its work** (`SuggestionKeeper.ache`, `SuggestionKeep.ache`), from the box on the session's page and from the log form: for a session of today or yesterday, with the switch on, Calf, Achilles or Knee marks the day. The rule book may then offer a row, an easy spin or a rest in place of the next easy run, and Today asks "Is your … still sore?" on the next two mornings, as before. Every other place is only a note. Each session keeps its own mark (`aches` in `suggestions.json`: place and day, 30 days). The same place saved again marks nothing new. Removed, or changed to another place: that session's mark is taken back, also days later or with the switch off; another session's mark of the same day stays. A card already offered stays until he answers it. The marks are per device, as before: the note travels through iCloud, the suggestion and the question come only on the device where it was noted, and stop only when the note is taken back there. In the log form the ache counts after the log is written, so no card is about the session just done. The page (`niggle-meaning`) says "What hurt a little. After a calf, Achilles or knee the app may suggest an easier run."
- **The switch** `suggest-q2` in Settings, Suggestions is called "Use the ache or pain you note" (before: Ask "Something hurts?" after a session); the kept setting is the same.
- **Coral:** the noted ache or pain (`session-ache-words`, and the row on the log form) in `Theme.ache`, day #B8401C, night #FF8A65, semibold. Coral in this app says that something is wrong with him: sick, or an ache. The button Ache or pain stays blue; nothing noted stays grey.
- **Marked from Garmin:** no panel on the page. On the day of the mark (`GarminMarkToday`) More ends with the heading "Marked from Garmin" and **Undo** (`session-garmin-undo`), which acts at once, as before; it stands in place of Not done after all, which does the same after asking. From the next day: Not done after all. A strength session marked from Garmin has no grey source line on later days either.
- Tests: `Train249Tests.testAnAcheNotedMarksTheDayAndTakenBackUnmarksIt`, `Record253UITests.testARealMarkIsUndoneOnTheWorkoutsPage`, `LogExtrasUITests.testANoteIsWrittenOnADoneSession`. How this works follows after 31 December.

## New in 2.85 (176) — boxes you can see (1 January 2027)
- His words about an empty box in another app: "The user must be able to understand how to enter simple data. FIX THIS IN ALL APPS."
- **Every typed field in a form has an edge** in `Theme.fieldEdge` (day #A9B3BE, night #718296), 1 point, drawn by `FieldEdge(radius:)` over the box's own fill, or by the box helpers of the log form, extras, tests and the session editor. A changed box keeps its 2 point edge in its own colour; a wrong one stays red.
- The race name in the plan maker and the lines of the race kit list, which had Apple's border or none, have the same box.
- Search capsules and Apple's own alerts are unchanged.
