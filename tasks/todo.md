# Kcalvi native rewrite (branch `to-native-swift`, worktree `../Kcalvi-native`)

Decisions: iOS only (iOS 27, Xcode 27, Swift 6), SwiftUI + @Observable, SwiftData,
Charts, `Domain` as a local SPM package, multi-portions in the model from day one,
French only via String Catalog. Old Expo code is removed at the final swap (via `trash`).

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
- [x] `build/` was tracked by mistake (commit 2b9ac28): untracked and ignored; history purge pending the owner's decision
## Phase 5: sprints 8 natively
## Phase 6: QA (28 criteria), security audit, TestFlight via asc, swap + trash old Expo code
