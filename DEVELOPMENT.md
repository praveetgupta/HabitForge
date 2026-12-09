# HabitForge development notes

Notes for anyone working on HabitForge: current state, conventions, build instructions, and
mistakes that have already cost debugging time. Read the relevant part before changing an area
you do not know.

These notes are not a substitute for the code. Before making changes, run `xcodebuild` (see
Build section) and read the actual files. If this document and the code disagree, the code is
right — then update this file.

---

## 1. What this app is

**HabitForge** is a native iOS app that merges three product categories into one:

| Module | Inspired by | Purpose |
|--------|-------------|---------|
| Habits | Streaks | Daily habit tracking with rings, streaks, charts |
| Todos | Things 3 | GTD task management with projects and areas |
| Workouts | Strong / Strong Pro | Custom routines, set logging, progress graphs |

Built for personal use first, with a planned App Store release on a freemium
subscription model.

**Owner:** Praveet Gupta
**Bundle ID:** `com.praveetgupta.HabitForge`
**Target:** iOS 17.0+
**Signing:** Free personal Apple Developer team (see Constraints)

---

## 2. Tech stack

| Layer | Technology | Status |
|-------|-----------|--------|
| UI | SwiftUI | In use |
| Persistence | SwiftData (`@Model`) | In use |
| Architecture | MVVM with `@Observable` view models | In use |
| Charts | Swift Charts (built into iOS 16+, no package) | In use |
| Notifications | `UserNotifications` (local only) | Working for habits |
| Preferences | `AppSettings` over `UserDefaults` | Units, appearance, default rest |
| Export | `DataExportService` → JSON | Working, shared via `ShareLink` |
| Auth | — | **Removed.** The app is local-only, with no account |
| Subscriptions | — | **Removed.** No paywall, no IAP |
| Cloud sync | CloudKit | **Not integrated — disabled on purpose** |

No third-party Swift packages are installed, and this is a deliberate product property, not
an accident: "zero dependencies, first-party frameworks only" is advertised in the README.
Do not add one without a very clear reason.

The Firebase Auth and RevenueCat stubs that used to live in `Services/` and `Views/Auth/`
were deleted in September 2026 — they were never wired up, and a non-functional
"$4.99/month Subscribe" button in a public repository was worse than no button.

---

## 3. Current state

### Habits module

- Dashboard: overall "X of Y today" summary ring, then a 3-column grid of habit rings,
  then the overall progress graph at the bottom (in that vertical order).
- Habit types: **Build** (do it) and **Break** (avoid it).
- Three tracking modes:
  - **Simple** — tap ring to toggle complete.
  - **Count** — tap ring to increment (e.g. 8 glasses of water); context menu to decrement.
  - **Duration** — tap ring opens a full-screen timer; ring fills toward the target.
- Frequencies: `"Daily"`, `"Times per Week"`, `"Times per Month"` (stored as `String`).
- Scheduling by weekday; pause/resume; archive.
- Streaks: current + best, recalculated on every entry change.
- Calendar heatmap (month view), per-habit charts (7/14/30/90 day toggles),
  and a combined all-habits progress graph with per-habit sparklines.
- Notes and mood per daily entry.
- Local notification reminders — **verified working on device**.
- Custom emoji: preset grid *plus* a free-text field so the iOS emoji keyboard works.

### Todos module

- Full GTD flow: Inbox → Today → Upcoming → Anytime → Someday → Logbook (+ Trash).
- Two-date model: `whenDate` (when you plan to start) vs `deadline` (hard due date).
- `autoPromoteUpcoming()` moves scheduled todos into Today when their date arrives.
- Areas → Projects → Headings → Todos → Checklist items.
- **AreaView** — tapping an area in the sidebar opens a dedicated screen: loose todos
  (swipe-to-complete, context menus), its projects with progress rings, completed
  loose tasks, "Add Task" (Quick Add pre-assigned to the area), and "New Project in Area".
- Project progress bars; headings as section dividers.
- Quick Add with destination chips: Inbox / Today / Evening / Tomorrow /
  Next Week; return key saves and keeps focus for rapid entry with an "N added" counter.
- Quick Add sheet uses `.presentationDetents([.medium, .large])` (fixed-height detent
  clipped the bottom bar — do not go back to `.height(...)`). A trailing
  `Spacer(minLength: 0)` pins the content to the top of the sheet; without it the
  fixed-height rows float mid-sheet at the medium detent.
- **Global Quick Add** — floating "+" FAB on the Habits, Workouts, and Settings tabs
  (added in `MainTabView`); opens QuickAddView with Inbox as the default destination.
  The Todos tab keeps its own per-view buttons. The FAB is bottom-padded to clear the
  tab bar (64pt above the safe area) so it never covers the Settings icon.
- Repeating todos: on completion, `createNextOccurrence()` spawns the next instance.
- Tags, priority flags (0–3), evening section in Today, swipe actions, drag-to-reorder,
  search across title/notes/tags, Logbook grouped by completion date.

### Workouts module (implemented September 2026)

- **Exercise library seeding** — `Services/ExerciseSeedData.swift` inserts 88 exercises
  (12 muscle groups × Barbell/Dumbbell/Machine/Cable/Bodyweight/Kettlebell/Smith/Other)
  on first launch when the `Exercise` table is empty. Called from `HabitForgeApp.task`
  and defensively from `WorkoutViewModel.init`; both paths are idempotent.
  **Verified on simulator: 88 rows, no duplicates.**
- **WorkoutViewModel** — complete: routine CRUD (create/update/archive/delete),
  routine exercise add/remove/reorder, `searchExercises(query:muscleFilter:equipmentFilter:)`,
  `createCustomExercise`, `startSession(from:)` (pre-populates sets, auto-fills each
  set's weight from the last completed session of that exercise), `startEmptySession()`,
  `completeSet` (PR detection vs `Exercise.prMaxWeight`, volume recalc, rest timer start),
  `addSet` (copies previous set), `removeSet` (renumbers), `finishSession`, `discardSession`,
  rest timer with ±15s adjust and skip, `getExerciseHistory(for:limit:)`, `previousWeights`,
  `getLastWeight`, `recentPRSets`.
- **WorkoutDashboardView** — resume banner when a session is in progress, routine cards
  (long-press → edit/archive confirmation dialog, per gotcha #2), Start Workout,
  recent sessions, empty state with "New Routine" action. Toolbar: Progress (chart icon),
  "+" menu (New Routine / Empty Workout / History).
- **CreateRoutineView** — create *and* edit (same view, optional `routine` param).
  Name, emoji presets + free text, 8-color picker grid, exercise list with per-exercise
  defaults editor (`RoutineExerciseEditorView`: sets/reps/weight/rest/superset tag),
  reorder via EditButton + onMove, swipe to delete. In create mode a draft Routine is
  inserted when the first exercise is added; cancelling deletes the draft.
- **ExercisePickerView** — search, muscle-group and equipment filter menus in the bottom
  bar, tap row to select, chart icon navigates to that exercise's history,
  "+" opens `CreateCustomExerciseView` (name/muscle/equipment/type).
- **ActiveWorkoutView** — full-screen (`fullScreenCover`, `interactiveDismissDisabled`).
  Live session clock (`TimelineView`), one card per exercise with the
  `SET | PREVIOUS | KG | REPS | ✓` grid, PREVIOUS shows last session's weight per set
  index, completed sets tint green, PR badge under the checkmark, "+ Add Set" per
  exercise, trash to remove an exercise, "+ Add Exercise", rest-timer bar overlay with
  −15s/+15s/skip, Finish (→ summary) and Discard (confirmation dialog).
- **WorkoutSummaryView** — post-session sheet: icon/name, duration/volume/PRs/exercises
  stat cells, per-exercise set counts, 4-emoji mood picker saved on the session.
- **ExerciseDetailView** — best-weight/best-volume/sessions/sets stat row, weight-over-time
  line chart + volume-over-time bar chart (Swift Charts, shown from 2 sessions),
  session-by-session list. Reached from the picker's chart icon.
- **WorkoutHistoryView / SessionDetailView** — history grouped by month; session detail
  shows stats, all sets per exercise with PR tags, editable notes (auto-saves).
- **WorkoutProgressView** — totals row, 8-week volume bar chart, recent PRs list.
  Reached from the dashboard toolbar chart icon.
- **UI tests** — `HabitForgeUITests/WorkoutFlowUITests.swift` covers the whole chain
  self-contained (creates "QA Routine" through the UI → logs a set → verifies ±15s and
  skip on the rest timer → finish → summary sheet → history → progress). Run with:

  ```bash
  xcodebuild test -project HabitForge.xcodeproj -scheme HabitForge \
    -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
    -only-testing:HabitForgeUITests/WorkoutFlowUITests
  ```

  Note: UI tests always run against a fresh app container, so they must never depend
  on pre-existing data. Key accessibility identifiers/labels used by tests (and
  VoiceOver): `routineNameField`, `restCountdown`, "Complete set N", "Skip rest",
  "Resume workout in progress", "Workout menu", "Close". Keep them intact.
- **Accessibility labels** — workout set checkmarks, weight/reps fields, rest-timer
  controls, and the discard button all carry labels; the global FAB is reachable as
  "Add". Extend this pattern to new controls.

### Settings, units and data export (September 2026)

- **`Services/AppSettings.swift`** — `@Observable` singleton over `UserDefaults`:
  `weightUnit` (kg/lb), `appearance` (system/dark/light), `defaultRestSeconds`.
  Views hold it as `@State private var settings = AppSettings.shared`.
- **`WeightUnit`** — weights stay in kilograms in the store; the enum converts for display
  and entry only. Applied across every workout weight site (active workout grid and its
  column header, routine defaults editor, history, summary, progress, exercise detail).
- **`SettingsView`** — real screen replacing the stub: unit / appearance / rest pickers,
  notification permission status with a jump to iOS Settings, JSON export via `ShareLink`,
  Archive, and a confirmed "Reset all data".
- **`Views/Settings/ArchiveView.swift`** — restores or permanently deletes archived habits
  and routines. Before this, archiving was a one-way trip.
- **`Services/DataExportService.swift`** — `Codable` snapshot of the whole store, pretty
  printed, ISO-8601 dates, `formatVersion` 1. `@MainActor` because it reads SwiftData models.
- **`Services/DemoData.swift`** — DEBUG-only, runs on the `-HabitForgeDemoData` launch
  argument; wipes and reseeds a fixed dataset so README screenshots are reproducible.
- **Tests** — `HabitForgeTests` is now a real Swift Testing suite (39 tests: habits, todos,
  workouts, units, seeding, export round-trip). `HabitForgeUITests` gained a smoke suite and
  `ScreenshotTests`.

### Rest timer, quick add, onboarding (November 2026)

- **Rest timer survives backgrounding.** `WorkoutViewModel` no longer counts ticks; it
  stores `restEndsAt` and recomputes `restTimerSeconds` from an injectable `now` clock.
  `refreshRestTimer` runs from the view model's 1 s `Timer` and again from
  `ActiveWorkoutView` when `scenePhase` becomes active, so the countdown is right the
  moment the app returns from the background or a locked screen, and it is testable
  without sleeping. A natural completion bumps `restCompletedCount` and fires a haptic;
  skipping or adjusting past zero does not.
- **`Services/NotificationService.swift`** gained `RestTimerNotifying`
  (`scheduleRestEnd(after:)` / `cancelRestEnd()`, identifier `"rest-timer"`) so the view
  model can be unit-tested with a spy. The rest notification is *cancelled and
  re-scheduled* on every adjust/skip/finish — never left stale.
- **Global quick add moved into the dashboards.** The old `MainTabView` overlay FAB is
  gone; `Components/QuickAddFAB.swift` is injected via a `\.showQuickAdd` environment
  key (`.environment(\.showQuickAdd) { … }` in `MainTabView`), and each dashboard root renders
  it as its own bottom-trailing overlay with `contentMargins` so it never covers the
  last row. Sheets and pushed screens keep it out of the way automatically.
- **`HabitRingView`** — a light haptic on every tap and a success haptic on completion, a real
  `accessibilityLabel`/`accessibilityValue` on the ring, and VoiceOver custom actions
  that mirror the long-press menu. The Progress card's expand control carries the
  `habitProgressExpand` identifier.
- **Onboarding** — `Views/Onboarding/OnboardingView.swift`, a four-page `TabView(.page)`
  shown as a `fullScreenCover` from `MainTabView` until `AppSettings.hasCompletedOnboarding`
  is set (Skip and Get Started both set it; there is no wrong answer). Existing installs
  are migrated: if the key was never written and the store already holds a Habit, Todo
  or Routine, it is set silently on launch. The notification-permission prompt is
  deferred until onboarding finishes, so it never pops over the welcome.
- **Tests** — new `RestTimerTests` suite (injectable clock + `SpyRestNotifier`), a
  shared `XCUIApplication.launched(extraArguments:)` helper used by every UI test, a
  `testOnboardingFlow` end-to-end, and `ScreenshotTests` now scrolls to the
  `habitProgressExpand` control and fails instead of silently skipping.
- **Hygiene** — version 1.1 (2); the stray tracked `xcuserdata` scheme-management plist
  is gone from the index.

### Not started

- Widgets (Home Screen / Lock Screen) and a watchOS companion.
- JSON *import* to match the export.
- App Store assets, TestFlight, submission.

---

## 4. File map

```
HabitForge/
├── HabitForgeApp.swift       @main; owns the model container, seeding and appearance
├── App/                      MainTabView and the global quick-add wiring
├── Models/                   SwiftData @Model classes
├── ViewModels/               HabitViewModel, TodoViewModel, WorkoutViewModel
├── Views/
│   ├── Habits/               dashboard, rings, detail, calendar, charts and timer
│   ├── Todos/                GTD lists, projects, quick add and detail views
│   ├── Workouts/             routines, active workout logging, history and progress
│   ├── Onboarding/           first-run welcome
│   └── Settings/             settings and archive management
├── Services/                 notifications, seed data, settings, export and demo data
├── Components/               shared rings, empty states and the quick-add button
└── Extensions/               color and date helpers

HabitForgeTests/              Swift Testing suites over in-memory containers
HabitForgeUITests/            smoke tests, end-to-end workout flow and screenshots
Tools/                        icon generation, screenshot regeneration and CI helpers
```

---

## 5. Conventions

**Enums are stored as `String` / `Int` on the models, not as Swift enum types.**
SwiftData `#Predicate` cannot filter on custom enums cleanly, so models store raw values
and compare against string literals. Match the exact casing:

- `Habit.habitType` → `"Build"` | `"Break"`
- `Habit.frequency` → `"Daily"` | `"Times per Week"` | `"Times per Month"`
- `Todo.status` → `"Inbox"` | `"Today"` | `"Upcoming"` | `"Anytime"` | `"Someday"` | `"Logbook"` | `"Trash"`
- `Todo.priority` → `Int` 0=none, 1=low, 2=medium, 3=high
- `Project.status` → `"Active"` | `"Completed"` | `"On Hold"` | `"Dropped"`
- `Exercise.exerciseType` → `"Weighted"` | `"Bodyweight"` | `"Timed"` | `"Cardio"`
- `PerformedSet.setType` → `"Warmup"` | `"Working"` | `"Drop Set"` | `"To Failure"`
- Exercise muscle groups and equipment types → canonical lists live in
  `ExerciseSeedData.muscleGroups` / `.equipmentTypes`; reuse them instead of retyping.

A typo in one of these strings fails silently at runtime. Grep before inventing a value.

**Weekdays are 1 = Monday … 7 = Sunday.** Apple's `Calendar` uses 1 = Sunday, so the code
remaps: `isoWeekday = (weekday == 1) ? 7 : weekday - 1`. An **empty** `scheduledDays`
array means *every day*, not *no days*. The Add Habit form converts "all seven selected"
back into an empty array on save.

**Views own a `@Query`; the ViewModel receives the results.** Dashboards declare
`@Query` for live SwiftData updates, then push the array into the view model via
`.onAppear` and `.onChange(of:)`. Do not fetch in the view model and expect the UI to
refresh on its own. (Workout views instead read models directly — SwiftData `@Model`
objects are observable, so set/PR/volume mutations refresh the UI without a re-fetch.)

**View models are `@Observable` classes initialised with a `ModelContext`**, created lazily
in `.onAppear` and held in `@State`. They call `try? modelContext.save()` after mutations.

**Colors come from hex strings** on the models via `Color(hex:)`. Do not hardcode colors
in views for anything habit- or routine-specific.

**Dark mode is the primary design target.** Deep near-black backgrounds with a blue accent
(`#0A84FF`, the iOS system blue; `#6FB4FF` light, `#0055B8` deep). The `AccentColor` asset
carries it, and `Tools/make_icon.swift` generates the app icon from the same palette — a
blue progress ring around a serif "H". The icon was gold until September 2026; if you change
the palette, change it in both places and re-run the generator.

**Weights are stored in kilograms, always.** `PerformedSet.weightKg`,
`RoutineExercise.defaultWeightKg` and `Exercise.prMaxWeight` are canonical. `WeightUnit`
converts at the display and text-field boundary only. Never persist a converted value.

---

## 6. Known gotchas

1. **`.sheet(isPresented:)` + a separately-set item = blank form on first open.**
   Setting `itemToEdit = x` and `showingSheet = true` in the same frame loses the item.
   Use **two sheets**: `.sheet(isPresented:)` for "new", `.sheet(item:)` for "edit".
   This bug was hit on the habit edit flow; do not reintroduce it in Todos or Workouts.
   (WorkoutDashboardView follows the rule for routine editing.)

2. **`contextMenu` always draws a lifted preview box.** It cannot be fully removed. The
   habit rings and the routine cards use **`confirmationDialog`** triggered by
   `.onLongPressGesture` instead. Follow that pattern for any new long-press menus.

3. **`ShapeStyle` vs `Color` type mismatch.** `.foregroundStyle(cond ? .primary : .tertiary)`
   fails to compile. Always write the ternary with explicit types:
   `.foregroundStyle(cond ? Color.primary : Color.secondary)`.
   `Color.tertiary` does not exist — use `Color(UIColor.tertiaryLabel)` or `.secondary`.

4. **Free Apple Developer team cannot use Push Notifications or iCloud.** Both
   capabilities are removed from the target on purpose, and the model container is plain
   local storage (no CloudKit). Re-enabling either breaks device builds until the paid
   ($99/yr) program is active. Local notifications still work — they need no capability.

5. **Notifications only appear when the app is backgrounded.** Test by saving a reminder
   ~2 minutes out, then swiping the app away. Permission is requested once onboarding has
   finished (or immediately when onboarding is not shown); the console prints
   `🔔 Notification permission granted: true`.

6. **`IOSurfaceClientSetSurfaceNotify failed e00002c7`** in the console is harmless
   simulator noise. Ignore it.

7. **A habit will not toggle if today is not in its `scheduledDays`.** `toggleHabit` and
   `progressFraction` both guard on `isScheduled`. This looks like a broken tap; it isn't.

8. **Periodic habits (weekly/monthly) allow one completion per day**, and the daily
   summary counts them as "done today" if tapped today — even at 1 of 3 for the week.
   Do not change this back to requiring the full weekly target.

9. **`TextField(value:format:)` rejects optional bindings.** `Binding<Double?>` /
   `Binding<Int?>` will not compile — wrap in a custom binding
   (`Binding(get: { set.weightKg ?? 0 }, set: { set.weightKg = $0 })`).
   Hit in `SetLogRow` and `RoutineExerciseEditorView`. Do not "simplify" these back.

10. **First-ever logged weight on an exercise always counts as a PR** (`weight > prMaxWeight ?? 0`).
    This is intentional (Strong behaves the same). Weightless exercises (bodyweight/timed/
    cardio) never generate PRs because the guard requires `weight > 0`.

11. **`xcodebuild -destination 'generic/platform=iOS'` fails on signing** with the free
    team. Build against the simulator instead:
    `-destination 'platform=iOS Simulator,name=iPhone 17 Pro'`.

    Related: if xcodebuild claims **"Unable to find a destination matching..."** while
    still listing `Designed for [iPad,iPhone]` destinations on macOS and visionOS, the
    simulator is not missing — it is *older than* `IPHONEOS_DEPLOYMENT_TARGET`. Xcode had
    silently raised that setting to 26.4 while the docs claimed iOS 17, which excluded
    every CI simulator and almost every real device. It is 17.0 now; check it before
    blaming the runner.

12. **UI tests always get a fresh app container** (even with parallel testing off, the
    runner may clone the device). Never write tests that assume existing routines or
    habits — create data through the UI first, as `WorkoutFlowUITests` does.
    Every UI test launches through `XCUIApplication.launched(extraArguments:)`, which
    passes `-settings.hasCompletedOnboarding YES` so the full-screen welcome cannot sit
    on top of whatever is under test. Only the onboarding tests launch with `NO`.
    `RestTimerNotifying` exists for the same reason in unit tests: inject a spy into
    `WorkoutViewModel.restNotifier` instead of touching `UNUserNotificationCenter`.

13. **SwiftUI TextField placeholders get rewritten by Form sections** — a
    `TextField("Routine name")` can surface as placeholder 'Name' in the accessibility
    tree. Query by `.accessibilityIdentifier`, not by placeholder text. A `Picker` in a
    `List` surfaces as a **button labelled `"Title, Selection"`** (e.g.
    `"Weight unit, Kilograms (kg)"`), so match those by prefix, not exact label.

14. **`@Environment(\.modelContext)` read inside an `App` is not the scene's context.**
    `.modelContainer(for:)` configures the environment for the scene's *content*, so the
    App-level read returns a different context and any launch-time seeding silently lands in
    the wrong store. `HabitForgeApp` therefore builds the `ModelContainer` itself and seeds
    against `modelContainer.mainContext`. Do not "simplify" this back.

15. **Creating a view model in a button action and presenting a sheet in the same frame
    gives you a blank sheet.** The `.sheet` content closure captures the old `@State` value,
    which is still nil. This is gotcha #1 wearing a different hat, and it shipped broken in
    the global quick-add FAB: tapping "+" on Habits or Workouts opened nothing. The view
    model is now built in `MainTabView`'s `.task`, with a non-mutating fallback for the
    first frame. Covered by `testGlobalQuickAddOpensAndAddsATodo`.

16. **SourceKit in a plain editor will report hundreds of phantom "Cannot find type X in
    scope" errors** for this project, because the app's files are only a module in the
    context of the Xcode target. Trust `xcodebuild`, not the editor's inline diagnostics.

17. **UI tests share one app container and one simulator device.** Gotcha #12 said each test
    gets a fresh container; that is only reliably true across *parallel* clones. Run serially
    (`-parallel-testing-enabled NO`) and state carries over — both the SwiftData store and
    `UserDefaults`. Two consequences, both of which bit:
    - `ScreenshotTests` seeds a demo dataset, which left `WorkoutFlowUITests` starting a
      five-exercise routine where `"Complete set 1"` matched five buttons. It now relaunches
      with `-HabitForgeResetStore` in `tearDownWithError` to wipe up after itself.
    - A UI test that asserts a *default* preference will fail on its second run once it has
      written a new value. `testSwitchingWeightUnitSticksBothWays` asserts a round trip
      instead.

18. **`runsForEachTargetApplicationUIConfiguration` leaves the device reconfigured.** The
    Xcode template turns it on in `HabitForgeUITestsLaunchTests`, which reruns the launch
    capture per UI configuration and leaves the last one applied. Serially, the next test
    inherits it: in `CreateRoutineView` the "Add Exercise" row landed off-screen, and a
    SwiftUI `List` drops off-screen rows from the accessibility tree, so the query found
    nothing no matter how long it waited. It is now `false`. If you ever set it back, expect
    `WorkoutFlowUITests` to fail in serial runs only.

19. **`ForEach`'s `ChartContent` conformance leaks into files that never imported
    Charts.** Four views `import Charts`, and that extension becomes visible module-wide.
    Inside a `Section` nested in a `ForEach` over tuples, the compiler resolved the inner
    `ForEach` against `ChartContentBuilder`, whose `buildBlock` is not available at the
    iOS 17 deployment target — so it built fine against a new SDK and failed against
    18.5. `LogbookView` and `UpcomingView` now put their rows in an explicitly
    `@ViewBuilder`-typed `rows(for:)` helper, which pins the builder. If a new
    `Section { ForEach ... }` starts failing this way, do the same.

---

## 7. Build and run

Editing happens in any editor; **compiling only happens in Xcode.** After every code
change the app must be rebuilt.

```bash
# Verify a build from the command line (simulator destination — no signing needed)
cd /path/to/HabitForge
xcodebuild -project HabitForge.xcodeproj \
           -scheme HabitForge \
           -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
           build
```

For interactive testing: open `HabitForge.xcodeproj` in Xcode and press **⌘R**.
Physical device used for testing is an iPhone; the simulator target is iPhone 17 Pro.

When working in this repo:

1. Read the relevant files before editing — do not write from this document alone.
2. Make one coherent change at a time.
3. Run `xcodebuild` and fix errors before calling the change done.
4. Update Section 3 when a milestone moves from "not started" to done.

---

## 8. Workouts module implementation notes

The module is implemented; this section now documents how it fits together and how to
regression-test it.

### Design principle (unchanged)
**No fixed splits.** The user creates any routine they want — Push/Pull/Legs,
Upper/Lower, Full Body, a five-day bro split, whatever. A routine is a reusable template;
a session is one performance of it.

### Data flow
- `HabitForgeApp.task` → `ExerciseSeedData.seedIfNeeded(modelContext:)` on launch (idempotent).
- `WorkoutDashboardView.onAppear` lazily creates `WorkoutViewModel` (also seeds defensively).
- `startSession(from:)` copies `RoutineExercise` templates into `PerformedExercise` +
  empty `PerformedSet`s, pre-filling each set's weight from the most recent completed
  session of that exercise (`previousWeights`), falling back to the routine default.
- `completeSet` stamps the set, checks `weight > exercise.prMaxWeight` (PR badge +
  `session.numberOfPRs += 1`), recalculates `session.totalVolumeKg`, restarts the rest
  timer using the routine's `restSeconds` for that exercise (default 90).
- `finishSession` stamps end time/duration, marks `isCompleted`, updates the routine's
  `lastPerformedAt`, and hands the session back so the dashboard can present
  `WorkoutSummaryView` ~0.6s later (after the full-screen cover dismisses).

### Regression check (run after any Workouts change)
Create a routine → add three exercises → start a workout → log sets → observe the rest
timer (−15s/+15s/skip) → finish → see the summary with mood picker → open the same
exercise from the picker and confirm its progress chart and history are populated →
start a second session and confirm the PREVIOUS column shows the first session's weights.

### Deliberate v1 limitations
- PRs are weight-based only (no reps-PR or 1RM estimation).
- No per-set `setType` UI (warmup/drop set) — the field exists on the model.
- Superset tags display on rows but do not yet auto-queue rest timers between paired
  exercises.

---

## 9. Next tasks

In rough order:

1. **Widgets** — Home Screen and Lock Screen widgets for today's habit rings and the next
   workout.
2. **watchOS companion** — logging sets at the rack is the real use case.
3. **JSON import** — the export format is versioned and documented; import is the other half.
4. **Reps-based PRs / estimated 1RM** — PRs are weight-only today, deliberately.
5. **Ship** — paid developer account, App Store Connect listing, screenshots for 6.7"
   and 6.5", privacy policy (easy: no data leaves the device), TestFlight, submit.

---

## 10. Things not to do

- Do not add CloudKit or Push Notification capabilities while on the free team.
- Do not convert the model string fields to Swift enums without also rewriting every
  `#Predicate` that filters on them.
- Do not replace `confirmationDialog` long-press menus with `contextMenu`.
- Do not rewrite the Habits or Todos modules; they are done and tested. Touch them only
  to fix a specific reported bug.
- Do not commit signing assets or any credential file.
- Do not add Swift packages. Zero dependencies is an advertised property of this project.
- Do not put a fixed `.height(...)` detent back on QuickAddView — it clips.
- Do not persist a pound value into a `...Kg` field — convert at the UI boundary only.
- Do not reintroduce an account, a paywall or analytics; the README promises none of them.

---

## 11. `.gitignore`

See the committed [`.gitignore`](.gitignore). It covers Xcode user state, `DerivedData/`,
build products, `*.xcresult/`, SwiftPM caches, `.DS_Store`, and — importantly — signing
assets (`*.mobileprovision`, `*.p12`, `*.cer`) and `GoogleService-Info.plist`.
