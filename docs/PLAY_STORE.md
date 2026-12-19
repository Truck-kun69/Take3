# Google Play listing (paste-ready)

Everything the Play Console asks for when the app is created, in its order. Files are in `docs/store/`.
The release key steps are in `docs/RELEASE.md`.

## Create app

| Field | Answer |
|---|---|
| App name | Broken Skies: Rift Survivors |
| Default language | English (United States) |
| App or game | Game |
| Free or paid | Free (with one in-app purchase) |
| Package (set by the first upload) | `com.brokenskies.riftsurvivors` |

## Store listing

**Short description** (77 of 80 characters):

> Four exiles. Five acts. Packs, elites and bosses. A dark action RPG, offline.

**Full description:**

> The Veil has torn and the shards have fallen. Choose one of four exiles and fight your way through the rift:
> packs of foes, elites, Lockdown arenas and a boss at the end of every act.
>
> - Four exiles, each built around one mechanic: the Warden's shieldwall, the Sparkcaller's ricochets, the
>   Emberwitch's spreading fire, the Stormwright's lightning.
> - Five acts of about eight minutes each, from Mossglen Hollow to the Drowned Cathedral, each with its own boss.
> - Packs and elites to read and break, and Lockdown arenas: survive three waves before the seal fades, then open the chest.
> - Build as you fight: weapons, support gems, perks, evolutions and fusions at every level-up.
> - Gear and crafting with shards, a passive web, Torment difficulties and a Daily Rift with a share code.
> - Bargain with the Whisperer, bank or push your hoard at extraction portals, and find the Rift Echoes
>   that tell the story.
> - Built for phones: touch controls, left-handed layout, colour-blind palette, a graphics self-test.
> - Acts I and II are free. Acts III and IV are free on weekends. One optional purchase, the coffee unlock, opens the rest every day.
> - No ads, no accounts, no internet needed to play.

| Asset | File |
|---|---|
| App icon (512 x 512) | `docs/store/icon-512.png` |
| Feature graphic (1024 x 500) | `docs/store/feature-graphic-1024x500.png` |
| Phone screenshots (1920 x 1080) | `docs/store/phone-1-combat.jpg` to `phone-6-shard-web.jpg` |

### How the store art is made

All from the 0.13 build, 3D view, High quality, on the Mobile renderer under xvfb, with no cutout inset. `$G` is the Godot binary;
every command is run from the repo root with `SHOT_SAFE=0,0,0,0` set, and each has the prefix
`xvfb-run -a -s "-screen 0 2400x2400x24" $G --path godot --rendering-method mobile --resolution 1920x1080` (written `RUN` below).
The captures are PNGs; each is saved as a 1920x1080 JPEG at quality 90 (Pillow `save(..., quality=90)`).

- `phone-1-combat.jpg`: `RUN res://tests/combat_shot.tscn -- out.png 2 4 store` (Emberwitch on stage index 4, the Drowned Cathedral, Act V of V; a fragment of each kind lying near her, 9 s in; her burning ground and fire light warm the ground colour, so it reads brown rather than the cathedral's grey-green; the frame shows the 0.13 fragments but not the late-act threat warnings, which this scene does not stage).
- `phone-2-menu.jpg`: `RUN res://tests/menu_shot.tscn -- outdir 1 0`, the file `menu.png`.
- `phone-3-heroes.jpg`: `SHOT_NO_SUBS=1 RUN res://tests/ui_shots.tscn -- outdir "" 1`, the file `u1b_heroes.png`.
- `phone-4-levelup.jpg`: the same run, `u5_levelup.png`.
- `phone-5-whisperer.jpg`: the same run, `u7b_whisper.png`.
- `phone-6-shard-web.jpg`: the same run, `u9_web.png`.
- `feature-graphic-1024x500.png`: `python3 tools/make_logo.py logo.png`, then `python3 tools/store_art.py <phone-1 capture> logo.png docs/store/feature-graphic-1024x500.png`.

Category: **Action**. Contact email: yours (shown publicly on the listing).

## App content

| Section | Answer |
|---|---|
| Privacy policy URL | `https://github.com/Truck-kun69/Take3/blob/main/docs/PRIVACY.md` (after this branch is merged; until then the same path on `claude/zealous-einstein-4qh7dn`) |
| App access | All functionality is available without special access |
| Ads | No, the app does not contain ads |
| Contains in-app purchases | Yes (one item: `coffee_unlock`). Set this in the store listing's "Contains in-app purchases" label once the product exists; Play shows it from the product. |
| Content rating | IARC questionnaire, category Game: fantasy violence against monsters (no realistic violence, no gore; red "blood pools" are a terrain hazard); no sexual content, drugs, crude language or real-money gambling. Shards and gold buy random items, but only in-game currency, never money. |
| Target audience | 13 and over (not designed for children) |
| News app | No |
| Data safety | See "Data safety and the unlock" below. |
| Advertising ID | No, not used |
| Government, financial, health features | None |

## Releases

1. Testing › Internal testing: upload `shardfall-release.aab` (built by CI once the release key's secrets are
   set). Add testers by email.
2. Personal developer accounts made after November 2023 must run a closed test with at least 12 testers
   opted in for 14 days in a row before applying for production.
3. Play App Signing (the default) keeps the app signing key; the release keystore in `docs/RELEASE.md` is the
   upload key.

The APK targets API 36 (Android 16), arm64-v8a, min SDK 24, and requests one permission (vibrate). The Play bundle has the same
targets and min SDK and adds `com.android.vending.BILLING`, `INTERNET` and `ACCESS_NETWORK_STATE` (the last two come from Play
Billing Library 9.2.1).

## The coffee unlock: the owner's steps

In this order. The game's side is done; none of this can be done from the repository.

1. **Payments profile.** In Play Console, set up the merchant (payments) profile: Setup > Payments profile (name, address, tax
   details, bank account). In-app products cannot be created until it exists.
2. **Upload a build that has the billing permission.** Upload `shardfall-release.aab` from 0.14.0-alpha or later to the closed
   test track (it can be an internal test first). Play reads the BILLING permission from the bundle; until a bundle with it is
   uploaded, the Monetize > In-app products page does not let you create a product. The APK cannot be used for this.
3. **Create the in-app product.** Monetize > Products > In-app products > Create product. Product ID exactly `coffee_unlock`
   (it cannot be changed or reused later). Name and description as you like (for example "Coffee unlock" and "Acts III and IV every day,
   Act V, Torment, the Atlas, Greater Rifts and the pinnacle"). Product type: one-time, and not consumable. Set the price
   to $4.99 and add other countries' prices from it. Activate it. The game shows whatever price Play returns; no price is written in
   the game's own text.
4. **Add licence testers.** Setup > License testing: add the testers' Google accounts (the same accounts that are on the closed test).
   A licence tester's purchase is free and can be refunded or reset; the Play sheet says it is a test card. Testers must install from the
   test track's opt-in link, not by sideloading, or the game shows no Buy button.
5. **Check the offer page on a phone.** Open a locked act: the offer page should show the price from Play. Buy as a licence tester;
   the page should change to "Unlocked". Try a slow payment test card too: the game stays locked while it is pending and unlocks when it completes.
6. Update the store listing and the Data safety form (next section) before you submit the build with the product for review.

## Data safety and the unlock

Before 0.14.0 the answer was: collects no data, shares no data. The unlock adds the Play Billing Library, so check this again.

What the app does: it asks Google Play whether the user owns `coffee_unlock` and keeps a yes or no in a file on the phone. It sends
nothing to the developer or to any server of its own, and the game's code makes no network calls. Google Play takes the payment.

What Google says (read 19 Dec 2026):

- The "declare data use" guide lists "Uses Google Play's Billing Library" as an example of how an app or a library in it may access
  **Financial info**, which includes the data type **Purchase history** ("Information about purchases or transactions a user has made").
  It says the list is not exhaustive, that you alone are responsible for the declaration, and that data collected by a library in
  your app must be reflected in the form.
  <https://developer.android.com/privacy-and-security/declare-data-use>
- The Data safety help page has an FAQ saying an app that uses Google Play's billing system to complete payments may not need to declare
  data (such as card numbers) that the payment service collects directly, if the app never accesses it. It does not say whether
  purchase history needs a declaration when an app only checks ownership, and it does not name the Billing Library as exempt.
  <https://support.google.com/googleplay/android-developer/answer/10787469>

So Google's guidance is unclear on this case. A strict reading (nothing is sent off the phone by the app to the developer or a third party)
supports "no data collected". The conservative answer, which is the one to use, is to declare:

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | Yes |
| Financial info > Purchase history | Collected: yes. Shared: no. |
| Is this data collected, shared, or both? | Collected only. It is handled by Google Play; the app never shares it with a third party. |
| Is this data processed ephemerally? | No (the yes/no result is kept on the phone) |
| Is data collection required or optional? | Optional: the game plays without it, and a user who never buys is never asked |
| Why is this data collected? | App functionality (to unlock what was bought) |
| Is all of the user data encrypted in transit? | Yes (Google Play's connection) |
| Can users request that data be deleted? | The purchase record is Google's: it is kept under the Google account and managed with Google Play. The phone's file goes with an uninstall. |
| Other types (location, identifiers, app activity, diagnostics) | No. The two network permissions belong to the Billing Library; the game itself sends nothing. |

If Play review or a later Google page says purchase history through the Billing Library need not be declared, you can go back to
"collects no data" and update the privacy policy to match. `docs/PRIVACY.md` and the in-game privacy text say the same as this
section: the purchase goes through Google Play, which keeps the record under Google's privacy policy; the game asks Play whether the
unlock is owned and stores only that yes or no on the phone; nothing is sent to the developer.
