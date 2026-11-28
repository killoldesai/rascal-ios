# Rascal: Budget Meal Planner (iOS)

Native SwiftUI app (iOS 17+), built entirely on GitHub Actions. No Mac required.
Setup: **[SETUP.md](SETUP.md)**. Product plan: `../mealplanner-plan.md`.

```
project.yml                XcodeGen spec (CI generates Rascal.xcodeproj)
Rascal/                    App target
  App/                     Entry point
  Design/                  Theme: colours, type, chunky buttons
  Features/Welcome/        Screen 01
  Resources/               Asset catalog (icon, Rascal art, colours)
RascalWidget/              Home Screen widget ("Tonight's dinner")
RascalUITests/             Simulator UI tests that save screenshots
fastlane/                  Signing (match) and TestFlight lanes
.github/workflows/         ci.yml · signing-setup.yml · testflight.yml
ci/pick-simulator.py       Picks a current iPhone simulator in CI
```

Phase 0 status: the Welcome screen, a placeholder widget and the full build →
screenshot → TestFlight pipeline. Features start in Phase 1.
