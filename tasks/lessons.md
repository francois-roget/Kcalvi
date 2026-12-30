# Lessons

Rules written after a correction from the owner, so the same mistake is not repeated.

## 1. A control that looks tappable must be wired, and proven by tapping
- What happened: the streak pill on Today was a plain label (sprint 7). The owner tapped it and nothing happened.
- Rule: every button, chip, card or pill shipped must have a destination or action. There is no tap tool in this environment, so each entry point needs a UI test in `AppUITests` that taps it (a test that fails without the fix, checked by reverting).
- Rule: in a sprint report, never say a screen is "reachable" unless a UI test or a screenshot sequence proves the path.

## 2. Changing an existing control means checking it visually afterwards
- What happened: making the pill a `NavigationLink` with a `Label` made the toolbar render it icon-only and blue.
- Rule: after touching a toolbar item or any shared control, take a screenshot and compare with the previous one before committing. A `Label` in a toolbar is rendered icon-only by the system: use an `HStack` of `Image` and `Text` to keep a text label.

## 3. Test selectors and sheets
- `swipeDown()` with no keyboard closes the sheet under test: only dismiss when `app.keyboards.count > 0`.
- A sheet leaves the screen behind it in the accessibility tree: pick the reachable element (`isHittable`) when labels repeat.
- French numbers use a no-break space: match on `label CONTAINS "600 kcal"`, not on "1 600 kcal".
- Merged rows read "title, detail": match with `CONTAINS`.
- Anchored confirmation dialogs on iOS 27 show no Cancel button: dismiss by tapping outside.

## 4. Do not track build output
- `xcodebuild -derivedDataPath build` wrote into the repo and `git add -A` committed it. `build/` is ignored now. Check `git status --short | head` before `git add -A` when a new output folder appears.

## 5. Warn before silently dropping a draft

A screen that edits a draft and saves only from a button at the bottom (goals) loses the edit when the user goes back without noticing the button (reported 28 Dec 2026).

- Rule: any draft screen with an explicit Save asks before leaving with unsaved changes.
- Use `.alert`, not `.confirmationDialog`, when the user must see both choices: an anchored dialog on iOS 27 hides its cancel button.
- A custom back button (an `HStack` of `Image` and `Text`, not a `Label`) is needed to intercept the back action; it also turns off swipe-back.

## 6. A UI test that taps under the keypad taps the keypad
- What happened: a "Voir plus" button below the fold of a searchable sheet reported `isHittable` while the keypad covered it, so the tap did nothing (sprint 9).
- Rule: close the keypad by sending Return to the field (`field.typeText("\n")`, then wait for `app.keyboards.firstMatch` to disappear) before tapping lower rows. Tapping `app.keyboards.buttons["search"]` passed alone but failed in the full run (the key was never hittable). Never `swipeDown()` without a keypad in a sheet: it closes the sheet (lesson 3).
- Rule: a screenshot written from a UI test to the scratchpad shows what the test sees; use it before guessing.
