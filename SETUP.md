# Rascal iOS: setup without a Mac

Everything that needs macOS (building, the Simulator, signing, TestFlight
uploads) runs on GitHub Actions. You only use a browser and this repo.

| Workflow | When it runs | What you get |
|---|---|---|
| **CI (build, test, screenshots)** | Every push and PR | Compiles the app + widget, runs UI tests in the Simulator, uploads a `screenshots` artifact (PNG per screen) |
| **Signing setup (run once)** | Manually, once | Creates the distribution certificate + profiles, stored encrypted in your match repo |
| **TestFlight** | Push to `main`, or manually | Signed build uploaded to TestFlight, installable on your iPhone |

The **CI** workflow works right away, with no Apple account. Steps 1–6 are only
needed for TestFlight.

---

## 1. Apple Developer Program
Enrol at developer.apple.com ($99/yr). Note your **Team ID**
(Membership details, 10 characters).

## 2. Register the bundle IDs
developer.apple.com → Certificates, IDs & Profiles → Identifiers → **+** → App IDs → App:
- `com.<yourname>.rascal` (the app)
- `com.<yourname>.rascal.widget` (the widget)

Use your own reverse-domain prefix. The widget ID must be the app ID plus `.widget`.

## 3. Create the app in App Store Connect
appstoreconnect.apple.com → Apps → **+** → New App → iOS, name
"Rascal: Budget Meal Planner" (or what's free), bundle ID from step 2, any SKU.

## 4. App Store Connect API key
App Store Connect → Users and Access → Integrations → App Store Connect API →
**+**, role **App Manager**. Note the **Key ID** and **Issuer ID**, download the
`.p8` once. Convert it to base64 in PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AuthKey_XXXXXX.p8")) | Set-Clipboard
```

## 5. A private repo for certificates (fastlane match)
Create an **empty private** GitHub repo, e.g. `rascal-certificates`.
Create a fine-grained personal access token with **Contents: read and write** on
that repo only. Then base64 "username:token":

```powershell
[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("YOUR_GITHUB_USERNAME:YOUR_TOKEN")) | Set-Clipboard
```

Pick a strong passphrase for **MATCH_PASSWORD**. It encrypts the certificates.
Keep it in your password manager.

## 6. Add variables and secrets to this repo
GitHub → this repo → Settings → Secrets and variables → Actions.

**Variables** tab:
| Name | Value |
|---|---|
| `RASCAL_BUNDLE_ID` | `com.<yourname>.rascal` |

**Secrets** tab:
| Name | Value |
|---|---|
| `APPLE_TEAM_ID` | Team ID from step 1 |
| `ASC_KEY_ID` | Key ID from step 4 |
| `ASC_ISSUER_ID` | Issuer ID from step 4 |
| `ASC_KEY_P8_BASE64` | base64 of the .p8 from step 4 |
| `MATCH_GIT_URL` | `https://github.com/<you>/rascal-certificates.git` |
| `MATCH_PASSWORD` | your passphrase from step 5 |
| `MATCH_GIT_BASIC_AUTHORIZATION` | base64 of `username:token` from step 5 |

## 7. Run "Signing setup" once
Actions tab → **Signing setup (run once)** → Run workflow. It creates an Apple
Distribution certificate and App Store profiles for both bundle IDs.

## 8. Ship to TestFlight
Actions → **TestFlight** → Run workflow (or push to `main`). After Apple finishes
processing (usually 5–30 min), the build appears in the TestFlight app on your
iPhone. Add yourself as an internal tester in App Store Connect → TestFlight.

---

### Viewing screenshots
Actions → open a **CI** run → **Artifacts** → `screenshots`. Each screen is a PNG
from the iOS Simulator.

### Costs
macOS runner minutes are free on public repos. Private repos are billed at a
higher rate than Linux minutes: check GitHub's current pricing.

### When you get a Mac
`brew install xcodegen && xcodegen generate && open Rascal.xcodeproj`. Same
code, with live previews and a debugger.

## Subscriptions (App Store Connect)

The paywall uses StoreKit 2 and looks for two auto-renewable subscriptions in one subscription group
(for example "Rascal Premium"). The product IDs must match exactly:

| Product ID | Price (US) | Duration | Intro offer |
|---|---|---|---|
| `rascal.premium.annual`  | $34.99 | 1 year  | Free trial, 7 days (new subscribers) |
| `rascal.premium.monthly` | $7.99  | 1 month | none |

Steps (App Store Connect → your app → Monetization → Subscriptions):

1. Create the subscription group, then both subscriptions with the IDs above.
2. On the annual one, add an introductory offer: Free, 7 days, all territories you sell in (US).
3. Fill in each subscription's display name and description, and add a review screenshot of the paywall.
4. Agreements, Tax and Banking: the Paid Apps agreement must be active, or the App Store returns no products
   and the paywall shows "Prices aren't available right now."
5. Test with a Sandbox Apple ID on a TestFlight build. Sandbox trials run on a compressed clock.

The app shows the price and trial text that the App Store returns, never hard-coded numbers.
Before release, add your Terms of Use and Privacy Policy links to the paywall (Apple requires both).

Free in the app: onboarding, a planned week with its price, one full recipe, one swap.
Premium: every recipe, unlimited swaps, the grocery list.
