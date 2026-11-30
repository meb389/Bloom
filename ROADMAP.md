# Brew Journal roadmap

Ideas saved for later. Not started.

## Featured beans from partners

A "Featured beans" section that highlights coffees from partner roasters.

Requested 2026-11-29. Open questions to settle before building:

- **Where it lives:** its own spot at the top of the Beans tab, or a section on Palate. Palate could match partner beans to "Your ideal cup".
- **How content gets in:** the app is local-only with no accounts or server. Featured beans need either a list bundled with each app update, or a small hosted JSON feed the app fetches. A feed lets you change partners without shipping an update.
- **One-tap add:** "Add to my library" copies a featured bean (name, roaster, origin, process, roast, tasting notes, photo) into the user's own beans so they can log brews against it.
- **Disclosure:** clearly label partner content (e.g. "Partner" or "Sponsored") to meet App Store and advertising rules.
- **Links out:** optionally a "Buy from roaster" link. Physical goods sold outside the app are fine, unlike tips, which must use In-App Purchase.
- **Privacy:** fetching a feed shouldn't send any user data. Keep it a plain download so the app stays account-free.

## My gear: configurable brew methods and grinders

Let people keep a list of the brew methods and grinders they actually own, and add or remove items from it.

Requested 2026-11-29. Open questions to settle before building:

- **Where it lives:** a "My gear" screen, reached from a settings button or from an "Edit list…" item at the bottom of the method and grinder menus on Log a Brew.
- **Starting list:** methods start from today's 9 suggestions (Pour Over, Espresso, AeroPress, French Press, Chemex, Moka Pot, Cold Brew, Drip, Siphon). Grinders start empty, or from grinders already typed into past brews.
- **Custom methods need a timing style:** each method maps to a timing screen in `BrewStyle.swift` (bloom & pulses, pre-infusion & extraction, heat & flow, steep & dilute, brew & drawdown). A user-added method, e.g. "Clever Dripper" or "Kalita Wave", should let them pick which style it uses, defaulting to bloom & pulses. This could replace today's name matching.
- **Removing something already used:** old brews keep the method or grinder name they were saved with. Removing an item only hides it from the menus.
- **Extras worth considering:** reordering, a default method or grinder for new brews, and per-grinder notes (e.g. "clicks", or the grind range for espresso vs. pour over).
- **Storage:** a small SwiftData model, local and account-free like everything else.

## Recommendations on Palate

A "Recommended for you" section on the Palate tab, based on the flavor profile of the brews you rate highest (the same weighted 5★/4★ profile behind "Your ideal cup").

Requested 2026-11-29. Open questions to settle before building:

- **What gets recommended:** any mix of these:
  - beans already in your library that match your profile but haven't been brewed lately
  - origins, processes and roast levels to try next, based on what your top-rated brews share
  - brew tweaks, e.g. "your 5★ cups were brewed hotter and at a tighter ratio"
  - later, partner beans that match your ideal cup (see Featured beans above)
- **How it's worked out:** on the device, with simple rules over your own brews and no server, so the app stays local-only. Each recommendation shows a one-line reason ("Because you love washed Ethiopians with high acidity").
- **When it appears:** gated like "Your ideal cup" (4+ rated brews across 4+ beans) so early suggestions aren't based on one or two cups.
- **Feedback:** possibly a "Not for me" option to hide a suggestion, stored locally.
- **Placement:** directly under "Your ideal cup", since it builds on the same profile.

## Usage analytics (event tracking)

An event-tracking back end to see how the app is used: which screens and features people use, where they drop off, and what to improve next.

Requested 2026-11-29 for the near future. **Chosen provider: Google Firebase Analytics** (decided 2026-11-29). It pairs with AdMob below. Open questions to settle before building:

- **Firebase setup:** create a Firebase project, add `GoogleService-Info.plist`, add the Firebase SDK with Swift Package Manager, and call `FirebaseApp.configure()` at launch. Use custom events through the wrapper below. Turn off collection of the advertising ID unless ads need it.
- **Privacy promise:** this is the first time data would leave the device, so the app's "local-only" pitch changes. Keep events anonymous: a random install ID, no accounts, and no bean names, notes, photos or other free text people type. Decide whether it's on by default with an opt-out in settings, or opt-in.
- **App Store requirements:** update the App Privacy answers ("Usage Data", not linked to identity). App Tracking Transparency isn't needed as long as data isn't combined with other companies' data for ads.
- **First events worth tracking:**
  - app opened, onboarding finished
  - bean added (with or without a photo), brew logged (method and timing style only)
  - timing screen used, "Use last settings" or "Brew again" used
  - ideal cup unlocked, Palate opened
  - rating prompt answered (love it / not really / not now)
  - tip jar opened, tip bought
- **Code shape:** a single small `Analytics.track(_:)` wrapper, so the provider can be swapped and events stay consistent. No events in debug builds unless switched on.

## Ads with Google AdMob

Show ads through Google AdMob, alongside Firebase Analytics.

Requested 2026-11-29. Open questions to settle before building:

- **Placement:** keep ads out of the way of logging a brew. Candidates:
  - a small banner at the bottom of the Brews and Beans lists
  - a native ad card styled to match the cream and green theme
  - no ads on Log a Brew, the timing screen, bean forms or the splash screen
  - avoid full-screen interstitials, which clash with a calm journaling app and hurt ratings
- **Tracking permission (ATT):** personalized ads use the advertising ID, which requires Apple's "Allow tracking?" prompt. Without permission, show non-personalized ads. Decide when to ask: after the first brew is logged, not on first launch.
- **Consent in the EU/UK:** use Google's User Messaging Platform (UMP) SDK for the GDPR consent form before ads load.
- **App Store privacy answers:** change to include identifiers, usage data and advertising data, some "used to track you". This is a big change from "Data not collected", so update the description and any "no tracking" wording.
- **Setup:**
  - an AdMob account and app ID
  - `GADApplicationIdentifier` and Google's `SKAdNetworkItems` list in `Info.plist`
  - an ATT usage description
  - the Google Mobile Ads SDK via Swift Package Manager
  - Google's test ad unit IDs in debug builds
- **How it fits with the tip jar:** consider a "Remove ads" In-App Purchase (one-time or a tip tier), or hide ads for anyone who has tipped. Tips alone may feel odd next to ads.
- **Kids and sensitive content:** mark the app as not directed at children, and block ad categories that don't fit (gambling, alcohol if wanted) in the AdMob console.

## Before release

Already noted in code:

- [ ] Set `AppConfig.developerEmail` (currently a placeholder)
- [ ] Set `AppConfig.appStoreID` once the app is in App Store Connect
- [ ] Create the three consumable tip products in App Store Connect (IDs in `TipJar.swift`)
- [x] Replace the placeholder bundle ID with your own (now `com.mb.brewjournal`)
