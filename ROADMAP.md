# Brew Journal roadmap

The app is live on the App Store (since 2026-12-03): https://apps.apple.com/us/app/brew-journal-coffee-log/id6840982522

## Up next

### Ship version 1.5.02

The project is at version 1.5.02, build 1, on `main` (pushed 2026-12-09). The App Store has only had 1.0 for sure. Check App Store Connect for whether any later version went out, because everything below that hasn't is in this update.

**On `main`, not yet confirmed on the App Store:**
- Dial-in helper: "Help me dial in" on a brew, one suggested change, and the tip offered in Log a Brew once the same method is picked (see "Dial-in helper")
- "Try it as…": other brew methods suggested for each bean, on the bean screen and in Log a Brew (see "Recommended brew methods for a bean")
- Saved recipes, and sharing them as links (see "Saved recipes")
- Sharing brews as links (see "Share recipes and brews with others")
- A tidier Log a Brew: Beans, Recipe, Brew and Settings sections, with each suggestion next to the fields it fills in
- Bag tracking: bag size, brews left, running-low badge, Mark finished, Start a new bag (see "Bag tracking")
- Fix: the "Finished" badge no longer wraps on iPhone 12/13-sized screens (see "Bugs")
- The thumbs-up rating prompt opens the App Store review page (`AppConfig.appStoreID`, `6840982522`)

**Store listing** (copy in `AppStoreAssets/listing.md`):
- [x] Description: dial-in, "Try it as…", and saved and shared recipes added
- [x] What's New written for the dial-in release
- [ ] Rename the What's New heading in `listing.md` from 1.5.01 to 1.5.02
- [ ] If bag tracking and brew sharing haven't shipped yet, add them to What's New and to the description (the beans section doesn't mention bag tracking)
- [ ] **Promotional text** (170 characters, can change any time): consider leading with the dial-in helper
- [ ] **Keywords:** consider "dial in" or "bag" if there's room in the 100 characters
- [ ] **Screenshots (optional):** the dial-in screen, "Try it as…", or the Bag card. Raw screens are in `AppStoreAssets/raw/`.
- [ ] **Marketing site:** add the dial-in helper, method suggestions, recipe sharing and bag tracking to `site/index.html`, then redeploy (see `site/README.md`)

**Links (brews and recipes):**
- [ ] **Deploy the site** with the steps in `site/README.md` (`r.html` goes up as `/r`, and the association file as JSON). Then check `https://www.brewjournalapp.com/.well-known/apple-app-site-association` loads. Shared links open a broken page until this is done.
- [ ] **Try a real Universal Link on a phone:** install a build, send yourself a link in Messages, tap it
- [ ] When archiving, let Xcode add the Associated Domains capability to the App ID (automatic signing should do it)

**Release checklist:**
- [x] Version 1.5.02 set (higher than anything on the App Store)
- [ ] Raise the build number for every upload (it's 1)
- [ ] **Upgrade test:** install the current App Store version on a phone, log a few brews, then install the new build over it. Check your data is still there, and that bag size, saved recipes and dial-in tips work on existing beans and brews. (Only fresh installs were tested so far.)
- [ ] **On a device:** tap through "Start a new bag", the rating prompt, and a dial-in tip from start to finish
- [ ] Archive, upload, then in App Store Connect create the version, pick the build, add the What's New text, and **Submit for Review** (uploading alone doesn't submit it)

### Back burner: build on the shareable card design

Put on hold 2026-12-04 in favor of "Share recipes and brews with others". The current design is saved in `design/share-cards.html` (open it in a browser). See "Shareable brew cards" below for the decisions so far.

- [ ] Review the saved design and settle the open questions: keep the cup photo on the brew or not, which fields the toggles cover, and the no-photo plain card
- [ ] Mock the plain cream card (no photo) to match the photo cards
- [ ] Lay out both cards at full size (1080 × 1080 and 1080 × 1920) with real fonts, so they can be built in SwiftUI
- [ ] Decide whether a "Get this recipe" QR code goes on the card (ties into "Share recipes and brews with others")

### Later: more ways to share
- [ ] QR codes for share links (fits the share cards)
- [ ] `.brewjournal` files for AirDrop

### Short term: look up roasters and beans with the Loffee Labs API

Requested 2026-12-05. Use the Loffee Labs coffee database so people can find their coffee instead of typing it in, and browse coffees they might like.

**What Loffee Labs offers** (read from loffeelabs.com/developers on 2026-12-05)
- **Bean Base API v2** at `https://api.loffeelabs.com/api/v2`, with an `Authorization: Bearer <key>` header. Keys come from the Developer Dashboard.
- `GET /beans` searches and lists beans: `search=` for full text, plus filters for roaster, origin, region, producer, variety, process, roast type (Filter / Espresso / Omni), roast degree, tasting tag, price and elevation, and `exclude_` to filter something out. Paged with `page` and `limit`.
- `GET /roasters`, `/origins`, `/varieties` and `/processes` are free, need no key, and are handy for filter pickers.
- A bean record maps onto ours: `roast-name` → name, `roaster`, `origin`, `region`, `producer`, `variety` → varietal, `process`, `degree` → roast level, `min-elev`/`max-elev` → altitude, `tasting` → tasting notes, `image` → photo. Extras: `id`, `link` (probably the roaster's page), price and grams, `soldout`/`available`.
- **Tiers:**
  - **Free:** latest 1,000 beans, 2,000 beans a day, 1 request every 3 seconds, and no images or tasting tags.
  - **Developer** (Patreon membership): all ~25,000 active beans, 2 requests a second, images included, and `/beans/sync` to download changes since a date.
  - **Commercial:** negotiated.
- **Terms:**
  - Free and Developer are meant for personal, indie and non-commercial projects.
  - Wider commercial use needs a Commercial agreement.
  - Attribution is required.
  - The site's content, graphics included, can't be reused without written permission.
  - Raw data can't be redistributed as a standalone database.
  - Access can change without notice.
  - The data is scraped from roasters' public sites.

**Before building**
- [ ] **Talk to Loffee Labs** (keith@loffeelabs.com, from their terms): does Brew Journal (a free app with a tip jar) count as indie or commercial use? What does it cost? Can the app show and save bean photos? Can we cache results? What attribution do they want in the app?
- [ ] **Don't call the API straight from the app with one shared key.** Every user would share its rate limit (1 request every 3 seconds on Free, 2 a second on Developer), and the key would ship inside the app. Options:
  - A small proxy on the existing AWS setup that holds the key and caches results.
  - A server job that uses `/beans/sync` to keep a copy, with the app searching that copy. Check with Loffee Labs that this doesn't count as redistributing.
- [ ] **API key:** the repo is public, so the key goes in the proxy's settings or a git-ignored file, never in git
- [ ] **Privacy:** searches and filters go to our proxy and on to Loffee Labs. That changes "nothing leaves your phone", so check the App Store privacy label, the privacy policy and the "Private by design" listing copy. Send the search text only: no IDs, no journal data.
- [ ] **Offline:** the app works fully offline today. Searching needs a connection, so manual entry must always stay one tap away.
- [ ] **Data quality:** the data is scraped, so the review step before saving matters. Show the attribution and a "From Loffee Labs Bean Base" label on imported beans.

**Add beans: search first**
- [ ] "Add beans" opens a search screen (by coffee name or roaster) instead of the blank form
- [ ] Results show name, roaster, origin and process. Tapping one shows the details with an "Add to library" button.
- [ ] Adding pulls in every field the app supports (roaster, origin, region, producer, varietal, process, roast level, altitude, tasting notes, photo), then opens the normal bean form to review and add bag size and roast date before saving
- [ ] No result, no connection, or "Enter it myself": fall back to today's entry flow, carrying over whatever was typed as the coffee name
- [ ] Keep the Loffee Labs bean `id` on beans added this way, so the same coffee can be matched later and duplicates skipped

**New screen: discover coffees**
- [ ] A new screen for browsing the database by filters the API supports: origin, process, roast degree, filter or espresso roast, roaster, roaster region, tasting tags, price and elevation. Option to hide sold-out coffees. Decide where it lives: a section on Beans, its own tab, or tied into Palate's ideal cup.
- [ ] **Filters start from the user's taste:** once Palate has enough rated brews to know their preferences, open the screen with filters already set from them. Show a short "Based on your Palate" note, and let people change or clear any filter.
  - Favorite flavor notes and ideal cup (e.g. bright acidity, plenty of sweetness) → tasting tags (e.g. Floral, Berries, Chocolate)
  - Origins, processes and roast levels of their best-rated beans → origin, process and roast degree
  - Methods they brew most → roast type (espresso methods → Espresso or Omni, others → Filter or Omni)
  - Things they tend to avoid → `exclude_` filters (e.g. exclude a process they rate low)
  - Not enough ratings yet: open with no filters set, and a hint to rate a few brews so suggestions can be personalized
  - Matching Palate's words to Loffee Labs' tasting tags needs a small mapping table. Build it once the API's tag list is confirmed.
  - Ties into "Preferences across every bean and brew variable" and "Recommendations on Palate" below, which work out these preferences
- [ ] Results list, with a detail view for each coffee
- [ ] **Wishlist:** add a coffee to a wishlist from the results or detail view. New SwiftData model, so plan the migration and test upgrading from the App Store version.
- [ ] From the wishlist: "Add to library" when you buy the bag, and remove when no longer wanted
- [ ] Optional: a "Buy from roaster" link using the bean's `link` field (physical goods are fine outside In-App Purchase)
- [ ] Overlaps with "Featured beans from partners" and "Recommendations on Palate" below: settle how they fit together

### Open items
- [ ] Bag tracking: let people correct grams left by hand
- [ ] Optional: turn off the old GitHub Pages site and remove `docs/`
- [ ] When creating Firebase, Google Ads, AdMob and Meta accounts, use `support@brewjournalapp.com`
- [ ] **Set up AppTweak tracking for Brew Journal:** add the app, track its keyword rankings (start with the ones in `AppStoreAssets/listing.md`) and add similar coffee journal apps as competitors

## Privacy impact at a glance

Sorted 2026-12-05 against today's promises:
- **Privacy policy:** "Brew Journal doesn't collect your data… no analytics, ads or tracking", and nothing is "sent to us or to anyone else".
- **App Store privacy label:** "Data Not Collected".
- **Listing:** "Private by design… Your journal is stored on your iPhone."

**Big changes: privacy label, privacy policy, `PrivacyInfo.xcprivacy` and listing copy** (see "Update store listing and privacy policy after Firebase and Meta")
- **Usage analytics (Firebase):** usage data and identifiers go to Google
- **Install tracking with Firebase:** linked to Google Ads, and the advertising ID if collected (needs the ATT prompt)
- **Ads with AdMob:** identifiers and ad data, some "used to track you". Needs the ATT prompt, the EU/UK consent form, and removing "no ads" and "no tracking" everywhere.
- **Meta SDK:** install and event data to Meta, with tracking tied to the ATT prompt
- **Loffee Labs bean search and discover:** search text and filters (including ones set from Palate) leave the phone for our proxy and Loffee Labs.
  - The label may still be "Data Not Collected" if nothing is stored or linked to a person. Confirm when building.
  - The policy and "Private by design" copy need a line about searches either way.

**Wording only: privacy policy and listing copy, the label stays "Data Not Collected"**
- **iCloud sync and backup:** the journal syncs to the user's own iCloud. Update "stored on your iPhone" in the policy and the listing.
- **Brew sharing (already shipped):** the policy says nothing is "sent to us or to anyone else". Add a line saying that when people choose to share a brew, the details travel inside the link, aren't uploaded anywhere, and leave out notes and photos. Recipe sharing, QR codes and `.brewjournal` files fall under the same line.
- **Featured beans from partners:** the app downloads a feed from our site and sends no user data. Add a line to the policy. "Partner" or "Sponsored" labels are an advertising-disclosure rule, not a privacy one.
- **Shareable brew cards:** the policy and the camera permission text say the camera is for coffee bags only. Widen both to cover photos of your cup.

**No privacy changes: everything stays on the phone**
- My gear
- Recommendations on Palate
- Preferences across every variable
- Recommended brew methods, and changing methods as a bean ages
- Bag tracking (correcting grams, freshness labels, local reorder reminders)
- How a bag changes with age
- Brew timer Live Activity
- Scan the bag (on-device Vision)
- Dial-in helper and dial-in history
- Saved recipes
- Siri and Shortcuts
- Year in review
- Exporting the journal (the user shares the file themselves)

## Ideas and planned features

Saved for later. Not started unless marked.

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

Requested 2026-11-29. **Built 2026-12-12** on the `palate-recommendations` branch (`Models/PalateRecommendations.swift`). Under "Your ideal cup", with the same gate (4+ rated brews across 4+ beans). Two lines at a time, each with a reason, rotating through the full list each time Palate opens. A badge on the Palate tab when the app opens with recommendations waiting, cleared once Palate is opened. Kinds of line:
- **Brew next:** up to three unrated beans on the shelf that shares the origin, process or roast level of your 4★+ brews
- **Brew again:** up to three beans you rate 4★+ on average that you haven't brewed for 4+ days
- **Look for next:** the origin, process and roast level most of your 4★+ brews share (from 2+ beans)
- **Conflicting ratings:** traits for "Brew next" and "Look for next" are scored net of dislikes (loved brews add their weight, 4.5★+ double; brews under 2★ take one off). A trait must keep half the loved weight, have 2+ rated brews, and average above your overall rating, so a trait you love and hate about equally isn't recommended. "Flavors you love" also ranks notes on 2+ brews first, and "Less your thing" only names notes on 2+ brews.
- **Brew tweaks:** per method with 4+ rated brews, how your 4★+ ones differ in temperature (1.5°C+) or ratio
- **Aging:** the days off roast where your filter or espresso ratings peak (see "How a bag changes with age")
- **"Not for me"** in each line's ⋯ menu hides it on this device, with "Show hidden suggestions" to undo
- Not built: partner beans, and flavor-axis matching for beans (needs more data than the bean fields give)

Original notes:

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

Requested 2026-12-03. **First part built 2026-12-07** (on `main`): "Try it as…" suggests other methods with starting settings and a one-line reason, on the bean screen and in Log a Brew (it hides once a method is picked). **Aging added 2026-12-12** (branch `palate-recommendations`, see below). Not built yet: limiting suggestions to your own gear (needs "My gear"). Original notes:

- **What gets recommended:** a brew method (e.g. pour over vs. espresso), with starting settings: ratio, water temperature, grind, and brew time.
- **Where it shows:** on a bean's detail screen ("Try it as…"), and as a suggestion on Log a Brew once a bean is picked.
- **What it's based on:**
  - **the bean:** general rules of thumb, e.g. light washed coffees often suit pour over at higher temperatures, darker roasts often suit espresso, French press or moka pot at lower temperatures, and naturals can shine in immersion or AeroPress
  - **your history:** methods and settings behind your best-rated brews of similar beans (same origin, process or roast)
  - **this bean so far:** if you've already brewed it, build on your best brew of it, or suggest a change when ratings were low
  - **the bag's age:** see "Changing methods as a bean ages" below
- **Only your gear:** limit suggestions to methods you own, once "My gear" (above) exists.
- **Show the reason:** a one-line "why" for each suggestion, e.g. "Your best light naturals were AeroPress at 90°C".
- **Starting a brew:** one tap to start Log a Brew with the suggested method and settings filled in.
- **On the device:** simple rules over your own data, no server, so the app stays local-only.

### Changing methods as a bean ages

Requested 2026-12-03. **Built 2026-12-12** on the `palate-recommendations` branch (`Models/Freshness.swift`):
- **Freshness card** on the bean screen: "Day 12 off roast", the stage for each way you brew (resting, at its best, past its peak, getting old), and whether that comes from your ratings or the general guide
- **General windows** by roast level for filter and espresso (espresso rests longer, darker roasts peak and fade sooner). Cold brew is treated as forgiving.
- **Your own window** once you have 6+ rated, dated brews of filter or espresso across 3+ beans: the week-long stretch (widened into neighbouring weeks) rating 0.3★+ above your average. Before it, after the general resting days, the card says "good for filter, best around days 14–20".
- **"Try it as…"** scores methods by the bag's age too: resting beans steer away from espresso and toward immersion; fading and old beans toward AeroPress, French press, moka pot and cold brew. The reason line says why ("Day 38 off roast: AeroPress brings out body and sweetness as acidity fades").
- **Log a Brew** shows a gentle note under the date when the chosen method doesn't suit the bag's age, e.g. espresso at day 6
- Not built: per roast level or process learned windows (learned windows are per filter/espresso only), the per-bag aging chart, nudges, and freezing

Original notes: Suggest switching brew methods, or adjusting the recipe, as a bag ages, so the last third of a bag is still enjoyable.

- **Rules of thumb to start with:**
  - **very fresh (first few days):** lots of CO₂ makes espresso gush and pour overs bloom unevenly. Suggest immersion (French press, AeroPress, Clever), or a longer bloom, while it rests.
  - **peak window:** the methods that show off clarity and acidity, e.g. pour over for light roasts and espresso once it has rested (often 7–14+ days)
  - **fading (past the peak):** acidity and aroma drop, so lean on body and sweetness: French press, AeroPress, moka pot, or cold brew. For pour over, a finer grind and hotter water help. For espresso, a finer grind and shorter ratio help.
  - **end of an old bag:** cold brew, which is forgiving of stale coffee
- **Your own data first:** once the ideal-aging section has learned your windows, use them, e.g. "Your naturals fell off for pour over after day 25, but you still rated French press 4★+ at day 30".
- **Per bean type:** the windows differ by roast level and process (darker roasts and naturals usually peak and fade sooner), and by method (espresso usually wants more rest than filter).
- **How it shows:**
  - a line on the bean's detail screen, e.g. "Day 28: try it as cold brew or French press"
  - a gentle suggestion on Log a Brew when the chosen method is outside this bag's best window for it
  - optionally, a nudge as a favorite bag leaves its pour over window
- **Only your gear:** suggest methods you own (see "My gear").
- **Show the reason:** e.g. "Acidity drops after about day 21 for light roasts, and your French press brews held up better".
- **One tap:** start Log a Brew with the suggested method and adjusted settings filled in.

## iCloud sync and backup

Keep a user's journal safe across devices and when they replace a phone, without adding accounts or a server of our own.

Requested 2026-12-03. **Suggested as the top priority** of the new ideas: today everything lives on one phone, so a lost or replaced iPhone loses the whole journal. Open questions to settle before building:

- **How it works:** SwiftData's built-in CloudKit sync to the user's own private iCloud database. We never see the data, and the app still needs no account.
- **Model changes CloudKit needs:** every property optional or with a default, no unique constraints, and optional relationships. Check `Bean` and `Brew` in `Models.swift`. Photos (`photoData`, external storage) sync as assets.
- **Setup:** the iCloud capability with CloudKit, a container (e.g. `iCloud.com.mb.brewjournal`), and Background Modes → Remote notifications. Deploy the CloudKit schema to production before release.
- **On or off:** on by default when the user is signed into iCloud, with a switch in settings. Show a short status ("Synced with iCloud").
- **Export:** a separate "Export my journal" as CSV (for spreadsheets) and JSON (full backup, could be imported later), shared through the share sheet.
- **Privacy wording:** data stays in the user's own iCloud, so "Data not collected" still holds. Mention iCloud in the privacy policy.

## Bag tracking: what's left and freshness

Track how much coffee is left in a bag and how fresh it is.

Requested 2026-12-03. Open questions to settle before building:

- [x] **What's left (built 2026-12-03):** an optional "Bag size" in grams on the bean form. Each brew's dose is taken off it (brews without a dose count as the bean's typical dose, the average of its last 5), giving "About 3 brews left".
  - Beans list: a "running low" badge at 5 or fewer brews left, plus a "Finished this bag? / Mark finished" button at 2 or fewer.
  - Bean screen: a Bag card with grams left, a progress bar and the brews-left estimate, with "Mark bag finished" at 2 or fewer.
  - "Start a new bag" in the bean's ⋯ menu resets the count for a fresh bag of the same coffee (brews before that don't count).
  - Thresholds are `Bean.lowBrewsLeft` and `Bean.nearlyEmptyBrewsLeft` in `Models.swift`.
- [ ] **Correcting the estimate:** let people adjust grams left by hand (e.g. after spilling or sharing beans).
- **Freshness:** use `roastDate` to show "Day 9 off roast". Label rough windows (resting, at its best, fading) that differ for espresso and filter. Keep the wording gentle, since this is a rule of thumb.
- [x] **Running out:** never marked automatically. The "Mark finished" button appears from 2 brews left.
- **Reminders (optional):** a local notification when a favorite bag is nearly empty, to reorder. No server needed.
- **Fits with:** the "Finished" badge (see Bugs) and Home Screen widgets.

## How a bag changes with age, and ideal aging

Track how a bag tastes as it ages, then learn the best days off roast for different kinds of beans and flavor profiles.

Requested 2026-12-03. Builds on bag tracking above. Open questions to settle before building:

- **No new data to enter:** every brew already has a date, and beans can have a `roastDate`, so "days off roast" for any brew is the brew date minus the roast date. Older brews get this for free once a roast date is set. Nudge people to add a roast date when adding a bean, since this needs it (and "Scan the bag" could read it off the label).
- **Per-bag aging chart:** on a bean's detail screen, plot each brew's rating and flavor sliders (acidity, sweetness, body, bitterness, aftertaste) against days off roast. It shows things like "acidity faded after day 20" or "best around days 10–16". Swift Charts, shown once a bag has 3+ rated brews across at least a week.
- **Separate the bag from the dial-in:** early brews are often lower because people are still dialing in, not because of age. Compare brews with similar settings where possible, or mark brews that used the dial-in helper's changes.
- **Your ideal aging, across bags:** group your brews by roast level, process, origin and method (espresso usually wants more rest than filter), then find the days-off-roast window where your ratings peak. E.g. "Your light washed coffees peak days 12–20 for pour over, your naturals earlier, days 7–14".
- **By flavor profile:** also show how the flavor axes you care about change with age, e.g. "If you love bright acidity, brew light roasts before day 18".
- **Enough data:** only show a learned window when it rests on several bags of that kind. Until then, use general rules of thumb (the windows in bag tracking), labeled as general guidance, not yours.
- **Using it:**
  - freshness labels on beans switch from general windows to your own ("In your sweet spot: days 12–20")
  - a gentle nudge when a favorite bag is entering or leaving its best window
  - feeds the "Preferences across every variable" profile (days off roast becomes one more variable) and brew method recommendations, including "Changing methods as a bean ages"
- **Freezing (optional, later):** a "Frozen on / thawed on" date, so frozen days don't count toward age.
- **On the device:** worked out from local data only.

## Brew timer on the Lock Screen (Live Activity)

Show the running brew timer on the Lock Screen and in the Dynamic Island, so people don't need to keep the app open with wet hands.

Requested 2026-12-03. Open questions to settle before building:

- **What it shows:** the current step from the timing screen (bloom, pulse 2 of 4, pre-infusion, steep…), a countdown to the next step, and the target weight for pour overs.
- **How:** ActivityKit with a widget extension, started and stopped from the existing timing screens in `BrewStyle.swift` / `PourScheduleView.swift`. Updated locally, no push server needed.
- **Alerts:** a short haptic or sound at each step change, with a setting to turn it off.
- **Ending:** when the brew finishes, tapping the Live Activity opens the app on the rating screen.

## Scan the bag

Fill in a new bean from a photo of its label.

Requested 2026-12-03. Open questions to settle before building:

- **How:** Apple's Vision text recognition, on the device. It reads the photo people already add to a bean.
- **What it fills in:** roaster, origin, region, producer, varietal, process, roast level, altitude, roast date and tasting notes. Simple matching against known words (e.g. "Washed", "Natural", "Gesha", "masl").
- **Review before saving:** show the filled-in form with the guessed fields highlighted, so people can fix mistakes. Never save without review.
- **Privacy:** the photo never leaves the phone.

## Dial-in helper

After a disappointing brew, suggest one specific change to try next time.

Requested 2026-12-03. **Built 2026-12-07** (on `main`): "Help me dial in" on a brew, offered right after saving one rated under 3.5★. The saved tip shows on the bean's "Next time" card ("See suggestion"), and in Log a Brew under Settings ("Try your dial-in change") once the same method is picked (fixed 2026-12-08: it used to show before any method was chosen). Original notes:

- **When it appears:** after saving a brew rated under about 3.5★, or from a "Help me dial in" button on a brew.
- **How it knows what went wrong:** the flavor sliders people already fill in (acidity, sweetness, body, bitterness, aftertaste). Ask one quick question ("Sour? Bitter? Weak? Harsh?") only when the sliders aren't filled in.
- **Rules (on the device, no server):**
  - sour, thin or weak → likely under-extracted: grind finer, raise the temperature, or extend the brew time
  - bitter, harsh or drying → likely over-extracted: grind coarser, lower the temperature, or shorten the brew time
  - watery but not sour → use more coffee (tighter ratio)
  - heavy or muddy → use less coffee, or a coarser grind for immersion methods
  - adjust the advice for each timing style (e.g. espresso: change the grind first, aim for the yield in about 25–35 seconds)
- **One change at a time:** suggest a single tweak with a concrete number ("Try 94°C instead of 91°C") based on this brew's actual settings.
- **Grind direction:** grind settings are free text and grinders differ (on some, a higher number is coarser). Ask once per grinder which way is finer, or phrase it as "finer" without a number.
- **Closing the loop:** "Brew again with this change" opens Log a Brew with the change filled in. The next rating shows whether it helped ("Finer grind took this from 3★ to 4.5★").
- **Learning from history:** once there are several brews of a bean, prefer the changes that raised ratings before.

## Bean dial-in history

A chart of how a bean's brews improved over time.

Requested 2026-12-03. Open questions to settle before building:

- **What it shows:** rating for each brew of a bean in order, with what changed between brews (grind, temperature, ratio, time).
- **Where:** on the bean's detail screen, once it has 3+ rated brews.
- **How:** Swift Charts. Tap a point to open that brew.
- **Fits with:** the dial-in helper above, which can point to the change that helped most.

## Shareable brew cards

A good-looking image of a brew to share on Instagram or in Messages, built around a photo of the user's own cup.

Requested 2026-12-03. Design direction settled 2026-12-03 (from mockups, saved in `design/share-cards.html`):

- **Square post (1080 × 1080):** a full-bleed photo of the cup. On top of it:
  - a small pill at the top with the rating and method ("★ 4.7 · Pour over")
  - a translucent forest-green band at the bottom with the bean name, roaster, tasting-note chips, a short recipe line (dose, ratio, temperature) and the "Brew Journal" mark
- **Story (1080 × 1920):** the photo (cup or beans) fills about the top three quarters, with the brand mark and rating at the top and tasting-note chips at its bottom edge. Below it, a cream panel with the bean name, roaster, origin, process, the full recipe line and the website.
- **Share screen:**
  - pick Square or Story
  - choose the photo: take a photo of your cup (camera), choose from Photos, use the bag photo, or no photo (a plain card in the cream style)
  - toggles for what to show, e.g. the recipe and private notes (off by default)
  - then the system share sheet
- **No photo:** fall back to the plain cream card (bean, rating, flavor pentagon, recipe, notes), so sharing never depends on a photo.
- **Where to start a share:** a Share button on the brew screen, and on the save celebration right after logging a brew (when people are most likely to share a great cup).
- **Saving the photo (to decide):** keep the cup photo on the brew so it can be reused, or use it only for the share image.
- **Readability:** text sits on solid translucent bands, not straight on the photo, so it stays readable on any picture.
- **How:** SwiftUI's `ImageRenderer` for the image, `PhotosPicker` and the camera for photos, `ShareLink` to share. Made on the device, nothing uploaded.
- **Branding:** a small "Brew Journal" mark and the website on every card, as free word-of-mouth.

## Share recipes and brews with others

Let people send a recipe or brew to a friend, who can open it in Brew Journal and brew it themselves.

Requested 2026-12-03. **Brew sharing built 2026-12-04, recipe sharing 2026-12-05** (both on `main`). Links are a compressed array (format 2, about 300 characters) so Messages keeps them whole. Private notes and photos are left out, and grind settings show as a note, never copied. Still to do: deploy the site so links open on phones without the app (see "Up next"), and QR codes and AirDrop files later. Original notes:

- **What can be shared:**
  - a **brew**: the bean details (name, roaster, origin, process, roast), the recipe and the pour schedule, rating and flavor notes. No private notes or photos unless chosen.
  - a **recipe** (see "Saved recipes"): method, dose, water, temperature, grind, time and pour schedule, without a bean
- **How it travels, with no server or accounts:**
  - **Link (recommended):** `https://www.brewjournalapp.com/r#…` with the recipe packed into the part after `#`. That part is never sent to the web server, so the website sees nothing. If the app is installed, the link opens it (a Universal Link) and offers "Save recipe" or "Brew this". If not, a small page on the site shows the recipe and an App Store button, so every shared recipe also advertises the app.
  - **QR code:** the same link as a QR code, which could also sit on the share card image
  - **File (later):** a `.brewjournal` file for AirDrop
- **Receiving:** show a preview first ("Ana shared a pour over recipe"), then: save as a recipe, add the bean to your library, or start Log a Brew with it filled in. Never add anything without asking.
- **Grinder settings:** grind settings don't carry between grinders, so show them as a note ("24 clicks on a Comandante C40") instead of copying them blindly.
- **Setup needed:**
  - Associated Domains in the app (`applinks:www.brewjournalapp.com`)
  - an `apple-app-site-association` file on the S3 site
  - a static `r/index.html` page that reads the recipe from the link in the browser
- **Versioning:** include a format version in the link, so older app versions can say "Update Brew Journal to open this" instead of failing.
- **Privacy:** what's shared is exactly what's in the link. Nothing is uploaded or stored anywhere.
- **Fits with:** shareable brew cards (a "Get this recipe" QR code on the card), saved recipes, and partner beans (roasters could publish recommended recipes as links).

## Saved recipes

Name a recipe and reuse it across beans.

Requested 2026-12-03. **Built 2026-12-05** (on `main`): save a brew as a recipe, pick one from the Recipe section of Log a Brew, and share it as a link. Original notes:

- **What a recipe holds:** method, dose, water, temperature, grind, brew time and the pour schedule (bloom and pulses), e.g. "My 1:2 espresso" or "4:6 method".
- **Using one:** pick a recipe on Log a Brew to fill everything in, then adjust. "Brew again" still works for one bean's last brew.
- **Saving one:** "Save as recipe" from any brew.
- **Linking:** brews remember which recipe they started from, so Palate can show which recipes you rate highest.
- **Storage:** a small SwiftData model, synced by iCloud with everything else.

## Siri and Shortcuts

Log brews and start timers by voice or from the Shortcuts app.

Requested 2026-12-03. Open questions to settle before building:

- **Actions (App Intents):** "Log a brew", "Start a pour over timer", "Brew again", and "How many brews are left in this bag?" (with bag tracking).
- **Where they show:** Siri, Spotlight, the Shortcuts app, and the Action button on newer iPhones.
- **Fits with:** the Live Activity, so a timer started by Siri shows on the Lock Screen.

## Year in review

A yearly recap people want to share.

Requested 2026-12-03. Open questions to settle before building:

- **What's in it:** cups brewed, grams of coffee, favorite origin, process and method, best-rated bean, most improved bean, and how your taste changed over the year.
- **When:** from early December, and whenever there's a full year of data. Also reachable from Palate.
- **Shape:** a few swipeable cards, each one shareable using the brew card design above.
- **On the device:** worked out from local data only.

## Usage analytics (event tracking)

An event-tracking back end to see how the app is used: which screens and features people use, where they drop off, and what to improve next.

Requested 2026-11-29 for the near future. **Chosen provider: Google Firebase Analytics** (decided 2026-11-29). It pairs with AdMob below. Open questions to settle before building:

- **Firebase setup:** create a Firebase project (using `support@brewjournalapp.com`, not a personal address), add `GoogleService-Info.plist`, add the Firebase SDK with Swift Package Manager, and call `FirebaseApp.configure()` at launch. Use custom events through the wrapper below. Turn off collection of the advertising ID unless ads need it.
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
  - an AdMob account (using `support@brewjournalapp.com`) and app ID
  - `GADApplicationIdentifier` and Google's `SKAdNetworkItems` list in `Info.plist`
  - an ATT usage description
  - the Google Mobile Ads SDK via Swift Package Manager
  - Google's test ad unit IDs in debug builds
- **How it fits with the tip jar:** consider a "Remove ads" In-App Purchase (one-time or a tip tier), or hide ads for anyone who has tipped. Tips alone may feel odd next to ads.
- **Kids and sensitive content:** mark the app as not directed at children, and block ad categories that don't fit (gambling, alcohol if wanted) in the AdMob console.

## Marketing site on S3 (done)

A marketing site for Brew Journal on Amazon S3, replacing the GitHub Pages site in `docs/`.

Requested 2026-12-02. **Done 2026-12-03.** Live at https://www.brewjournalapp.com. See `site/README.md` for how to deploy.

- [x] **Pages:** home, privacy, terms and support in `site/`
- [x] **Hosting:** S3 bucket `brewjournalapp-site` behind CloudFront (`E1ZFLPFDO6TBLV`) for HTTPS
- [x] **Domain:** `brewjournalapp.com`, registered and DNS hosted at Squarespace. `www` points at CloudFront. The bare domain redirects to `www` and keeps the path (e.g. `/privacy.html`).
- [x] **App Store Connect:** Privacy Policy, Support and Marketing URLs point at the new site
- [x] **Store links:** `APP_STORE_URL` in `site/main.js` set to `https://apps.apple.com/app/id6840982522`. If an Android version ever ships, add a Google Play badge and link too.
- [x] **Deployed** 2026-12-03 (`aws s3 sync` + CloudFront invalidation)
- [ ] **Optional tidy-up:** turn off the old GitHub Pages site and remove `docs/`, once nothing points at the old `github.io` links

## Dedicated email address (done)

A Brew Journal email address instead of a personal address.

Requested 2026-12-02. **Created 2026-12-02: `support@brewjournalapp.com`**, now used everywhere the old personal address was:

- [x] `AppConfig.developerEmail` in `Bloom/Models/AppConfig.swift` (thumbs-down feedback emails go here)
- [x] `docs/privacy.md`, `docs/support.md`
- [x] `site/` pages (mailto links and footers)
- [x] App Store Connect: the support contact and App Review contact details
- [x] AWS account

When creating the Firebase, Google Ads, AdMob and Meta accounts, sign up with this address too (noted in those sections).

## Install tracking with Google Firebase

Use Firebase to see installs that come from Google, e.g. Google Ads app campaigns.

Requested 2026-12-02. Builds on the Firebase setup in "Usage analytics" above. Open questions to settle before building:

- **How installs are counted:** Firebase logs `first_open` automatically. Link the Firebase project to Google Ads and import `first_open` as a conversion so Google Ads can count installs and optimize campaigns.
- **Attribution on iOS:** without App Tracking Transparency permission, Google relies on SKAdNetwork and aggregated modeling, so install numbers per campaign are estimates. Add Google's `SKAdNetworkItems` to `Info.plist` (shared with AdMob).
- **Advertising ID:** decide whether to collect the IDFA. Doing so needs the ATT prompt and changes the App Privacy answers.

## Meta SDK

Add the Meta (Facebook) SDK later to measure installs and events from Meta ads (Facebook and Instagram).

Requested 2026-12-02, for later, after Firebase. Open questions to settle before building:

- **Setup:** a Meta developer account (using `support@brewjournalapp.com`) and app, the Facebook SDK via Swift Package Manager, app ID and client token in `Info.plist`, and Meta's `SKAdNetworkItems`.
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

### "Finished" callout looks broken on iPhone 12 (fixed)

Reported 2026-12-03. **Fixed 2026-12-03:** the "Finished" badge on a bean card shared a line with the stars and brew count. On 390-point-wide screens (iPhone 12/13) it wrapped to "Fin-ished" and squeezed "2 brews" onto two lines. Status badges ("Finished", "About 4 brews left") now sit on their own line under the rating, and the text column uses the full row width. Checked on the iPhone 13 simulator (same width as the iPhone 12).

## Done

- 2026-12-03: App live on the App Store. Tip products created. `AppConfig.appStoreID` and bundle ID (`com.mb.brewjournal`) set. Feedback email set to `support@brewjournalapp.com`.
- 2026-12-03: Marketing site live on S3/CloudFront (see "Marketing site on S3").
- 2026-12-03: Bag tracking (first part) and the iPhone 12 "Finished" badge fix, merged to `main`.
- 2026-12-04: Share brews as links, merged to `main`. Firebase Analytics tried and reverted; it lives on its own branch, kept out of `main`.
- 2026-12-05: Saved recipes and recipe sharing, merged to `main`.
- 2026-12-07: Dial-in helper and "Try it as…" method suggestions, merged to `main`. Log a Brew regrouped into Beans, Recipe, Brew and Settings.
- 2026-12-08: Dial-in tip in Log a Brew now waits for a matching method.
- 2026-12-09: Version 1.5.02.
