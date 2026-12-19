# Coffee Unlock Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Acts I and II free, Acts III and IV free on weekends, and one Play purchase (`coffee_unlock`) for
Acts III and IV every day, Act V, Torment, the Atlas, Greater Rifts and the pinnacle.

**Architecture:** A pure rules class (`Access`) decides what a run config may start; an `Entitlement`
autoload owns the cached unlock, the weekend clock and a duck-typed billing backend (the Android plugin's
singleton, or a fake in tests). `main.gd::start` enforces the rules; the menus show locks and one offer
page. A small Java Android v2 plugin (`RiftBilling`) wraps Play Billing Library and is added only to the
Gradle-built Play bundle.

**Tech Stack:** Godot 4.7.2 GDScript; Java 17 + Gradle for the Android plugin; Play Billing Library 9.2.1.

**Spec:** `docs/superpowers/specs/2026-12-19-coffee-unlock-design.md`

## Global Constraints

- The game is "Broken Skies: Rift Survivors" (short form "Rift Survivors"); never "Shardfall" as a name. Package `com.brokenskies.riftsurvivors`. CI secret names `SHARDFALL_KEYSTORE_*` stay.
- Product id `coffee_unlock`: one-time, non-consumable. Shown price comes from Play; the fallback copy never states a price.
- Free always: Acts I and II (stage 0 and 1). Free on weekends: Acts III and IV (stage 2 and 3). Everything else listed in Goal needs the unlock.
- Weekend = local Saturday 00:00 to Sunday 23:59 (Godot `weekday` 6 or 0), read from the phone clock only.
- The gate is checked only when a run starts; a run in progress is never stopped.
- The unlock lives in `user://entitlement.cfg`, never in the save or its Copy save text. A failed or offline query never relocks; a successful query that lacks `coffee_unlock` relocks (refund).
- Only a purchase in state PURCHASED unlocks; PENDING does not, and only PURCHASED purchases are acknowledged.
- Debug builds (`OS.is_debug_build()`) may show a developer toggle that unlocks; release builds never do.
- No ads, no analytics, no network other than Play Billing. Nothing in `scripts/sim/` changes; the balance bot and harness ignore the gate.
- Nothing already earned is lost: a saved Torment above 0 is kept in the save, and runs use Torment 0 while locked.
- Unit tests: `cd /home/user/Take3 && XDG_DATA_HOME=$(mktemp -d) timeout 900 ~/toolchains/godot/godot --headless --path godot res://tests/tests.tscn -- <group>`; known noise: 'Parameter "material" is null', "cannot write profile" x2, "profile unreadable" x1.
- Every commit ends with the two trailer lines `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01QjPnSomcjUBBVFw4r9fZio`; no model ids anywhere else. Never force-push, never rebase, never open a PR.

## Review Focus

1. A tester whose save already sits in Act V or at Torment III opens the new build unpaid: the Camp opens, CONTINUE on a locked act leads to the offer page, nothing is wiped, and an unlock restores the Torment they had (Task 1 test `test_locked_torment_kept`).
2. A paying player opens the game in airplane mode: still unlocked (Task 1 test `test_offline_keeps_unlock`).
3. Saturday 00:00 / Sunday 23:59 / Monday 00:00 boundaries and a run that began Sunday 23:58 (Task 1 tests `test_weekend_bounds`, Task 2 check that the gate is only in `start`).
4. A purchase that comes back PENDING (cash payment) and completes later: locked until PURCHASED, then the open offer page refreshes to "Unlocked" (Task 1 test `test_pending_not_unlocked`, Task 3 Java check).
5. The sideload APK (no plugin): the offer page says the unlock is bought through the Play Store version, with no Buy button that does nothing (Task 2 check `test_offer_without_billing`).

---

### Task 1: Access rules and the Entitlement autoload

**Files:**
- Create: `godot/scripts/meta/access.gd` (`class_name Access`, static functions only)
- Create: `godot/scripts/autoload/entitlement.gd`, registered in `project.godot` as autoload `Entitlement` after `Save`
- Modify: `godot/tests/run_tests.gd` (new group `unlock`, also called from the full `unit` run, dispatched like `calls`)

**Interfaces:**
- Produces (Access):
  - `static func is_weekend(dt: Dictionary) -> bool` — `dt` as from `Time.get_datetime_dict_from_system()`
  - `static func act_open(stage: int, unlocked: bool, weekend: bool) -> bool`
  - `static func run_block(cfg: Dictionary, unlocked: bool, weekend: bool) -> String` — `""` when allowed, else one of `"act"`, `"rift"`, `"atlas"`, `"pinnacle"`. Modes: `campaign` and daily configs use `act_open(stage)`; `rift`, `atlas`, `pinnacle` need `unlocked`; any other mode (bench, selftest, bot) is allowed.
  - `static func run_torment(saved: int, unlocked: bool) -> int` — `saved` when unlocked, else 0
- Produces (Entitlement autoload):
  - `signal changed` — emitted whenever `unlocked()`, the price or the backend's availability changes
  - `func unlocked() -> bool`, `func weekend_now() -> bool`, `func store_ready() -> bool` (a backend is attached and connected), `func price_text() -> String` (`""` until Play reports it)
  - `func buy() -> void`, `func restore() -> void`
  - `func attach(backend: Object) -> void` — at `_ready`, attaches `Engine.get_singleton("RiftBilling")` when `Engine.has_singleton("RiftBilling")`; tests attach a fake
  - `func set_dev_unlock(on: bool) -> void` — no effect unless `OS.is_debug_build()`
  - `const PRODUCT := "coffee_unlock"`, `const CACHE := "user://entitlement.cfg"`
- Backend contract (Task 3 implements it in Java; the fake in tests mirrors it): methods `startConnection()`, `queryProduct(id: String)`, `purchase(id: String)`, `queryOwned()`; signals `connected()`, `disconnected()`, `product(id: String, price: String)`, `owned(ids: PackedStringArray)`, `owned_failed(code: int)`, `purchase_result(code: int, message: String)`, where `code` 0 = OK, 1 = user cancelled, 7 = already owned, other = error. `owned` carries only PURCHASED products.

- [ ] **Step 1: Write the failing tests** in the `unlock` group:
  - `test_weekend_bounds`: Fri 23:59 false; Sat 00:00 true; Sun 23:59 true; Mon 00:00 false.
  - `test_act_table`: stages 0,1 open in all four (unlocked, weekend) cases; stages 2,3 closed only when neither; stage 4 open only when unlocked.
  - `test_run_block`: campaign stage 4 locked → `"act"`; rift/atlas/pinnacle locked → their names; all `""` when unlocked; `{"mode":"bench"}` → `""`; a daily config on stage 2 at the weekend → `""`.
  - `test_locked_torment_kept`: `run_torment(3, false) == 0`, `run_torment(3, true) == 3`, and `Save.data.torment` is unchanged by a blocked start.
  - `test_cache_round_trip`: fake backend reports `owned(["coffee_unlock"])` → `unlocked()` true and the cache file says so; a fresh Entitlement with no backend reads the cache → true.
  - `test_offline_keeps_unlock`: cache unlocked, backend emits `owned_failed(2)` → still unlocked.
  - `test_refund_relocks`: cache unlocked, backend emits `owned([])` → locked, `changed` emitted once.
  - `test_pending_not_unlocked`: `purchase_result(0, "pending")` without an `owned` carrying the product → still locked.
  - `test_not_in_save_text`: after unlocking, `Save.export_text()` decoded contains no `coffee`/`unlock`/`entitlement` key.
- [ ] **Step 2: Run** `… -- unlock`; expected: FAIL (Access / Entitlement not defined).
- [ ] **Step 3: Implement** `access.gd` and `entitlement.gd`. Entitlement uses `ConfigFile` for the cache; on `connected` it calls `queryProduct(PRODUCT)` and `queryOwned()`; on `purchase_result` code 0 or 7 it calls `queryOwned()`.
- [ ] **Step 4: Run** `… -- unlock` and `… -- unit`; expected: all pass.
- [ ] **Step 5: Commit** (`Unlock: access rules and the entitlement autoload`).

### Task 2: Locks in the menus, the offer page, and the gate at run start

**Files:**
- Modify: `godot/scripts/main.gd` (`start()`: if `Access.run_block(...)` is non-empty, open the offer page instead; set `cfg["torment"] = Access.run_torment(...)` for campaign, daily and atlas runs; `_on_act` gains `"unlock"` → `screens.show_unlock(String(arg))`)
- Modify: `godot/scripts/ui/screens.gd` (act choice / CONTINUE tile, end-of-run "Next: Act …", `show_endgame` Torment stepper and its Greater Rift, Atlas and Shard Herald tiles: a lock glyph and "Coffee unlock" subtitle while locked; stages 2-3 on a weekday say "Free on Saturday and Sunday"; new `func show_unlock(reason: String) -> void`)
- Modify: the Options page (a "Coffee unlock" row that opens `show_unlock("")`; in debug builds a "Developer: unlock" toggle calling `Entitlement.set_dev_unlock`)
- Modify: `godot/tests/ui_shots.gd` (a shot `unlock` of the offer page) and the `unlock` test group

**Interfaces:**
- Consumes: Task 1's `Access` and `Entitlement` API.
- Produces: `screens.show_unlock(reason: String)`; `act.emit("unlock", reason)` from any lock.

The offer page lists what the unlock opens (Acts III and IV every day, Act V, Torment I-VI, the Atlas of Falls, Greater Rifts, the Shard Herald), says Acts III and IV are free every Saturday and Sunday, and has **Buy for <price>** and **Restore purchase** while `store_ready()`. Without a backend it says "Buy the unlock in the Play Store version of Rift Survivors." and shows no Buy button. Unlocked, it says "Unlocked. Thank you for the coffee." The page redraws on `Entitlement.changed`. Copy follows the game's plain style; the lock glyph reuses the existing UI kit's icon set.

- [ ] **Step 1: Write the failing tests:** `test_start_blocked_opens_offer` (locked, weekday, `start({"mode":"campaign","stage":4})` leaves no world and the offer page open); `test_start_allowed_weekend` (weekend, stage 3 starts); `test_offer_without_billing` (no backend: no Buy button node, the Play Store sentence present); `test_offer_refreshes` (fake backend unlocks while the page is open → "Unlocked" text without reopening).
- [ ] **Step 2: Run** `… -- unlock`; expected: the four new tests FAIL.
- [ ] **Step 3: Implement** the gate, the locks and `show_unlock`.
- [ ] **Step 4: Run** `… -- unlock` and `… -- unit`; expected: all pass. Capture the `unlock` shot (portrait and landscape) with ui_shots and look at both.
- [ ] **Step 5: Confirm** the balance harness, bench, selftest and bot never hit the gate (if any of them starts runs through `main.gd::start`, they bypass it by mode or by a test-only flag, never by changing the release rules), `git diff --stat` shows nothing under `godot/scripts/sim/`, and the balance identity holds: `tools/balance/run_cell.sh r15_unlock 3 mid 5 0 16` then compare with the last 0.13 Act V cell in `build/balance/` (16/16 identical outcomes).
- [ ] **Step 6: Commit** (`Unlock: locks in the menus, the offer page, the gate at run start`).

### Task 3: The RiftBilling Android plugin in the Play bundle

**Files:**
- Create: `android/riftbilling/` (Gradle Java library: `settings.gradle`, `build.gradle`, `src/main/AndroidManifest.xml`, `src/main/java/com/brokenskies/riftbilling/RiftBilling.java`)
- Create: `godot/addons/riftbilling/plugin.cfg`, `godot/addons/riftbilling/export_plugin.gd` (an `EditorExportPlugin` for Android: `_supports_platform`, `_get_android_libraries` → the AAR path, `_get_android_dependencies` → `["com.android.billingclient:billing:9.2.1"]`, `_get_name` → `"RiftBilling"`); enable the addon in `project.godot`
- Create: `tools/build_billing_plugin.sh` (builds the AAR against the `godot-lib` AAR from the export templates' `android_source.zip`, copies it to `godot/addons/riftbilling/bin/RiftBilling.aar`; the `bin/` output is git-ignored)
- Modify: `tools/build_android.sh` (the `aab` mode runs the plugin build first), `.github/workflows/build.yml` (nothing else needed if the script does it; confirm the AAB step still only runs with the release secrets)

**Interfaces:**
- Consumes: Task 1's backend contract, exactly (names, argument types, `code` values; `owned` only PURCHASED; acknowledge PURCHASED and unacknowledged purchases).
- Produces: singleton `RiftBilling` in the Play bundle; manifest meta-data `org.godotengine.plugin.v2.RiftBilling` → `com.brokenskies.riftbilling.RiftBilling`.

- [ ] **Step 1: Build** `bash tools/build_billing_plugin.sh`; expected: `godot/addons/riftbilling/bin/RiftBilling.aar` exists and `unzip -l` lists `classes.jar`.
- [ ] **Step 2: Prove the bundle** with the local debug keystore (`SHARDFALL_KEYSTORE=~/toolchains/debug.keystore SHARDFALL_KEYSTORE_USER=androiddebugkey SHARDFALL_KEYSTORE_PASS=android bash tools/build_android.sh aab`); expected: `build/shardfall-release.aab` exists; its merged manifest holds `com.android.vending.BILLING` and the `org.godotengine.plugin.v2.RiftBilling` meta-data; its dex holds `com/brokenskies/riftbilling/RiftBilling`. Record the AAB size and the change in the APK size (the APK path must be unchanged: no plugin, no BILLING permission).
- [ ] **Step 3: Read the Java against the contract** line by line (method names, signal names and argument types registered in `getPluginSignals`, the PENDING path, acknowledgement) and note the check in the report; device testing happens in the owner's closed test.
- [ ] **Step 4: Run** `… -- unit` and `python3 tools/gate_check.py` (with the export-templates symlink as in the gate command); expected: pass, 0 failed.
- [ ] **Step 5: Commit** (`Unlock: RiftBilling plugin for Play Billing in the Play bundle`).

### Task 4: Docs, version and ship notes

**Files:**
- Modify: version to 0.14.0-alpha, versionCode 32 (wherever 0.13.0 / 31 are set), `whats_new`, `CHANGELOG.md` (new row, measured AAB/APK sizes), `docs/RELEASE.md` (the bundle now carries RiftBilling; how to build it), `docs/PLAY_STORE.md` ("Contains in-app purchases"; the owner's steps: payments profile, create `coffee_unlock` as a one-time product, add licence testers; data safety unchanged with the reason), `docs/PRIVACY.md` (a purchase goes through Google Play; the game stores only whether it is unlocked, on the phone).

- [ ] **Step 1: Write** the doc and version changes.
- [ ] **Step 2: Run** `… -- unit` and the gate; expected: pass, 0 failed.
- [ ] **Step 3: Commit** (`Ship 0.14.0-alpha: the coffee unlock`) and push to `claude/zealous-einstein-4qh7dn`.
