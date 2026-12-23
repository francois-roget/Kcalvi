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
## Phase 2: SwiftData models, repositories, immutable history (RM16)
## Phase 3: design system + tab navigation
## Phase 4: parity with sprints 0-3 (onboarding, library, recipes, journal)
## Phase 5: sprints 4-8 natively
## Phase 6: QA (28 criteria), security audit, TestFlight via asc, swap + trash old Expo code
