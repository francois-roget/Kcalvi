# Kcalvi native rewrite (branch `to-native-swift`, worktree `../Kcalvi-native`)

Decisions: iOS only (iOS 27, Xcode 27, Swift 6), SwiftUI + @Observable, SwiftData,
Charts, `Domain` as a local SPM package, multi-portions in the model from day one,
French only via String Catalog. Old Expo code was removed at the final swap (see git history).

## Phase 0: skeleton
- [x] Worktree `../Kcalvi-native` on `to-native-swift`
- [x] Install xcode27 skills (swiftui-specialist, swiftui-whats-new-27, test-modernizer, device-interaction, audit-xcode-security-settings)
- [x] `Packages/Domain` SPM package + Swift Testing smoke test (passes)
- [x] Xcode project via XcodeGen (`project.yml`), String Catalog, app + test targets build and pass
- [x] `scripts/test.sh`, AGENTS.md rewritten for Swift (CI workflow still to do)

## Phase 1: Domain port (calculations, validation, badges, errors) with tests: DONE, 39 Swift Testing tests pass
## Phase 2: SwiftData models, repositories, immutable history (RM16): DONE
- [x] `Packages/Persistence`: 9 @Model types, SchemaV1 + migration plan, in-memory container for tests
- [x] Repositories: Food (with portions), Recipe (with ingredients, batched calories), Diary, Profile
- [x] Observation streams on save; RM14/RM15/RM16 covered by tests (34 tests)
- [ ] Activity, Weight and Badge repositories: deferred to sprints 5 and 7 (models and mapping exist)
## Phase 3: design system + tab navigation (spec: Downloads/consignes-design-system-swift.md.txt)
- [x] Tokens: KColor (asset catalog), KFont (Manrope), KSpace/KRadius/KShadow
- [x] Components: KCard, KListCard/Row, KButtonStyle, KChip, KRingGauge (custom ring), KHeroCard, KMacroTile, KProgressBar, KField, KToast, KEmptyState
- [x] TodayView on sample data, native TabView, Light-only, UIAppFonts
- [x] DesignSystemGallery previews
- [ ] To verify: macro SF Symbols in the SF Symbols app; large title truncates at AX3; hero "1245" grouping hidden by -1.6 tracking
## Phase 4: parity with sprints 0-3 (onboarding, library, recipes, journal)
- [x] 4a App wiring (AppEnvironment, profile gate) + onboarding (Welcome, Profile, Goal) with tests
- [x] 4b Library: search, food list, food form (portions, RM14), favorites, delete (RM15)
- [x] 4c Recipes: list, detail, form with live totals (RM03, F09)
- [x] 4d Journal: day strip, entries, add entry + quantity sheet (RM02, RM16), Today wired to real data
## Sprint 4: recents, duplication, calendar (F07, F15, F28, F29): DONE
- [x] Domain: `DiaryEntry.duplicated(on:meal:)` (new id, RM16 values kept) + tests
- [x] Persistence: `recentSources(limit:)` (F07), `daysWithEntries(in:)` (F29) + tests
- [x] Add flow: "Recents" chip, "Copy yesterday's <meal>" box, "Create this food" on empty search
- [x] Journal: duplicate an entry (dialog), week chevrons + "Today", month calendar sheet with check marks
- [x] Empty day: "Reprendre plus vite" card (copy yesterday / my favorites) on Journal and Today
- [x] Tests, simulator screenshots, commit
## Sprint 5: activity and weight (F17, F25-F27, RM05-RM07): DONE
- [x] Domain: `ActivityKind` + kcal/min estimate (design 2m) + tests
- [x] Persistence: `ActivityRepository`, `WeightRepository` (RM14, weight 30...300) + tests
- [x] AppEnvironment: repos, `syncCurrentWeight()`
- [x] Activity form (2m): kind grid, duration pills, estimate hero, editable kcal; entry points on Today
- [x] Today: burned wired (RM05-RM07), hero over/remaining on net, activity list with delete
- [x] Journal: day status on net calories
- [x] Weight entry (2n): steps, delta, chart, last weighings, history with delete
- [x] Progress tab (2d): weight hero + Swift Charts line with target, last weighings
- [x] Tests, screenshots, commit
## Sprint 6: weekly budget and stats (F18-F20, F30, RM09-RM12): DONE
- [x] Domain: `DayTotal`, `WeeklyStats` (net, remaining, averages, gap), `weekRemainingDays`, F20 average available + tests
- [x] Persistence: diary and activity range reads + tests
- [x] Today card wired on net calories, opens `WeeklyBudgetView` (2o)
- [x] Progress: current-week stats (F30) and 5-week "calories vs goal" bar chart
- [x] Day in progress excluded from averages and gap once a day is complete
## Sprint 7: badges, streaks, encouragement (F21-F24, RM13): DONE
- [x] Domain: 4 new badges (spot on, journal complete, active day, perfect week), week evaluation, streak, encouragement + tests
- [x] Persistence: `BadgeRepository.reconcile` (add earned, revoke lost), write hooks on diary and activity repos + tests
- [x] AppEnvironment: wire hooks, reconcile on launch, new-badge toast, streak
- [x] Today: streak pill + encouragement banner; Journal: day banner
- [x] Badges screen (2p) + badges section on Progress
- [x] Tests, screenshots, commit
## Fixes after sprint 7
- [x] Streak pill on Today opens the badges screen (was a plain label)
- [x] First UI tests (`KcalviUITests`): streak pill, weekly budget card, Progress "Tout voir"
- [x] `build/` was tracked by mistake: untracked, ignored and purged from the 12 branch commits (re-signed, pack 108 MB to 2 MB)
## Sprint 8: settings, data management, hardening (F31, section 25, acceptance 38)
Scope decisions (design vs product spec disagree, flagged to the owner):
- No placeholder toggles: weekly budget is always on, Monday start is fixed by RM12, evening reminders need notifications (out of MVP). Only real settings ship.
- "Exporter mes donnees" is V1.1 (SPRINTS "hors scope": CSV/PDF export): not built. Weight unit is kg only.
- "Reinitialiser l'application" (spec 25) replaces the design's "Reinitialiser la journee".
- Gear icon in Progress header opens Settings (4 tabs, TECHNICAL_SPECS 4).
- [x] Persistence: `DataRepository.eraseAll()` + tests
- [x] Domain: `GoalsDraft` rules (goal +/-50 clamp, auto macros, manual macros, implied pace, ETA) + tests
- [x] App: `SettingsScreen` (2q): profile card, goal stepper, links, reset with confirmation, footer
- [x] App: `GoalsScreen` (2r): hero +/-50 / recalculate, Auto/Manual chips, macro cards, weight list, save
- [x] Goal change refreshes badges (open item from sprint 7)
- [x] Section 25 audit: every destructive action confirmed (already: diary, activity, weight, food, recipe)
- [x] Empty/error states review (spec 29-30): dead placeholder removed; "Journee a demarrer" title of design 2s not added
- [x] Native UI tests replacing Maestro flows: create food, create recipe, add to journal, log weight, reset app
- [x] QA matrix of the 28 criteria (`tasks/qa-38.md`) with evidence, honest about unverified ones
- [x] Screenshots on iPhone 18 Pro, commit
- [x] Added beyond the plan: F14 edit quantity/meal of a diary entry (acceptance criterion that was missing), RM15 Archive flow, explicit Cancel on every dialog
- [x] Review: 12 UI tests, Domain 79, Persistence 56 tests; QA matrix in `tasks/qa-38.md`
- [x] Owner decisions: evening reminders and export/import deferred to V1.1; RM15 keeps Archive and Cancel only (no "Supprimer quand meme"); "Journee a demarrer" caption in the Today hero
- [ ] Still open: weight unit (kg only)

## Phase 5: sprints 8 natively
## Phase 6: QA (28 criteria), security audit, TestFlight via asc, swap + trash old Expo code
- [x] QA matrix (`tasks/qa-38.md`)
- [x] Security audit (`tasks/security-audit.md`): risk low; privacy manifest added; two owner decisions open (file protection, app-switcher cover)
- [x] V1.1 list (`tasks/roadmap-v1.1.md`)
- [x] CI workflow `.github/workflows/ios.yml`: manual only (workflow_dispatch) until GitHub runners ship Xcode 27 (macos-latest has Xcode 26.6); run `./scripts/test.sh` locally before merging
- [x] Owner decisions: iOS default file protection, no app-switcher cover, archived-foods screen and weight unit moved to V1.1, stay on SQLite (no iCloud)
- [ ] TestFlight via asc (needs signing team and owner confirmation)
- [x] Final swap: old Expo code removed on this branch (PR to master opened; merge pending)

## Phase 7: Ciqual reference base (Sprint 9), plan to validate before coding
Design and owner decisions (Q1 to Q10, 29 Dec 2026): `docs/nutrition-data-analysis.md`. Plan also in `specs/SPRINTS.MD` (Sprint 9).
- [x] 1. Ciqual 2025_11_03 obtained and analysed (codes fixed: 328 = kcal, 327 = kJ; 143 foods without energy, see Q11). Licence of this edition still to read on the download page
- [x] 2. `Domain`: `FoodTextNormalizer`, `NutrientValue` (with Ciqual cell parser), `ReferenceFood` (+ `makeFood` copy), `ReferenceEnergy` (Q11 b) + 28 Swift Testing tests; Domain: 107 tests pass
- [x] 3. `Tools/BuildReferenceDB` (library + CLI + 16 tests): real run on 2025_11_03 gives 3400 foods, 59 calculated energies, 84 excluded, 1.88 MiB. Output not committed yet (goes to `Packages/Reference` in step 4)
- [x] 4. `Packages/Reference` (`FoodReferenceStore` actor, GRDB read-only, FTS5, ranking) + 33 tests on the bundled database; `DomainError.referenceUnavailable/referenceCorrupt` + French strings; Domain 109, Persistence 56, tool 16 tests pass; app builds
- [x] 5. App: "Base Ciqual" section in the add-entry search (10 rows + "Voir plus", max 50), quantity sheet as verification sheet (source, calculated-energy and missing-value notices), copy to `Food` on add without duplicates (`FoodRepository.findBySource`, `AppEnvironment.addToLibrary`), library entry point "Ajouter depuis Ciqual" (`ReferenceLibraryPicker`) + 5 unit tests, 1 Persistence test, 2 UI tests; `scripts/test.sh` green
- [x] 6. Curation files (`Tools/BuildReferenceDB/curation/`: 292 aliases, 170 portions, 146 popularity values, each row repeats the Ciqual name and is checked at build), alias-aware ranking, local log of empty searches (`SchemaV2` + lightweight migration, `SearchLogRepository`, `EmptySearch.csv` for the export); Domain 112, Persistence 63, Reference 44, tool 24 tests
- [x] 7. Settings: "Sources de donnees" screen (`DataSourcesScreen`: Ciqual credit with edition and update date read from the database, Licence Ouverte v2.0 text and link, no-endorsement notice; licence PDF read from the user download) + 1 UI test. Export of the empty-search log deliberately left out
- [x] 8. Coverage measurement on 200 real entries, acceptance criteria of the analysis (section 15)
  - [x] Acceptance tests that need no corpus (`Packages/Reference/Tests/ReferenceTests/AcceptanceTests.swift`): 50 everyday foods first in ranking, every search under 50 ms, no network code or dependency in the package, copy unchanged after a later edition replaces the database. Probing them found two wrong first results ("fromage", "confiture"), fixed with two aliases and two popularity values, database rebuilt
  - [x] Coverage on 200 real entries (owner file `aliments-200.txt`, not committed): 170 first / 173 in top 5 before fixes (85 % / 86.5 %); 10 aliases added for foods Ciqual holds under another name, then 180 / 183 (optimistic, tuned on the same corpus); 10 brands and 4 Belgian specialties are out of scope by design, 6 foods are absent from Ciqual. Results in section 8 of the analysis; 10 regression tests
- [x] Review (Phase 7, Ciqual reference base)
  - Result: 3400 Ciqual foods embedded (1.9 MiB), searched offline in well under 50 ms, copied into the user library on use. Settings credit the source and licence.
  - Measured coverage on 200 real entries: 85 % first position before fixes (89 % once brands are excluded), 90 % first and 91.5 % in the top 5 after 10 aliases (optimistic, tuned on the same corpus).
  - Still open: licence of the 2025 publication not confirmed on its page (Licence Ouverte v2.0 applied); update date taken from the edition date; portion weights are hand-entered and need a read-through; 6 foods absent from Ciqual (skyr, edamame, granola, pad thai, poke bowl, protein bar); brands and Belgian specialties wait for the Open Food Facts barcode scan and manual creation.
  - Lessons: probing real queries before writing expectations found two wrong first results; a UI test that taps a keypad key can pass alone and fail in the full run (lesson 6 updated).

## Phase 8: Apple Santé (version 1.1), plan to validate before coding
Decisions: `tasks/roadmap-v1.1.md` (version 1.1). Issues #47 to #52 in milestone 1.1. This plan covers #47 only (fondation, `Domain`, no HealthKit).
- [x] 1. Domain types in `Packages/Domain/Sources/Domain/Health.swift`
  - `HealthWeightSample` (uuid, date, kilograms) and `HealthWorkoutSample` (uuid, start, durationMinutes, activeEnergyKcal optional, activity code). Plain values: no HealthKit import.
  - `HealthSource`: `"health:<uuid>"` builder and parser (same idea as `ciqual:<code>`).
  - `source: String?` added to `WeightEntry` and `ActivityEntry` (default nil, so nothing else changes). Persistence stores it in #48.
- [x] 2. Conversion
  - `HealthWeightSample.makeWeightEntry()`: nil when the weight fails `assertValidWeight` (zero, absurd, not finite).
  - `HealthWorkoutSample.makeActivityEntry(name:)`: the caller supplies the displayed name (Domain holds no text, see Localization). Duration of 0 or less: nil. Missing energy: 0 kcal (the session is shown, the budget is unchanged).
  - Energy is the workout's active energy only, never the daily active energy (no double counting).
- [x] 3. Conflict rule `visibleWeights(manual:health:calendar:)` (replaced `resolveDailyWeights`, 31 December 2026, option A)
  - A hand-made weighing is hidden only on a day that has a Health weighing; every other weighing is kept (two weigh-ins on one day both show, as today). Newest first.
  - Pure function: inputs are not changed, so a manual entry comes back if the Health value disappears.
- [x] 4. Protocol `HealthRepository` (in `Domain`, as the issue says) and the values it returns
  - `changes(since: HealthAnchors) async throws(DomainError) -> HealthChanges` (new weight and workout samples, deleted uuids, new anchors); `HealthAnchors` holds one opaque `Data?` per type.
  - Deviation to note: `FoodReferenceRepository` lives in its own package; this one lives in `Domain` so the app and tests can use it without linking the future `Packages/Health`.
  - A fake in the tests (no production code).
- [x] 5. Tests (`Packages/Domain/Tests/DomainTests/HealthTests.swift`, Swift Testing)
  - source id round trip and a malformed one; weight conversion valid and invalid (0, 500 kg, NaN); workout conversion (no energy, zero duration, caller name)
  - conflict: Health beats manual on the same day; manual kept when no Health; two Health values the same day give the latest; day boundary with a fixed calendar and time zone; inputs unchanged
  - fake repository returns changes and deletions through the protocol
  - `Domain` has no `import HealthKit` (same kind of source scan as the network test of `Reference`)
- [x] 6. Check: `swift test` in `Packages/Domain`, then `scripts/test.sh`; commit `feat: add Apple Health domain types`
- Out of scope: persistence (#48), `HKHealthStore` (#49), settings and permission (#50), privacy (#51), device test (#52).
  - Done: `DomainError.healthUnavailable` (code `HEALTH_UNAVAILABLE`, French text `error.health_unavailable`) added for the protocol; Domain 129 tests, Persistence 63, Reference 50, tool 24, app unit and UI: `scripts/test.sh` green.

### Issue #48: persistence (SchemaV3 and sync anchors), plan to validate before coding
Branch `feature/health-persistence`, stacked on `feature/health-foundation` (#47, PR #57).
- [x] 1. `SchemaV3` with a lightweight stage V2 to V3
  - `source: String?` on `WeightEntryModel` and `ActivityEntryModel` (optional, so existing rows migrate untouched).
  - New model `HealthSyncStateModel` (one row: weight anchor, workout anchor, last sync date).
  - Test: open a real V2 store file, migrate, check the old rows are intact (same method as the V1 to V2 test).
- [x] 2. Mapping and repositories carry `source`
  - `create` stores it; `update` never changes it (a Health entry stays a Health entry).
- [x] 3. `HealthImportRepository` (in `Persistence`, `@MainActor`, Domain only)
  - `anchors()` and `apply(_ changes: HealthChanges, activityName:)`, all in one save: anchors only move when the import succeeded.
  - Idempotent: an entry whose `source` already exists is not added again. A deletion removes only entries whose marker matches (never a hand-made one).
  - Returns what it did (added, removed, days whose activities changed) so the app can reconcile badges, as `onDaysChanged` does for hand-made activities.
- [x] 4. Weight list rule, option A chosen (see the question below), used by `all()` and `observeAll()` so the history, the chart and `syncCurrentWeight` (latest weighing) all follow it.
- [x] 5. `DataRepository.eraseAll` also erases the sync state (the next sync starts from scratch).
- [x] 6. Tests: migration V2 to V3; source kept through create and update; import twice gives the same rows; a deletion removes only its entry; anchors saved with the import and not saved when it fails; weight rule in both cases; erase clears everything.
- [x] 7. Check `scripts/test.sh`, commit `feat: store Apple Health imports`.
- Out of scope: `HKHealthStore` (#49), the settings switch and calling `syncCurrentWeight` after an import (#50), privacy text (#51).

Question to settle (step 4): `resolveDailyWeights` from #47 keeps one weight per day, even among hand-made ones. Today the history lists every weighing, so two weigh-ins on the same day are both shown.
- Option A (recommended): hide a hand-made weighing only on days that have a Health one; keep everything else as today. It needs a small replacement of `resolveDailyWeights` in #47 (it would become unused).
- Option B: one weight per day everywhere. Simpler, but a second weigh-in of the day disappears from the list.
- Done (31 December 2026): option A. `resolveDailyWeights` replaced by `visibleWeights` in #47 (PR #57). `SchemaV1` and `SchemaV2` now use frozen copies of the weight and activity models (`LegacyModels`): without them a change to an existing model would not match the stores already written by builds 1 to 5. Migration tests open real V1 and V2 files. `LocalWeightRepository` takes a `calendar`. Domain 129, Persistence 78 (was 63), Reference 50, tool 24, app unit and UI: `scripts/test.sh` green.
- Not covered: a failing save leaving the anchors unchanged (SwiftData offers no easy way to force a save failure); `saveOrRollback` is the single write, so anchors and rows move together.
- For #50: call `syncCurrentWeight` and the badge reconciliation (`HealthImportResult.activityDays`) after each import.

### Issue #49: Packages/Health (HealthKit, anchored sync), plan to validate before coding
Branch `feature/health-kit`, stacked on `feature/health-persistence` (#48, PR #58). HealthKit facts checked in Apple's documentation on 31 December 2026: `HKAnchoredObjectQueryDescriptor` (async, iOS 15.4+) with `result(for:)` for a one-shot read and a `limit` for batches; `HKQueryAnchor` is `NSSecureCoding`; a workout's energy comes from `statistics(for:)` (`totalEnergyBurned` is deprecated).
- [x] 1. New package `Packages/Health`: depends on `Domain` only (no GRDB, no Persistence), platforms iOS 27 and macOS 27 like `Reference`, so `swift test` runs on the Mac. Added to `scripts/test.sh`, to the architecture list in `AGENTS.md`, and checked like `Reference` (no network code).
- [x] 2. `HealthKitRepository` (actor) implements `HealthRepository.changes(since:)`
  - Reads body mass and workouts with one anchored query per type, in batches of 500, until a call returns nothing new and nothing deleted (the loop in Apple's example stops with `&&`; it must stop when both are empty).
  - First import (no anchor) is bounded by a date predicate: 12 months of weight, 90 days of workouts. Later reads have no predicate, so a sample added later with an older date is still read.
  - Anchors are archived with `NSKeyedArchiver` (secure coding). An anchor that cannot be decoded counts as none: the next sync re-reads the window, and the import is idempotent (#48), so nothing is duplicated.
  - Deleted samples come back as ids (`HKDeletedObject`).
- [x] 3. Mapping (internal, tested)
  - body mass: kilograms (`HKUnit.gramUnit(with: .kilo)`).
  - workout: id, start, duration in minutes, activity code, active energy from `statistics(for: activeEnergyBurned)` in kcal (nil when absent: 0 kcal in Domain, see #47).
  - activity code: a small stable list (running, walking, cycling, swimming, hiking, yoga, strength, hiit, dance, rowing, elliptical, pilates, tennis, football, basketball, other). The app turns a code into a French name in #50.
- [x] 4. Permission: `requestAccess()` asks to read body mass, workouts and active energy burned, to share nothing (read only). Called by the settings switch in #50. The usage text and the entitlement are #50.
- [x] 5. Failures: Health not available on the device, or any HealthKit error, becomes `DomainError.healthUnavailable(reason:)`. No HealthKit type leaves the package.
- [x] 6. Tests (Swift Testing, on the Mac, with a fake reader behind an internal seam; `HKQuantitySample` can be built without a store)
  - kilogram mapping; activity code mapping; anchor archive round trip; a corrupt anchor reads as none
  - batches are all read and merged; deletions are returned; the window applies only without an anchor; the returned anchors feed the next call
  - not available gives `HEALTH_UNAVAILABLE`; the package has no network code
- [x] 7. Check: `swift test` in the package, then `scripts/test.sh`; commit `feat: add Apple Health package`
- Not testable on the Mac, left to #52 on a real device: the energy read from `statistics(for:)` of a real workout, the permission sheet, deletions made in the Health app.
- Out of scope: settings switch, permission text, entitlement, calling the import (#50); background delivery (dropped, see the roadmap).
- Done (31 December 2026): `Packages/Health` with `HealthKitRepository`, `SampleReader` seam, mapping, activity codes (`HealthActivityCode.all`), anchor archiving. 18 tests on the Mac; the one test that builds an `HKWorkout` uses a deprecated initializer (a real workout needs a store), which prints one warning.

### Issue #50: Apple Santé in the app (done, 1 January 2027)
- [x] `HealthSync` (@Observable): switch in device defaults, permission then read, states off / syncing / noData / synced / failed, no overlapping syncs, reset on erase-all.
- [x] Sync at launch and on each return to the foreground (`RootView`); after an import `syncCurrentWeight` and badge reconciliation (`activityDays`).
- [x] Settings row with the switch and its status; imported weighings and activities show "Apple Santé" and cannot be deleted (decision taken on the plan's open question); no "sync now" button.
- [x] `project.yml`: Health package, HealthKit entitlement file, French `NSHealthShareUsageDescription`. Privacy manifest unchanged (data never leaves the device).
- [x] Tests: 8 app unit tests with `FakeHealthGateway`, 1 UI test with `-fake-health`.
- Left to #52: the HealthKit capability on the App ID + a new provisioning profile (not done: it changes the Apple developer account), the real permission sheet, a link to the Health app if one works.

### Issue #51: privacy, security, full erase (done, 1 January 2027)
- [x] Erase: after deleting the rows, checkpoint the WAL and `VACUUM` the store file (simplest option; container recreation not needed). Test proves the text is gone from the file and fails without the VACUUM.
- [x] `PrivacyInfo.xcprivacy`: `UserDefaults` declared (CA92.1), found during the audit.
- [x] `appstore/page-confidentialite.md`: Apple Santé section, erase wording, date (publishing the page stays with the owner).
- [x] `tasks/security-audit.md`: stale findings fixed, Apple Santé section, L1 closed.
- [x] Tests: source scans (app and Health package) for network and logging.
- Open for the owner: reopen M1 (NSFileProtectionComplete) now that health data is stored?

### Issue #52: device test and TestFlight (build done, scenarios wait for the owner, 1 January 2027)
- [x] New profile "Kcalvi App Store HealthKit" (id J6MMR34AVB, cert L74P33D6N3); the old "Kcalvi App Store" (5RH2NX4FZV) is INVALID since HealthKit was added to the App ID. ExportOptions updated (scratchpad).
- [x] Version 1.1.0, build 7 (build 6 was refused by App Store Connect, error 90683: `NSHealthUpdateUsageDescription` is required even for read only; added).
- [x] Signing lesson: an archive signed with `CODE_SIGNING_ALLOWED=NO` loses the HealthKit entitlement at export (checked with `codesign -d --entitlements` on the IPA). Package targets reject a command-line profile specifier, so the archive needs a temporary Release override on the Kcalvi target only (manual style, identity, profile), reverted after archiving.
- [x] Simulator: real permission sheet and refusal checked ("Aucune donnée reçue" state).
- [x] Uploaded to the internal group only, "Quoi tester" notes set (fr-FR).
- [ ] Owner runs the 16 scenarios of `tasks/health-device-tests.md` on the iPhone and fills in the results.
- [ ] Then: merge the PR stack into `v1.1`, `v1.1` into master, close #47 to #55, close the 1.1 milestone.
