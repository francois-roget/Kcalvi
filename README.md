# Kcalvi

Calorie and macro tracker for iOS (French UI). Native app: iOS 27, Swift 6, SwiftUI, SwiftData.

## Getting started

```sh
brew install xcodegen
xcodegen generate
open Kcalvi.xcodeproj
```

The `.xcodeproj` is generated from `project.yml` and is not committed.

## Tests

```sh
./scripts/test.sh
```

Runs the `Domain` and `Persistence` package tests, then the app unit and UI tests on a simulator (`UI_TESTS=0` skips the UI tests).

## Layout

- `Packages/Domain`: pure Swift business rules.
- `Packages/Persistence`: SwiftData models and repositories.
- `App/`: SwiftUI app.
- `specs/`: product specs and design handoff.
- `appstore/`: App Store listing metadata.
