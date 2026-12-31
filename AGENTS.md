# Kcalvi (native iOS)

iOS 27 only, Swift 6 strict concurrency, SwiftUI + `@Observable`, SwiftData, Charts.
Replaces the former Expo app (removed; see git history before the swap).

# Before writing code

Use the installed skills in `.claude/skills/`: `swiftui-specialist` and `swiftui-whats-new-27` for any SwiftUI work, `test-modernizer` for tests, `device-interaction` to verify on the simulator. Their guidance supersedes training knowledge (SDK 27 APIs changed, e.g. `@State` is now a macro).

# Specs reference

- Business/product: `specs/Kcalvi_Specifications_Produit_v1.0.md`.
- Technical (historical, written for the former Expo stack; business rules and data model still apply): `specs/TECHNICAL_SPECS.MD`.
- Screens and components: `specs/design_handoff_kcalvi/`.
- Sprint planning: `specs/SPRINTS.MD`.

Check the relevant file before answering a spec question; do not guess.

# Architecture

- `Packages/Domain`: pure Swift (calculations, validation, badges, `Result` errors). No UIKit/SwiftUI/SwiftData imports. Tested with Swift Testing, run with `swift test`.
- `Packages/Persistence`: SwiftData models (internal, never exposed), repositories returning Domain value types and throwing `DomainError`, `PersistenceStack.makeContainer`. Depends on Domain only. Schema changes need a new `VersionedSchema` plus a migration stage. Tested with `swift test` on macOS (in-memory store).
- `Packages/Reference` (Sprint 9): read-only Ciqual SQLite (`ciqual.sqlite`) opened with GRDB, FTS5 search, returns Domain value types. Depends on Domain and GRDB only. Never opened by the same module as the SwiftData store; chosen foods are copied into the user library (`Food.source = "ciqual:<code>"`), never referenced. Design: `docs/nutrition-data-analysis.md`.
- `Packages/Health` (version 1.1): Apple Health, read only. The only module that imports HealthKit; depends on Domain only. `HealthKitRepository` implements Domain's `HealthRepository` (anchored queries, first import bounded to 12 months of weight and 90 days of workouts) and returns Domain value types. Imports are written by `Persistence` (`HealthImportRepository`, entries marked `source = "health:<uuid>"`), never by this package. Tested on the Mac with a fake reader; the real store needs a device. Plan: `tasks/roadmap-v1.1.md`.
- `Tools/BuildReferenceDB` (Sprint 9): macOS Swift executable that converts the Ciqual XML to `ciqual.sqlite` (committed, not rebuilt at each build). Shares `FoodTextNormalizer` with the app. Regenerate with `cd Tools/BuildReferenceDB && swift run -c release build-reference-db <xml folder> ../../Packages/Reference/Sources/Reference/Resources/ciqual.sqlite curation`, then move the `.report.md` to `Tools/BuildReferenceDB/reports/`. `curation/` holds the hand-made `aliases.csv`, `portions.csv` and `popularity.csv` (each row repeats the Ciqual name of its code, checked at build); edit them, never the database.
- `App/`: SwiftUI views and view models. Views never touch SwiftData models; they use repositories (`observeSearch`/`observeEntries` streams for live lists).
- Project file is generated: edit `project.yml`, then `xcodegen generate` (the `.xcodeproj` is not committed).
- Run everything with `scripts/test.sh`.

# Localization

All user-facing text goes through the String Catalog (`App/Resources/Localizable.xcstrings`), French only. No hardcoded strings, including accessibility labels, titles and validation messages. `Domain` errors carry a code plus structured fields (never displayed text); the UI builds the message from the code.

# Code comments

All code comments in English.
