# Beneath the Village — Technical Design Document

Version 1.0 | Companion to GAME_DESIGN_DOCUMENT.md (GDD)

## 1. Target and engineering principles

Build a native, installable Android game using Godot 4 stable and GDScript (proposed stack). Use the existing repository if compatible; inspect it before changes. Choose a concrete stable engine version and matching export templates after inspecting available CI tooling, then pin the version and record it in README. Use Android SDK/JDK versions compatible with that exact engine/export configuration; verify against official docs as needed. No browser/WebView substitute, cloud runtime, backend, account, internet requirement, or generative AI service. Local saves in Godot `user://`. Landscape touch-first. Desktop input may support development/testing but is not the release target.

Use simple engine-native solutions. Single game project, scenes and focused scripts/services; no microservices, ECS framework, plugin-heavy architecture, or needless abstraction. Separate game rules/data from rendering, UI and storage. Data-driven tuning. Deterministic RNG where useful. Use integer currency, validated identifiers, atomic economic transactions, bounded derived combat rates. Do not fabricate test results or APK artifacts.

## 2. Proposed repository layout

```text
project.godot
export_presets.cfg              # no passwords or signing keys
README.md
LICENSES.md                     # sources and licenses for assets
scenes/
  boot/ menu/ village/ interiors/ dungeon/ actors/ ui/
scripts/
  core/ persistence/ world/ combat/ ai/ inventory/ economy/ guild/ ui/
data/
  balance.json
  classes.json monsters.json bosses.json
  item_archetypes.json loot_tables.json recipes.json
  dungeon_floors.json difficulties.json quests.json achievements.json
assets/
  sprites/ tiles/ ui/ audio/ fonts/
tests/
  unit/ integration/ fixtures/ run_tests.gd
.github/workflows/
  android.yml
docs/
  GAME_DESIGN_DOCUMENT.md
  TECHNICAL_DESIGN_DOCUMENT.md
  IMPLEMENTATION_ROADMAP.md
  IMPLEMENTATION_STATUS.md
```

Adapt names to a healthy existing Godot repository; don't delete unrelated work. Prefer Resources or validated JSON; choose one coherent definition format. Stable IDs are never display names. Avoid storing live Node references in save files. A small set of autoloads is sufficient: GameSession (slot and world transitions), SaveStore (local persistence), ContentDB (validated definitions), and optionally Audio/Clock. Raid runtime, actor controllers and service transactions should be owned by appropriate scene/domain objects rather than a giant global singleton.

## 3. Runtime responsibilities

| Component | Responsibilities |
|---|---|
| GameSession | Slot selection, village/dungeon/menu transitions, pause/resume and lifecycle hooks |
| RaidController | Raid ID, floor entry, state machine, difficulty/party lock, corruption clock, boss status, end resolution |
| DungeonGenerator | Seeded rooms, connected maze corridors, spawn/loot/boss positions, validation |
| SpawnDirector | Population caps, spawn eligibility, reinforcement stop after boss |
| Actor/Combat | Health, stamina, stats, movement, attack hit detection, cooldowns, status effects |
| CompanionController | Navigation, class behavior, threat scoring, retreat, healing, contract state |
| Inventory/Wallet | Stack operations, provenance, affordability, equip/storage, consumable use |
| GearService | Item generation, requirements, crafting, upgrading, dismantling, enchanting |
| GuildService | Contracts, rehire, paid class/respec, quests and achievements |
| MerchantService | Scheduled stock generation, purchasing, selling, refresh persistence |
| SaveStore | Schema version, migration, atomic persistence, raid recovery, backup validation |
| HUD | Player input, display state, interaction and service screens; not source of economic truth |

Use signals/events for state changes; centralize authoritative mutations. Use explicit state machines for actor/downed/raid transitions. Keep UI as view/controller layer; callbacks should call validated domain operations instead of directly editing currency or HP.

## 4. Scene, controls and Android lifecycle

Use Node2D/CharacterBody2D and appropriate TileMap/TileMapLayer APIs for the selected Godot version. Separate collision and visual layers. Camera2D follows player with sensible zoom and bounds. Use CanvasLayer for HUD. Input actions for move, attack, skills 1/2, dodge, block, potion, interact, pause and party commands. Touch joystick uses its own touch index; attack/skill buttons accept independent touch input, allowing move + attack/skill. Release held input when focus is lost. Adapt to safe areas and wide/narrow landscape displays. Use readable UI scale and UI focus; block accidental world actions through menus. Use delta/physics time, not frame count, for movement and combat.

On mobile background/focus loss, pause simulation and journal the current active raid and last known activity time. On resume of same live process, continue. On new process launch with unresolved ACTIVE raid, treat as defeat, not resume. Explicit quit, slot change or return-to-title from raid must resolve defeat before scene exit. Warn player. Android force-stop, OS process reclaim, battery loss and crash are indistinguishable reliably offline; all unresolved terminated raids are defeats under chosen policy. Prevent screen touches or input from leaking into resumed scene.

## 5. Persistence and transactional semantics (critical)

Three independent slots. Prefer a single authoritative versioned snapshot per slot for first release, plus backup and temporary file, rather than multiple uncoordinated saves. JSON is acceptable with exact integer fields encoded as decimal strings where parser precision would otherwise be lost; validate all fields. Use `user://` and engine-supported file operations. Serialize to temporary file, flush/close, validate and replace using same-directory rename/backup strategy appropriate to the platform; never delete last valid snapshot before new one is safely available. Use checksums or structural validation, schema version and migration tests; recover a valid backup if current is damaged. Avoid claiming perfect power-loss durability if platform APIs do not guarantee it. Keep disk writes modest and profile on device.

### 5.1 Logical save shape (illustrative, not required JSON syntax)

```text
SlotSave {
 schema_version, revision, slot_id, character_id,
 character: {name, appearance, class_id, level, xp, attributes, unspent_points},
 wallet_bronze, inventory, storage, reward_overflow, equipped_item_ids,
 guild: {candidate_roster, active_contracts, settings, quest_board, accepted_quests, achievements},
 unlocked_difficulty_ids, merchant_state, settings, statistics, recent_raid_results,
 clock: {last_seen_utc, dungeon_available_at_utc},
 active_raid: null | {
   raid_id, status: ACTIVE, started_utc, last_activity_utc, floor_index, floor_active_ms,
   seed, locked_difficulty_id, locked_party_size, boss_cleared, player_hp, companion_states,
   raid_currency_bronze, raid_material_lots, raid_equipment_ids, protected_overflow,
   loot_claim_ids, rng_state, active_combat_cooldowns, raid_summary_counters
 },
 last_resolved_raid_id
}
```

Represent inventory stack/lot quantities with IDs and origin (`secured` or current raid ID). Wallet can maintain secured and pending raid components internally; displayed balance may sum both. No village buying while active raid. Materials acquired in raid are tagged; if consumable crafting in dungeon is ever added, use explicit provenance consumption policy. Gear acquired during raid is retained on defeat. Record critical state after loot awards, contract changes, potion use, level/attribute changes, boss rewards, transactions, and floor transitions. Coalesce only noncritical high-frequency state (HP/timer snapshots) on a short bounded interval and on lifecycle events. Persist downed/rescue transitions immediately. Raid start marker must be saved before loading dungeon scene. Loot drops not yet collected are not acquired rewards (except guaranteed boss rewards when awarded); don't count them in wallet.

### 5.2 Exactly-once defeat/clear/extraction resolution

Implement pure `resolve_raid_end(snapshot, outcome, now)` producing a new validated snapshot with all changes together. One atomic commit removes active raid, records last resolved ID, applies currency/material penalties if DEFEAT, auto-rescues currently downed companions in deterministic order using actual inventory, terminates remaining contracts, merges retained loot, stores results and cooldown, and unlocks mode only on valid CLEAR. Never save a partially applied penalty or teleport before durable commit. If persistence fails, display error and allow safe retry of same outcome, not a second economic mutation. For launch recovery, read ACTIVE record then call same resolver once. If final boss award/clear occurs, perform guaranteed award, unlock and resolution in same transaction (or durable idempotent pending-clear state); prevent a crash between final kill and clear commit from losing an already committed clear. Persist `last_resolved_raid_id` and result to handle retries. Use unique event/claim IDs for kills/chests/boss awards, upgrades, purchases, quest rewards where relevant. No duplicate feather consumption.

Pseudocode:

```text
if active_raid is null: return unchanged
if active_raid.id == last_resolved_raid_id: reject invalid duplicate
if outcome == DEFEAT:
  pending_coins -= floor(pending_coins * 30 / 100)
  for each pending material id:
    remove floor(remaining_pending_quantity(id) * 30 / 100)
for downed active contract in rescue_priority_order:
  if still within rescue state and inventory has feather:
    consume 1 feather; set HP to 50% max; retain contract
  else: terminate contract; move candidate to guild roster
merge retained pending coins/materials/gear into secured state
if CLEAR: award final boss once; unlock next configured difficulty once
set cooldown timestamp; write result; clear active_raid; mark resolved ID
atomic commit; transition to village
```

Final boss award must precede inventory merge in actual implementation; pseudocode describes the same atomic operation. If player death occurs before a final-boss kill in the same tick, DEFAULT resolve player defeat first; otherwise a confirmed living-player final kill resolves clear and suppresses subsequent damage. Use deterministic event ordering and tests.

### 5.3 Real-world clocks

Use UTC epoch seconds for merchant windows and dungeon reset availability; monotonic active simulation time for corruption/downed/combat cooldown. Merchant window `floor(utc/1800)`. Generate stock deterministically from slot seed + merchant ID + window; save offers and purchased quantities, don't reroll on reload. After multiple offline intervals, generate latest window only (no catch-up rewards). Store last seen UTC, clamp backwards clock changes for progress and don't reroll past windows. Device clock can be manipulated offline; do not add server dependency or claim tamper-proof time. Unclean-exit cooldown starts from last persisted raid activity timestamp (clamped against current time), so elapsed offline time may satisfy it. A large forward-clock jump is an offline limitation; avoid awarding passive money/XP. Inject fake clock in tests.

## 6. Dungeon generation and navigation

Use room-and-corridor generation seeded by unique raid seed and floor ID. Generate separated rooms with walls, connect via randomized spanning tree or connected graph, add controlled loops/dead ends, reserve entrance and boss rooms with adequate arena footprint. Place boss at a far reachable node; optional treasure/trap rooms off main route. Avoid impossible locked paths. Use flood fill/BFS to verify entrance-to-boss and boss-to-stairs on floors 1–4; no required path through lethal trap; ensure doors and corridors fit actors. Set bounded generation retries and fallback template; never spin indefinitely. Use separate random streams for map, loot, shops, combat if practical. Test hundreds of seeds across floors. Suggested starting maps 48–80 tiles per side, corridor width 2–3 tiles, 8–16 rooms depending on floor; tune after profiling. Target a normal appropriate party finding boss in roughly 5–10 active minutes with time left to fight, not guarantee a fast clear regardless of build. Allow shortcuts and fog; no minimap omniscience by default.

Use AStarGrid2D or equivalent grid navigation compatible with selected Godot version. Static walkability from tiles/doors; dynamic local avoidance and threat-cost overlay. Don't rebuild full grid each frame. Rate-limit replans, stagger companion updates and use cached paths/spatial buckets. In narrow corridors use formation slots/single file; avoid friend collision obstruction. Do not teleport across walls or unrevealed areas to recover stuck companions; replan or reposition only to safe valid nearby reachable tiles. Enemy AI uses efficient local chase/attack states with line of sight and bounded awareness, not global full-map path search every frame. Spawn from valid locations away from immediate player view; pool actors/effects only if profiling warrants it. Initial population cap e.g. 30 ordinary enemies per active floor, boss adds separate modest cap; tune for device.

## 7. Combat and companion decision model

Damage applied only during valid hit frames, respecting team, range, line of sight as appropriate and invulnerability. No repeated damage from one swing unless skill explicitly multi-hit. Projectile/area ownership and lifetime bounded. Actor states: idle/move, attack/cast, dodge/block, hit/status, incapacitated, terminated (companion) or defeated (player/enemy). Use timers based on active simulation and consistent order. Telegraph danger before damage. Enemy and companion use same combat validation as player; no magical free immunity.

Companion behavior can be utility-scored FSM, not ML. Suggested decisions at 5–10 Hz staggered, movement every physics tick. Immediate imminent hazard check can be faster. Evaluate priorities:

1. If contract inactive/downed: no normal behavior.
2. Evade imminent telegraphed lethal/high damage or trap, even at full HP.
3. Obey player Retreat; choose safe reachable regroup position; heal if needed.
4. If low HP, surrounded, backline threatened or predicted damage high: retreat/kite/reposition; request/use healing. Choose candidate safe tiles by path length + threat exposure + ally distance + dead-end penalty.
5. Cleric prioritize self/critical allies with predicted risk; Guardian taunt/intercept threats; Ranger/Mage maintain range and line of sight; Warrior/Assassin choose appropriate targets.
6. Reengage only with safe conditions and hysteresis (e.g. health at least threshold+20 percentage points, or tactical safe ranged attack while retreating if compatible).
7. Follow/regroup if no appropriate target. Never use extraction or independently leave floor.

Potion use is a validated atomic inventory transaction; individual cooldown and optional reserve; competing companions cannot consume the same last potion. No potion/skill revives a downed ally unless explicit Phoenix Feather rescue. Rescue manual interaction completes only before expiry and with available item; multiple rescues allowed. If timer hits zero first, terminate and save. Automatic end-of-raid rescues don't require cast time. Class skill behavior testable without rendering.

## 8. Starter balance and formulas

These are implementation defaults, not approved immutable numbers. Store in data files with units, document tuning changes. Favor simple monotonic curves and finite numerical checks. Use safe integer arithmetic for currency and XP or exact decimal encoding; saturate at safe technical boundaries with an explicit overflow warning rather than wrap. Unlimited is absence of a gameplay level cap, not mathematically infinite machine memory. Validate non-finite numbers. Use safe rate formulas and avoid repeated per-tick multiplicative drift.

| Parameter | Starting default |
|---|---|
| XP to next level L | `ceil(60 + 40*L + 12*L*L)` |
| Attribute award | 5 per level (MUST) |
| HP | `80 + 8*VIT + 5*(L-1) + gear_hp` |
| Physical attack | `gear_attack + 2*STR + 2*(L-1)` melee; use AGI for bows |
| Magic attack | `gear_magic + 2*INT + 2*(L-1)` |
| Defense | `gear_defense + VIT` physical; `gear_resistance + INT` magical |
| Damage after defense | `max(1, round(raw * 100/(100+max(0,defense))))` |
| Stamina | `60 + 4*END`; regen `5 + sqrt(END)` per second |
| Critical chance | `min(0.60, 0.05 + 0.5*LUK/(LUK+150) + gear_crit)` |
| Critical damage | 1.5× before defense |
| Attack speed | bounded, e.g. 0.7–3 attacks/sec |
| Dodge | 0.2s invulnerability, 1s cooldown, 15 stamina |
| Potion cooldown | 4s per actor |
| Rescue | 20s window, 3s interaction, 50% HP, one item |
| Return cast | 5s, one item on success |
| Floor corruption | 5% of base stats per extra minute, no cap |
| Coin reward bonus | max +50% corruption; difficulty coin factor capped e.g. 2× |
| EXP reward bonus | max +100% corruption; floor/difficulty XP curve separately tunable |

Apply role-specific multipliers to HP/attack/defense; start all attributes at 10. Companion point allocation deterministic class weight distribution with remainder stable (e.g. Guardian VIT/END, Mage INT/VIT, Cleric INT/VIT, Ranger AGI/VIT). Never grant player points from a class switch except refund previously spent earned points. Handle multi-level XP gains; use efficient cumulative threshold lookup/binary search rather than unbounded per-level loops for extreme values.

### 8.1 Example initial combat/loot data

Prototype baseline stats (Normal/solo, before party and corruption; tune by playtest):

| Enemy | HP | ATK | DEF | XP | Gear drop % |
|---|---:|---:|---:|---:|---:|
| Slime | 55 | 8 | 2 | 8 | 6 |
| Goblin | 80 | 12 | 4 | 12 | 12 |
| Spider | 100 | 15 | 5 | 18 | 14 |
| Wolf | 125 | 18 | 6 | 22 | 15 |
| Orc | 180 | 23 | 12 | 30 | 20 |
| Ogre | 320 | 35 | 18 | 48 | 35 |
| Golem | 360 | 32 | 30 | 55 | 30 |
| Skeleton | 240 | 29 | 16 | 40 | 22 |
| Undead knight | 400 | 42 | 28 | 70 | 35 |

Set boss base HP initially e.g. 900/1500/2400/3600/5200 and damage 20/26/35/45/58; use telegraphed attack patterns and bounded adds. Starter gear ATK ~15 and class stats tuned to provide a fair solo first floor. Floor-specific stronger variants via data. Species material drop e.g. 65%; potions low independent chance. Base conditional gear rarity weights 50/27/15/6/1.8/0.2 (sum 100). Define explicit normalization: multiply non-common weights by bounded increasing floor/difficulty/corruption/LUK factors then normalize all weights; limit total rare+ chance bonus and preserve nonzero common probability. Equipment drop chance capped (e.g. 75% non-boss); boss gear guaranteed default. Coin award capped; never directly multiply by unbounded corruption or player level. Boss exclusive material guaranteed default. Use tier distributions by floor/difficulty with unbounded but exponentially decreasing tail where needed; level requirements and price scale with tier. Shop tiers sampled independently of player progress via geometric-like distribution (finite numerical representation, no player-level gate); weight high tiers and rarities rarer. No hardcoded max level 100.

Sample skill cooldowns (seconds): Warrior 8/5, Guardian 10/14, Assassin 8/6, Ranger 5/10, Mage 6/10, Cleric 5/12. Define ranges, attack coefficients, durations and targeting per skill in data. Validate at startup that exactly two skills per class exist. Build first tuning set and adjust after real combat playtests rather than treating sample values as final.

### 8.2 Economy integrity

Integer bronze only; display `G = value / 100 floor`, `S = (value % 100)/10 floor`, `B = value % 10`. All quantities and costs nonnegative, no float currency. Reject insufficient funds, stock, capacity or ingredients without partial mutation. Upgrade RNG result committed alongside deduction; no reroll on load. Selling price below retail and expected crafted/dismantled resale below input cost; test no profitable conversion cycle. Low coin drops from GDD; cap gold multipliers across difficulty and corruption. Track net coins and materials per raid, costs of supplies/rehire/upgrades, and affordability. Provide feasible starter supplies and cheap material farming so losing contracts cannot softlock player. No automatic monetization or offline earnings.

## 9. Testing and verification

Use native headless test harness or a small compatible test framework if already present. Test domain logic separately from scene integration. CI runs headless import and tests, captures exit codes, then exports APK. Do not claim a test passed unless executed. See roadmap for acceptance matrix.

Specific invariants: no negative wallet/quantity, no duplicate item/contract ID, no more than four active companions, all gear compatibility and level requirements enforced, attribute point conservation, exact currency conversions, no duplicate raid penalties/reward claims, no free extraction/revival/floor heal, no player-level enemy scaling, no companion contract death narrative, no stock rerolls before refresh. Property-test seeded maps and economy. Test Android lifecycle manually on device/emulator when available; CI export alone is not device verification.

## 10. Android packaging and delivery

Create a version-matched Android export preset and automated GitHub Actions workflow. Pin Godot and template versions; install compatible JDK/Android SDK or use a verified versioned image, check package identifiers and licenses, run import/tests and debug export, upload actual APK as workflow artifact. Do not invent exact engine/tool version or download URLs; verify them at implementation. Use a stable application ID e.g. `com.beneathvillage.game` (default; check repo for existing ID). Build for arm64-v8a at minimum, optional armeabi-v7a as practical. Landscape, no runtime internet permission unless engine forces unrelated permission (verify manifest), no external storage permissions required for saves. Choose minimum Android SDK based on engine and target devices; document it. A debug-signed APK is installable for testing; release signing is separate and requires securely supplied keys, never commit credentials. Keep export secrets in CI secrets if needed. Upload named APK and test reports with meaningful retention; provide direct repo run/artifact link when available.

User can download APK on Android, allow installation from that source if prompted, install and open offline. Codex/GitHub can build without user's laptop if repository and CI permissions are available; cannot silently install onto user's phone without a real device-access mechanism and explicit user action. Do not claim device installation or testing unless verified. Document installation, update compatibility (same signing key/application ID), save persistence, limitations and actual build outcome in README.

## 11. Performance, assets and accessibility

Aim 60 FPS on capable Android phones, stable 30 FPS on lower-end hardware. Measure on actual representative device or emulator; record environment. Avoid unbounded spawns/particles, large uncompressed textures, per-frame full-grid searches, excessive dynamic lights, synchronous every-frame file writes. Use nearest-neighbor pixel art filtering, sprite atlases, bounded effects, configurable lighting/shake and audio. Original procedural or properly licensed pixel art assets permitted; track asset source/license and attribution. Replace temporary placeholders before labeling release polished. Touch targets sufficiently large, readable font, visual and textual statuses, sliders for music/SFX, reduce shake option. No online assets fetched at runtime.

## 12. Security/limitations and decisions

Offline saves can be edited and device time changed; integrity checks prevent accidental corruption, not determined cheating. No DRM or network service. Use safe data parsing, schema migrations, deterministic seed handling, no secrets in git. Crash-as-defeat is intentionally punitive under user choice; process reclaim cannot be reliably distinguished from force-stop. The precise cooldown approximation, auto-rescue order, floor healing toggle, starting balance, formula values and technical stack are proposed defaults, not separately confirmed mechanics. Preserve all GDD MUST rules. Report actual blockers and untested behavior in implementation status; do not quietly remove features to obtain a build.
