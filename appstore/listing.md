# Rascal: App Store listing (ready to paste)

Everything below is for App Store Connect → Rascal: Budget Meal Planner → iOS App → 1.0 Prepare for Submission.
Character limits are Apple's. Prices and claims match the app; nothing promises a specific saving.

## Basics
| Field | Value |
|---|---|
| Name (30) | `Rascal: Budget Meal Planner` (27) |
| Subtitle (30) | `Cheap dinners & grocery list` (28) |
| Primary category | Food & Drink |
| Secondary category | Lifestyle |
| Price | Free, with in-app subscriptions |
| Availability | United States only |
| Age rating | 4+ (see answers below) |
| Copyright | `2026 <your name or company>` |
| Support URL | needed: a page or mailto the user can reach |
| Marketing URL | optional |
| Privacy Policy URL | needed: publish `appstore/legal/privacy.md` (see its header) |
| Terms of Use (EULA) | use Apple's standard EULA: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ |

## Promotional text (170, changeable without a new review)
New: Rascal roasts your grocery receipt. Plan a week of cheap dinners, shop by real pack prices, and watch your savings pile up in the Stash.

## Keywords (100, no spaces)
`ideas,family,mealprep,shopping,pantry,receipt,save,money,frugal,food,weekly,cooking,recipes,easy`

## Description (4000)
Rascal plans a week of cheap dinners that fit your budget, then prices your grocery list the way you actually shop: by the pack.

Tell Rascal how many mouths you're feeding, what you can spend, what you don't eat and what's in your kitchen. In under a minute you get a week of dinners, an honest price range, and one shopping list.

WHAT YOU GET
• A week of dinners within your budget, with the cost of every meal
• A grocery list grouped by aisle and priced by real pack sizes (no $0.30 onions)
• Swap any dinner and see what it does to your total
• Never ignores allergies, no-go foods or the equipment you own
• Cook mode: one big step at a time, timers, and the screen stays on
• Raid your pantry: tick what you already have and it comes off the bill
• Scan your receipt: see what you really spent, what you saved, and let Rascal learn the prices you pay
• The Stash: watch your savings add up, week after week

ABOUT THE PRICES
Prices are estimates built from US average grocery prices and what you teach Rascal with your receipts. Your store's prices will differ.

FREE, AND HONEST ABOUT BILLING
Plan a week, see its price and cook your first recipe free. Rascal Premium unlocks every recipe, unlimited swaps and the grocery list: 7 days free, then $34.99 per year, or $7.99 per month with no trial. We remind you the day before your trial ends. Cancel anytime in Settings > Subscriptions.

Made for US kitchens and US prices.

## What's New (first release)
Welcome to Rascal! Plan a week of cheap dinners, shop by real pack prices, cook step by step, and scan your receipt to see what you saved.

## Subscription metadata (App Store Connect → Subscriptions)
| Product | Display name | Description |
|---|---|---|
| `rascal.premium.annual` | Rascal Premium (Yearly) | Every recipe, unlimited swaps and the grocery list. 7 days free, then $34.99 a year. |
| `rascal.premium.monthly` | Rascal Premium (Monthly) | Every recipe, unlimited swaps and the grocery list. $7.99 a month. |

Group display name: Rascal Premium. Review screenshot: the paywall (`screenshots/iphone-6.9/08-11-paywall.png`).
Annual plan: add the introductory offer (Free, 7 days, new subscribers, United States).

## Screenshots (iPhone 6.9", 1290 x 2796, in `screenshots/iphone-6.9/`)
1. Cheap dinners that don't taste cheap: the week
2. Priced like you actually shop: the grocery list
3. Cook it, step by step: cook mode
4. Watch your Stash grow: home
5. Scan your receipt, see what you saved: receipt reveal
6. Never ignores your no-go foods: allergies and kitchen
7. Raid your own pantry: pantry
8. Free week, clear trial, cancel anytime: paywall

6.9" images are accepted for all iPhone sizes. An iPad set is not needed: the app is iPhone-only.

## App Privacy ("nutrition label")
Answer: **Data Not Collected.**

- No account, no analytics, no advertising, no third-party SDKs that collect data.
- Household answers, the week, pantry, history and receipt prices stay on the phone.
- Receipt photos are read on the phone (Apple's Vision text recognition) and are not stored or uploaded.
- Purchases are handled by Apple; Rascal never sees payment details.
- If analytics or crash reporting is added later, update this label first.

## Age rating answers
All "None": no violence, sexual content, profanity, horror, gambling, contests, medical advice or unrestricted web access.
(The app names allergens as a filter. It does not give medical advice; the Rules screen tells people to read labels.)

## Export compliance
Uses no encryption beyond what Apple's system frameworks provide: answer **No** (the app sets `ITSAppUsesNonExemptEncryption = false`).

## Notes for App Review
Rascal has no sign-in. To see everything:
1. Tap "Let's go", then Next, then "Plan my week" to generate a week.
2. The first recipe and one swap are free. Opening a second recipe or the grocery list shows the paywall, which can be tested with a sandbox Apple ID.
3. Cook mode: open a recipe, then "Start cooking". Receipts: on the home screen tap "Scan receipt" (camera and photo library need a real device; "Type the total" works anywhere).
4. Subscriptions: yearly (7 days free, then $34.99) and monthly ($7.99). "How to cancel" and "Manage plan" are on the paywall and the Me screen.
5. Notifications are local only (dinner reminders, cooking timers, trial-end reminder).

## Before you submit (still manual)
- [ ] Privacy policy published and its URL entered
- [ ] Support URL entered
- [ ] Annual subscription: free trial offer, display name, description, review screenshot
- [ ] Monthly subscription created ($7.99, US)
- [ ] Paid Apps agreement, tax and banking active
- [ ] Upload the 8 screenshots, paste the text above, pick the TestFlight build
- [ ] Add the real renewal and cancel wording check on the paywall with a sandbox purchase
