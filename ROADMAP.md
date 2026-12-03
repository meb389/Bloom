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

## Preferences across every bean and brew variable

Expand the Palate preferences (today "Your ideal cup" in `PalateInsights.swift`) beyond the five flavor axes, so they cover every variable we track.

Requested 2026-12-03. Open questions to settle before building:

- **Variables to cover:**
  - bean: origin, region, producer, varietal, process, roast level, altitude, roaster, roaster's tasting notes
  - brew: method, grinder and grind setting, ratio (dose to water), water temperature, brew time, flavor notes
- **How preferences are worked out:** reuse the same weighting as today (4.5★+ count double, 4.0–4.4★ once, under 2★ counts as disliked). For text fields like origin or process, find the values that show up most among loved brews. For numbers like temperature or ratio, show the range of your best cups.
- **Messy text:** fields are typed freely, so "Ethiopia", "ethiopia" and "Ethiopia " should count as one. Trim spaces, ignore case, and consider suggesting common values (process, roast level) as people type.
- **Altitude:** stored as text today. Parse it into a number (e.g. "1,900 masl", "1800–2000m") before grouping it into bands.
- **Enough data:** only show a preference when it rests on a few brews across more than one bean, like the 4+ brews across 4+ beans gate for "Your ideal cup".
- **How it reads:** short lines such as "You favor washed, light-roast Ethiopians" and "Your best pour overs were 93–95°C at about 1:16". Include an "avoid" line where dislikes are clear.
- **Feeds the next sections:** the same profile drives "Recommendations on Palate" above and the brew method recommendations below.

## Recommended brew methods for a bean

Suggest how to brew a bean based on the bean itself and the user's preferences.

Requested 2026-12-03, for later. Builds on the expanded preferences above. Open questions to settle before building:

- **What gets recommended:** a brew method (e.g. pour over vs. espresso), with starting settings: ratio, water temperature, grind, and brew time.
- **Where it shows:** on a bean's detail screen ("Try it as…"), and as a suggestion on Log a Brew once a bean is picked.
- **What it's based on:**
  - **the bean:** general rules of thumb, e.g. light washed coffees often suit pour over at higher temperatures, darker roasts often suit espresso, French press or moka pot at lower temperatures, and naturals can shine in immersion or AeroPress
  - **your history:** methods and settings behind your best-rated brews of similar beans (same origin, process or roast)
  - **this bean so far:** if you've already brewed it, build on your best brew of it, or suggest a change when ratings were low
- **Only your gear:** limit suggestions to methods you own, once "My gear" (above) exists.
- **Show the reason:** a one-line "why" for each suggestion, e.g. "Your best light naturals were AeroPress at 90°C".
- **Starting a brew:** one tap to start Log a Brew with the suggested method and settings filled in.
- **On the device:** simple rules over your own data, no server, so the app stays local-only.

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

## Marketing site on S3

A basic marketing site for Brew Journal, hosted on Amazon S3, replacing the GitHub Pages site in `docs/`.

Requested 2026-12-02. **Site built** in `site/` (home, privacy, terms, support); see `site/README.md`. Still to do: hosting, domain and switching over.

- **Pages:** a home page (what the app does, screenshots from `AppStoreAssets`, an App Store badge), plus the existing privacy and support pages moved over from `docs/privacy.md` and `docs/support.md`.
- **How it's built:** plain static HTML/CSS, or a small static site generator. No server needed.
- **Hosting:** an S3 bucket with CloudFront in front for HTTPS (S3 website hosting alone doesn't serve HTTPS), and a certificate from AWS Certificate Manager.
- **Domain:** buy a domain (e.g. through Route 53) so the URLs don't change if hosting moves again.
- **Deploying:** a simple `aws s3 sync` script, plus a CloudFront cache invalidation.
- **Switching over:** once it's live, update the Privacy Policy URL, Support URL and Marketing URL in App Store Connect, then turn off GitHub Pages. Check nothing else still points at the old `github.io` links.
- [x] **Store links:** `APP_STORE_URL` in `site/main.js` set to `https://apps.apple.com/app/id6840982522` (2026-12-03). If an Android version ever ships, add a Google Play badge and link too.
- [x] **Redeploy the site** so the download buttons go live (done 2026-12-03) (`aws s3 sync` + CloudFront invalidation, see `site/README.md`).

## Dedicated email address

A Brew Journal email address instead of a personal address.

Requested 2026-12-02. **Created 2026-12-02: `support@brewjournalapp.com`.** Update every contact point that uses `mitchbrudel@icloud.com` today:

- [x] `AppConfig.developerEmail` in `Bloom/Models/AppConfig.swift` (thumbs-down feedback emails go here)
- [x] `docs/privacy.md`, the Contact section
- [x] `docs/support.md`, in two places
- [x] `site/` pages: `index.html`, `privacy.html`, `terms.html`, `support.html` (mailto links and footers)
- [ ] App Store Connect: the support contact and App Review contact details
- [x] AWS account (created with the new address)
- [ ] Use it for the new Firebase, Google Ads, AdMob and Meta accounts, so they aren't tied to a personal address

## Install tracking with Google Firebase

Use Firebase to see installs that come from Google, e.g. Google Ads app campaigns.

Requested 2026-12-02. Builds on the Firebase setup in "Usage analytics" above. Open questions to settle before building:

- **How installs are counted:** Firebase logs `first_open` automatically. Link the Firebase project to Google Ads and import `first_open` as a conversion so Google Ads can count installs and optimize campaigns.
- **Attribution on iOS:** without App Tracking Transparency permission, Google relies on SKAdNetwork and aggregated modeling, so install numbers per campaign are estimates. Add Google's `SKAdNetworkItems` to `Info.plist` (shared with AdMob).
- **Advertising ID:** decide whether to collect the IDFA. Doing so needs the ATT prompt and changes the App Privacy answers.

## Meta SDK

Add the Meta (Facebook) SDK later to measure installs and events from Meta ads (Facebook and Instagram).

Requested 2026-12-02, for later, after Firebase. Open questions to settle before building:

- **Setup:** a Meta developer app, the Facebook SDK via Swift Package Manager, app ID and client token in `Info.plist`, and Meta's `SKAdNetworkItems`.
- **Events:** send only install and a few key events (e.g. brew logged) through the same `Analytics.track(_:)` wrapper, with no free text.
- **Tracking:** Meta's ad measurement depends on ATT permission. Share one ATT prompt with AdMob and Firebase, and turn off advertiser tracking when permission is denied.
- **Data use:** turn off automatic event logging and advertiser ID collection until consent rules are settled.

## Update store listing and privacy policy after Firebase and Meta

Adding Firebase and Meta means data leaves the device and goes to third parties, so the public promises have to change before those releases ship.

Requested 2026-12-02. To do in the same release that adds each SDK:

- [ ] **App Store Connect, App Privacy answers:** change from "Data not collected" to list usage data, identifiers and any data used to track, per SDK.
- [ ] **Privacy policy:** name Google (Firebase, Google Ads, AdMob) and Meta as third parties, say what each receives and why, and how to opt out. Remove "local-only" or "no tracking" wording that's no longer true.
- [ ] **`PrivacyInfo.xcprivacy`:** add the collected data types and tracking domains. Check the Firebase and Meta SDKs ship their own privacy manifests.
- [ ] **Store listing:** update the description, promotional text and screenshots that mention privacy or "no tracking".
- [ ] **In-app:** the ATT usage description, any opt-out setting, and the EU/UK consent form.
- [ ] **Support page and marketing site:** update any privacy claims there too.

## Bugs

### "Finished" callout looks broken on iPhone 12

Reported 2026-12-03: the "Finished" callout looks messed up on an iPhone 12 (a 390-point-wide screen, narrower than the Pro Max sizes used for screenshots).

- [ ] **Confirm which screen it is and get a screenshot.** Likely candidates:
  - the "Finished" badge on a bean card in the Beans list (`BeanViews.swift`, around line 104). It shares a row with the stars, rating and brew count, so on a narrow screen it may wrap, squash or get cut off
  - the "Finished" option in the Beans filter (All / On Shelf / Favorites / Finished), which may truncate with four options
  - the "Mark bag finished" / "Back on the shelf" button on a bean's detail screen
- [ ] **Fix:** stop the badge text wrapping (`.fixedSize()` / `.lineLimit(1)`), let the row wrap onto two lines when there isn't room, or move the badge next to the bean name.
- [ ] **Check:** test in the iPhone 12 / 13 mini / SE simulators and at larger Dynamic Type sizes.

## Before release

Already noted in code:

- [x] Set `AppConfig.developerEmail` (now your iCloud address; switch it to the new address, see "Dedicated email address")
The app is live on the App Store (as of 2026-12-03): https://apps.apple.com/us/app/brew-journal-coffee-log/id6840982522

- [x] Set `AppConfig.appStoreID` (`6840982522`, set 2026-12-03). Takes effect in the next App Store update.
- [x] Create the three consumable tip products in App Store Connect (IDs in `TipJar.swift`)
- [x] Replace the placeholder bundle ID with your own (now `com.mb.brewjournal`)
