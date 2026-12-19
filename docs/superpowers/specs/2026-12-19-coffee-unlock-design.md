# The coffee unlock: free to try, one purchase for the rest

Short design (a small project: gating existing content behind one purchase). 19 Dec 2026.

## Intent

Earn from the game without ads or a grind. The owner's split (19 Dec 2026):

- **Free, always:** Acts I and II.
- **Free every weekend:** Acts III and IV (Saturday 00:00 to Sunday 23:59, the phone's local time).
- **The coffee unlock (one purchase):** Acts III and IV every day, Act V, Torment I-VI, the Atlas of Falls,
  Greater Rifts and the pinnacle fights.

## Goals

- A player who never pays can finish Acts I and II, and play III and IV on weekends.
- One tap buys the unlock through Google Play Billing; Restore purchase brings it back after a reinstall.
- Nothing already earned is lost: levels, gear, Echoes and progress made in locked content stay in the save.
- Locked content is visible, not hidden: a lock, what it holds and the price from Play.

## Non-goals

- No ads, no consumables, no subscriptions, no second tier.
- No server: nothing leaves the phone except the purchase itself, which Google handles.

## Anti-goals

- A paying player blocked by a network outage: a bought unlock is cached on the phone and works offline.
- A run cut off mid-fight: a weekend run started before Sunday 23:59 can be finished.
- Copy save / Paste save carrying the unlock: the unlock is not part of the save text.

## Approaches (how; the owner handed the how over)

1. **Our own small Android plugin (chosen).** A Godot Android v2 plugin of about 200 lines of Kotlin
   wrapping Play Billing Library 9 (connect, product price, purchase, acknowledge, query owned purchases),
   built by the existing Gradle path that makes the Play bundle. Google Maven is reachable from this
   container, so it can be built and tested here.
2. The official godot-google-play-billing plugin: GitHub release downloads are blocked from this
   container, so it could only be fetched in CI and never tested here. Rejected.
3. A third-party store SDK (RevenueCat and the like): adds a service, an account and data sharing for one
   product. Rejected.

## Decided

- Product id `coffee_unlock`, a one-time, non-consumable in-app product at $4.99 (the owner sets the price
  in Play Console; the game shows Play's localised price).
- The weekend uses the phone's clock. Changing the date gains only Acts III and IV, so no server check.
- The unlock is cached in its own file (`user://entitlement.cfg`), not in the save; on each launch with
  Play reachable, owned purchases are queried again and the cache follows them (a refund relocks).
- Builds without Play Billing (the sideload APK) are the free tier plus weekends. Debug builds have a
  developer toggle to unlock, for testing; release builds do not.
- The balance bot and the sim ignore the gate: it lives in the menus (act select, Torment select, Atlas,
  Greater Rifts, pinnacle), not in `sim/`.
- Store listing: "Contains in-app purchases"; the data-safety answers stay "no data collected" (purchases
  go through Google Play only); `docs/PLAY_STORE.md` and the privacy text say so.

## Left to the builder

The lock screen's look and copy, where the unlock offer appears (Camp and on tapping a lock), the plugin's
module layout, and the tests (the gate's rules are pure functions of entitlement, weekday and run state, so
they get unit tests; the plugin is checked on a device by the owner's closed test with licence testers).

## Owner's one-time steps for this feature

A payments profile in Play Console, then the in-app product `coffee_unlock` (possible once a build with the
billing permission is uploaded), and licence testers added so test purchases are free.
