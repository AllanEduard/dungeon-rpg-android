# Beneath the Village — Game Design Document

Version 1.0 | Working title | Target: offline Android action RPG

## 0. Authority and scope

- **MUST** denotes a confirmed user requirement or a necessary consequence of one. **DEFAULT** denotes an implementation choice proposed to make the first release coherent; it may be tuned without changing a MUST. **TUNABLE** denotes numerical balancing, not a promise of final balance.
- This document consolidates the latest decisions. Where older discussions conflict, the following rules win: companions do not die; rescue restores 50% HP and requires an item with no per-floor or per-raid cap; currency has three interchangeable denominations; player level has no gameplay cap; closing the app during an active raid counts as defeat; shops refresh every 30 real-world minutes and can list any rarity or tier regardless of player progression; floor healing requires an item; paid class changes; failed upgrades consume money and materials only.
- Build a complete, installable Android game, not a browser game, a static demo, or an online service. No gameplay network requirement, account, ads, microtransactions, or external AI model.
- First release scope: one village, six buildings with walkable interiors, five dungeon floors, five primary bosses, six classes, up to four AI companions, three isolated save slots, repeatable quests and achievements, offline progression. Do not add multiplayer, hunger, equipment durability, salaries, town management, or an extensive campaign.

## 1. Player experience

A medieval fantasy adventurer lives in a peaceful village beside an increasingly dangerous dungeon. Prepare supplies, recruit companions, improve gear, enter a maze, fight and loot, locate and defeat the floor boss, proceed deeper or spend a return item, then use the village to recover and prepare again. The dungeon rewards both efficient boss hunting and deliberate risk-taking through corruption. Permanent progress must feel meaningful: enemies never automatically match the player's level.

Top-down 2D pixel art, landscape, direct joystick movement and real-time manual combat. The player controls only their own character; companions use offline game AI. Warm village, ominous dungeon, clear silhouettes, readable hit telegraphs, and uncluttered mobile controls.

## 2. Village

All six buildings MUST have actual walkable interiors, doors, collision, furniture and interactable NPCs or objects; service panels may open from those interactions. Village is safe; no combat or corruption timer.

| House | Service |
|---|---|
| 1: Home | Free rest (restore active party HP/stamina, clear transient status effects); personal storage and overflow reward chest |
| 2: General Shop | Buy basic supplies and sell eligible loot, materials and gear |
| 3: Blacksmith | Buy gear, craft, upgrade, dismantle |
| 4: Alchemist | Buy/craft healing, stamina and status-removal items, return scrolls, recovery elixirs and rescue items |
| 5: Adventurers' Guild | Hire/re-hire/dismiss companions, party settings, paid class switch, paid attribute reset (default), repeatable quests and achievements |
| 6: Enchanter | Apply class-compatible magical effects and gear modifiers using coins/materials |

DEFAULT: village services remain accessible throughout the dungeon cooldown; resting does not end cooldown. Active companions may be visible in village but do not obstruct travel. No fallen-adventurer memorial or death record; a contract history may record completed/terminated contracts without suggesting death.

## 3. Dungeon lifecycle

MUST: exactly five floors in each raid; each is a complex procedural maze with guaranteed reachable boss chamber. Layouts change on dungeon reset. Boss door opens immediately on discovery, without keys or mandatory miniboss. Fog of war reveals explored areas; minimap/full map retains revealed tiles during the floor. Floors feature corridors, branching rooms, dead ends, enemies, chests and optional secret passages/traps/safe rooms. No free extraction from entrance or safe rooms.

| Floor | Theme | Ordinary enemies | Boss |
|---|---|---|---|
| 1 | Goblin Ruins | Goblin, slime | Goblin King: summons, sweeping strike |
| 2 | Venom Caverns | Spider, venomous slime | Spider Queen: webs, poison, adds |
| 3 | Orc Stronghold | Orc, war wolf, goblin | Orc Warlord: charge, cleave |
| 4 | Forgotten Mines | Ogre, stone golem | Ancient Golem: slam, exposed core |
| 5 | Forsaken Sanctuary | Skeleton, undead knight, corrupted variants | Undead Sovereign: curses, AoE, summons |

DEFAULT: floor 1–4 boss defeat opens one-way stairs; the party may keep exploring that floor but no normal reinforcements spawn and corruption growth stops. Existing monsters retain current strength. Prior floors cannot be revisited. Bosses cannot be farmed twice in the same raid. Floors 1–5 form one continuous raid, with no village service access between them. No automatic free HP/stamina/status reset on floor changes. Skill and potion cooldowns carry across floors. DEFAULT: downed companions must be rescued or explicitly left behind (contract terminated) before advancing; floor recovery elixirs do not rescue them.

### 3.1 Timer and corruption

- At the instant the player enters each new floor (including floor 1), start an independent 15-minute grace period. It does NOT begin at boss encounter. A new floor starts with fresh corruption, regardless of prior floor corruption.
- There is no hard raid or floor time limit. At 15 minutes, corruption begins; missing the threshold is not defeat. The multiplier increases proportionally with active elapsed floor time, affecting all living enemies, the boss, and new spawns. It has no gameplay cap.
- TUNABLE initial formula: `C = 1 + 0.05 * max(0, active_floor_seconds - 900)/60`. Scale health, physical/magical damage and defense; keep movement speed/attack cadence bounded for readable combat. Preserve existing enemies' health percentage when changing max HP; never reset their health to full. Update at a fixed interval, not every frame. Stop at boss defeat and freeze multiplier for remaining enemies.
- Pause and temporary backgrounding suspend active simulation and corruption while process survives. Menus that intentionally pause gameplay also pause the timer. Real-world shop and reset timers do not pause.
- Better corruption rewards MUST exist, but reward multipliers/probabilities MUST be bounded. DEFAULT: coin bonus `min(0.50, 0.20*(C-1))`, EXP bonus `min(1.0, 0.40*(C-1))`; equipment rarity weights improve with a capped bonus (see balancing). No unlimited money from waiting.
- DEFAULT: spawn waves from valid unseen or distant spawn points, maintain per-floor population cap, never spawn inside player collision, traps or safe rooms. Boss adds also respect a reasonable cap. Stop scheduled ordinary spawns on boss defeat.

### 3.2 Raid end and reset

- Floor 5 boss defeat MUST immediately resolve final rewards and automatically teleport the whole active party to the village; no manual exit or continued Floor 5 exploration. Resolve downed companions via inventory-based auto-rescue before teleport. Show results in village. Unlock the next difficulty if this is a first clear of the current mode.
- Voluntary withdrawal MUST require a consumable return item. No free exit, quit-to-village, or free extraction portals. DEFAULT: Scroll of Return needs 5 seconds uninterrupted casting; damage/movement interrupts; only consume upon success. All loot retained. No mode unlock on extraction.
- Player HP reaches zero: defeat. Closing the game during an active raid: defeat, including force stop, process termination/crash or changing save slot to leave raid. Merely pausing or switching apps while process survives is not defeat. On reopening after an unclean exit, resolve pending raid defeat exactly once. Do not resume a terminated raid.
- On defeat lose 30% of newly acquired raid currency and newly acquired monster/crafting materials only; prior wealth/items, acquired equipment, experience and existing active contracts are retained except failed rescues. DEFAULT: floor integer loss separately per remaining acquired material ID and underlying bronze currency. Track raid loot separately from prior holdings; consumption removes a quantity from its actual provenance, so no duplicate deductions.
- Every raid ending (clear, extraction, defeat) starts a 10-minute real-world reset/cooldown. Dungeon entrance locked until elapsed; timer continues when app closed. For an unclean process termination, DEFAULT use persisted last raid activity time as approximate end, clamped against current time. New raid always starts at Floor 1, with fresh seed, bosses, spawns, treasure, fog and corruption. No reset of player, quests, contracts, or secured possessions.

### 3.3 Difficulty modes

MUST: clearing all five floors unlocks harder mode(s), previous modes stay selectable. DEFAULT five named modes initially: Normal, Hard, Expert, Nightmare, Abyssal; base stat multipliers 1, 2, 4, 8, 16 are provisional. Use distinct elite frequency and boss patterns as feasible; do not require endless extra modes just because player level is unlimited. Higher difficulty provides better bounded loot quality, tier progression and XP. Keep normal runs meaningful for new characters. Player level/equipment is not an enemy scaling factor.

Party-size scaling MUST be partial and locked at raid entry. TUNABLE for n=1..5: HP multiplier `1+0.45*(n-1)`, attack `1+0.10*(n-1)`, defense default 1. Combined stat: `base_for_floor_and_species * difficulty_stat_multiplier * party_stat_multiplier * C`. Never recalculate party-size multiplier when a contract terminates. Extra companions must deliver net advantage, not simply cancel their contribution through scaling.

## 4. Characters, classes and combat

Player selects class at creation; paid switching at Guild, retaining level/XP/inventory/currency/unlocks. DEFAULT refund manual attribute allocation on switch; unequip incompatible gear safely (send overflow to home chest). Paid reset without switch is offered. Basic attack, dodge and shield block (where applicable) are actions, not additional class skills.

| Class | Role / weapon | Skill 1 | Skill 2 |
|---|---|---|---|
| Warrior | Melee DPS, sword/axe | Whirlwind (AoE) | Power Strike (single target) |
| Guardian | Tank, sword/shield | Taunt (threat) | Iron Defense (damage reduction) |
| Assassin | Burst DPS, daggers | Shadow Step (reposition) | Fatal Strike (burst) |
| Ranger | Ranged DPS, bow | Piercing Arrow (line) | Arrow Rain (AoE) |
| Mage | Magic DPS, staff | Fireball (explosion) | Frost Nova (AoE slow) |
| Cleric | Support, sacred staff | Heal (injured ally) | Holy Sanctuary (area healing) |

MUST exactly two active class skills, available immediately; both player and AI use same cooldowns, hit validation and combat rules. DEFAULT no mana/skill tree, stamina for dodge/block; attack directional aim assist, can move while attacking subject to animation timing, eight-direction movement, no friendly fire, physical/magical damage, critical strikes, poison/burn/bleed/slow/stun. No passive health regeneration inside dungeon. Telegraph enemy heavy attacks with clear shapes and wind-up; dodge provides brief invulnerability with cooldown/stamina cost. Player control should remain responsive during combat.

### 4.1 Level and attributes

MUST unlimited player level (no gameplay cap), five attribute points each level gained, manual distribution. Start level 1, zero earned points, base attributes 10 (TUNABLE). Attribute allocation persists; no overspending, negative values or duplicate grant. EXP from companion kills fully counts for player. Skills scale automatically. Companions match level and receive equivalent earned points with deterministic class allocations, not a copy of player choices.

| Attribute | Use |
|---|---|
| STR | Melee damage |
| VIT | HP, physical defense |
| AGI | Ranged damage, attack speed, dodge efficiency |
| INT | Magic damage, healing |
| END | Stamina, recovery |
| LUK | Critical chance, bounded loot rarity bonus |

No gameplay cap on allocated points/levels; derived rates (crit probability, attack speed, etc.) need bounded or diminishing-return formulas to remain playable. TUNABLE EXP curve and equipment tiers must support extended progression without requiring hand-authored items for every level. Finite machine numeric limits are technical safeguards, not a designed level cap.

## 5. Companion contracts and AI

MUST: recruit up to four companions at Guild, select class (duplicates permitted); enter solo or with 1–4. Pay one-time recruitment fee, no salary. Contracts persist indefinitely unless terminated or player dismisses; rehire requires payment. Companions never permanently die. Return terminated companions to Guild, preserving identity/name and prior records. No memorial. DEFAULT provide stable candidate roster and unique IDs; no duplicate hire of same person. Dismissal no refund.

Companions automatically match player level and equivalent equipped gear progression, adjusted for their class; their gear is virtual and cannot be sold, transferred, dropped or dismantled. Use equipped gear only, not items in storage. Keep role-specific attribute allocation. No independent inventory/loot ownership. All loot and XP belong to player. DEFAULT gear synchronization on safe changes; prevent swapping gear mid-combat; preserve HP ratio when max HP changes, no free heals.

### 5.1 Autonomous behavior

Companions MUST autonomously navigate, attack, use skills, evade incoming hazards, retreat from combat, reposition, seek healing, and regroup. Vulnerable ranged, mage and healer classes should anticipate danger and keep distance, not wait until near-zero HP. They cannot independently enter next floor, consume a return scroll, leave dungeon or abandon party. Player controls four simple party commands: Follow, Engage, Defend, Retreat. Emergency survival overrides aggressive orders; Retreat suppresses offense except protective/healing actions. DEFAULT optional Aggressive/Balanced/Defensive setting at Guild.

| Class | Behavior | Initial emergency HP threshold |
|---|---|---|
| Guardian | Frontline, taunt, intercept threats to allies | 20% |
| Warrior | Frontline, protect backline when needed | 30% |
| Assassin | Flank, isolated targets, escape if surrounded | 35% |
| Ranger | Kite, maintain line of sight and range | 45% |
| Mage | Backline AoE, slow pursuers, reposition early | 50% |
| Cleric | Heal critical allies including self, avoid melee, remain protected | 55% |

Thresholds are TUNABLE and never the sole criterion. AI should score incoming telegraphed damage, proximity/number of enemies, escape accessibility, health, cooldowns, ally positions and potion availability. Retreat to safe reachable locations, not dead ends; reengage only when danger subsides and HP recovers sufficiently (hysteresis). Narrow corridors use single file; rooms allow formations; avoid traps and friendly blocking; recover from stuck navigation without bypassing walls. Use shared player healing items and individual potion cooldowns. DEFAULT configure minimum player potion reserve; no invisible free supplies. Cleric healing is a class skill, not a consumable or floor-transition free heal.

### 5.2 Downed, rescue, termination

- At zero HP, companion becomes incapacitated for 20 active simulation seconds. No attacking, movement or skill use. Not an actual death. Pause freezes the rescue timer. DEFAULT no additional damage/shortening of timer while downed.
- Rescue MUST require a consumable revival item (working name Phoenix Feather); consume exactly one per successful rescue. Restore 50% max HP. Unlimited rescues per floor and raid as long as items are available. No free resurrection via healer, resting, or elixir. DEFAULT player interacts within short range for 3 seconds, interrupted by damage/movement; no charge on failed attempt. Resolve success only if before timer expiry.
- Unrescued at expiry: terminate contract immediately and return adventurer to Guild. Remove from party; no loot from companion. Rehire only with payment in village.
- On extraction or player defeat (including closing app), automatically use one revival item per currently downed companion if available, restoring 50% HP and retaining contract; otherwise terminate. DEFAULT apply same rule to forced final clear; no delay or free rescue. Deterministic slot-order priority when supplies insufficient, optionally configurable at Guild. Expired contracts cannot be rescued retroactively. Persist the result atomically.
- Healthy companions return with existing HP unless the subsequent village rest restores them. DEFAULT defeat respawns player with full HP in home; living companions retain HP until rest. No penalty for companion termination beyond loss of contract and need to pay again.

## 6. Items, loot and inventory

MUST universal drops across enemy types (currency, equipment, etc.) plus species-exclusive materials. Independent drop rolls allow multiple rewards per kill. Every species material should have a crafting, upgrade, potion, enchantment or guild purpose.

| Species | Exclusive material | Use |
|---|---|---|
| Goblin | Goblin Ear | Bounty/material quests |
| Slime | Slime Gel | Healing potions |
| Giant Spider | Venom Sac | Antidote/poison enchantment |
| War Wolf | Wolf Fang | Light gear |
| Orc | Orc Tusk | Weapon crafting |
| Ogre | Ogre Bone | Heavy armor |
| Stone Golem | Golem Core | Shields |
| Skeleton | Ancient Bone | Enchantments |
| Undead Knight | Cursed Steel | Advanced gear |

Bosses have exclusive materials and DEFAULT guaranteed equipment; final boss loot automatically credited or sent to overflow chest. Normal/veteran/elite/corrupted variants optional within initial content; variant rewards distinct from time-based corruption. Drop weights and tier distributions depend on species, floor, difficulty and bounded corruption bonus, not player level directly. Use seeded RNG stored for raid reward audit; no duplicate award on restart.

### 6.1 Equipment

Slots: weapon, shield/offhand, helmet, body armor, gloves, boots, ring, necklace (DEFAULT). Class compatibility and level requirements enforced at equip time; purchase/storage allowed before level requirement. Equipment tier controls base stats independently of rarity; high-level common may outperform low-level legendary in base attack. Rarity controls additional randomized attributes, enchantment slots/quality. Six rarities Common, Uncommon, Rare, Epic, Legendary, Mythic. Upgrade level +0..+10. Unlimited progression supported by procedural tiers using existing art archetypes. Random modifier values and identity are generated once and persisted, not rerolled on load. Bound crit/speed/loot-affecting stats. DEFAULT no durability, gear swapping in combat prohibited.

Upgrade at blacksmith: show materials, price and success probability before committing. MUST failure consumes currency/materials only; no downgrade, destruction, rarity change or reroll. Initial probabilities for +0→+1 through +9→+10: 100/95/90/85/75/65/55/45/30/20%. TUNABLE. Crafting requires defined inputs and yields class-compatible equipment. Dismantling yields materials only; generated companion gear prohibited. Enchantment supports a limited set of physical/magical modifiers; no infinite re-roll for free. Persist all transactions exactly once.

### 6.2 Inventory

DEFAULT 40 backpack slots, 200 home storage slots, stackable materials/consumables up to 999, gear nonstackable, auto pickup within range, sort/filter and comparison. Full backpack leaves ordinary drops on ground; protected boss rewards go to overflow chest on successful award. Overflow chest has no gameplay loss of protected gear and cannot be accessed in dungeon. Preserve currency/loot provenance through stacks to enforce defeat penalties. No item or currency transfer between three save slots.

### 6.3 Consumables

| Item (working name) | Effect | Initial price |
|---|---|---|
| Small Healing Potion | 20% HP, individual | 5 B |
| Medium Healing Potion | 40% HP, individual | 2 S |
| Large Healing Potion | 70% HP, individual | 5 S |
| Stamina Potion | Restore stamina (default 50%) | 1 S |
| Antidote | Remove poison | 1 S |
| Scroll of Return | Extract party | 3 S |
| Elixir of Recovery | Restore 100% HP to living active party on floor transition | 5 S |
| Phoenix Feather | Rescue one downed companion to 50% HP | 8 S |

Prices/effects except confirmed 50% rescue and item requirements are TUNABLE. MUST no automatic healing when entering a new floor without consuming an item. DEFAULT auto-recovery toggle, use one elixir per transition from floors 1→2→3→4→5 if any living party member lacks HP; don't waste at full HP; no free use on initial entry, no downed rescue, no stamina/status reset. Start new floor timer immediately regardless of recovery. Player can choose not to enable auto recovery. Normal potion usage may occur in combat with individual cooldown and finite shared inventory.

## 7. Economy and merchants

MUST bronze, silver, gold interchangeable: 10 B=1 S, 10 S=1 G, 100 B=1 G. Store total integer bronze, display normalized G/S/B. Payment accepts equivalent total regardless of displayed denomination, no manual conversion, no conversion fee. Low direct coin rewards to avoid inflation; wealth primarily from selling loot and meaningful quests/bosses. No passive income or premium currency. All prices, costs, currency awards and calculations use bronze integer values.

TUNABLE ordinary coin drops: slime 0–2 B; goblin 1–3; spider 1–4; wolf 2–5; orc 3–7; ogre 5–12; golem 6–15; skeleton 4–10; undead knight 8–20. Bosses: 1–2 S, 2–4 S, 4–7 S, 7–9 S, 1–2 G respectively. Apply bounded difficulty/corruption coin factors (see balancing); no player-level inflation. If material resale rewards create excessive wealth, tune them alongside coin drops. Ensure viable low-risk income for recovery after failed runs.

MUST merchant inventories refresh every 30 real-world minutes, while playing and offline; reopening cannot force refresh. All equipment tiers/rarities can appear without player progression gating, even if player cannot equip yet. Higher rarity items are enormously more expensive and rarer in stock. DEFAULT basic consumables and entry gear always available; rotating offers are limited quantity and persist until scheduled refresh. Use finite weighted sampling with decreasing but nonzero tier probability, independent of player unlocks. Do not enumerate an infinite range. Purchased stock stays out of stock for that refresh window. Shop lists required level and rarity, allows buying too-high-level items with clear warning. No forced auto-buy or sell.

TUNABLE examples for baseline-tier gear (higher tiers cost more): Common 2–8 S; Uncommon 1–3 G; Rare 8–20 G; Epic 50–150 G; Legendary 300–800 G; Mythic 2,000–5,000 G. Resale default 20–40% of standard purchase value, same rules for all sources; prevent arbitrage between crafting/dismantling/merchant sales. Recruitment fee grows with progression; default beginner 3 G; paid class change 5 G; paid reset 2 G. Existing contracts scale free. Initial wealth DEFAULT 5 G (500 B), starter class-compatible gear, 1 Scroll of Return, 5 small potions, no revival items or companions. Tune entry affordability through playtest.

## 8. Guild quests and achievements

MUST repeatable quests and permanent achievements. DEFAULT quests rotate at 30-minute real-world intervals, accepted quests persist until completed/abandoned and do not reroll mid-quest; max three active quests. Quest reward claimed once. Categories: monster kills, materials delivery, boss kills, speed challenges, no-contract-loss clears, corruption kills, full raid, difficulty clear. Material delivery consumes actual materials. Permanent achievements record once per slot: first kill, four contracts, all contracts intact on clear, +10 gear, first clear, Mythic, wealth milestone, level milestone. Achievement examples not caps; no mandatory quest gates for boss access. Keep rewards modest and non-exploitable.

## 9. UI, UX and art

Landscape mobile HUD: virtual joystick, manual attack, exactly two skill buttons, dodge, class-compatible block (contextual), potion and interact shortcuts; party portraits and HP/status, downed countdowns, floor/difficulty, corruption countdown then multiplier, minimap and expanded map, inventory/pause and compact party commands. Provide safe-area-aware placement for varying aspect ratios, multitouch, clear pressed/cooldown states, readable text, color + labels for rarity and hazards. Default use hold-to-interact for rescue/return with progress feedback. Show cost/stock, insufficient funds/items, wrong class/level, upgrade odds/outcome, comparison, quest progress, and reason for failed extraction or contract termination. HUD must not cover main action.

Pixel art with a coherent limited palette and consistent base sprite/tile scale (default 32px). Directional idle/walk/attack/hit/downed animations, monster silhouettes, boss effects, props and furniture, visible gear when practical, layered dungeon lighting without obscuring telegraphs. Original or appropriately licensed assets only. Audio: village/dungeon ambience, attack/loot/UI sounds, volume controls, mute; no licensed music without permission. Main menu: new/continue three save slots, settings, quit. Tutorial: movement, attack, interact, buy supplies, recruit, dungeon timer, extraction and rescue. Warn before starting without return/revival items, and before quitting raid; no mandatory supplies.

## 10. Persistent progress and results

MUST three independent local character slots, no network/login. Store levels, XP, attributes, class, wallet, gear, inventory, storage, contracts and candidates, settings, unlocks, quests, achievements, merchant offers/stock and cooldown timestamps. Persist active raid journal sufficiently for crash/close defeat resolution; do not resume old raid gameplay. Record recent raid results (floors, elapsed active time, bosses, kills, retained/lost loot, contract outcomes) and show post-raid summary in village. Never describe companions as permanently dead.

## 11. Explicit unresolved tuning, not feature blockers

The user approved mechanics but did not fix exact numbers for base stats, skill cooldowns, spawn caps, maze sizes, economy, difficulty multipliers, XP formula, item tiers, rarity weights, recovery amount for floor item, save schema or art assets. Defaults in this package are starting values, not final balance. Other chosen defaults: no previous-floor travel, no free entrance exit, automatic final clear rescue, floor transition confirmation for downed companions, active-only floor timer, stock/quest window logic, rehire identity retention, no free equipment resync healing, isolated slots, and crash treated as defeat. Codex may tune values while preserving MUSTs and documenting deviations. Do not invent major new mechanics without user approval.
