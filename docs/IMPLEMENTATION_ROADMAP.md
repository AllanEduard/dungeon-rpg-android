# Beneath the Village — Implementation Roadmap

Version 1.0 | Use with GDD and TDD. Implement incrementally; each phase must leave the project runnable. Do not stop at a plan or label an incomplete prototype as the finished game.

## 0. Execution protocol

Inspect repository, branch, existing code and build tools; preserve unrelated changes. Establish `docs/IMPLEMENTATION_STATUS.md` tracking phase, implemented requirements, test commands/results, assets/license, known defects, deviations and next work. Pin compatible stable Godot/Android toolchain after verification. Commit small coherent changes if repository permissions permit; use branch/PR workflow appropriate to existing repo. Do not overwrite user work, commit secrets or invent build/test success. If a phase is blocked, implement safe independent work and report precise blocker. Use current docs for changing engine APIs/build steps. Prefer KISS and data-driven systems. Do not ask user to choose ordinary implementation details already covered by defaults; ask only for truly blocking permission/signing/access or contradictory requirements that cannot be safely resolved.

## 1. Phases and exit gates

| Phase | Scope | Exit gate |
|---|---|---|
| 0 — Project/CI baseline | Inspect repo; pin engine; project structure; minimal Android export; headless smoke test; status file | Project imports/runs; CI workflow can export test APK or precise missing dependency documented |
| 1 — Playable foundation | Three character slots, class selection, top-down movement, camera, collision, joystick/multitouch, basic HUD, safe village and save infrastructure | Android touch movement and slot isolation; village save/reload works; headless tests pass |
| 2 — Village and economy | Six walkable interiors/NPCs, home/rest/storage, wallet, basic shops, rotating stock, transaction validation | Every building enter/exit and service interaction works; currency and refresh tests pass; no menu-only replacement |
| 3 — Dungeon and combat vertical slice | Floor 1 seeded maze, fog/minimap, enemy AI, basic attack, two Warrior skills, Goblin King, loot, stairs, floor timer skeleton | One complete playable floor; solvable seeds; player can fight, loot, and defeat boss; exit rules work |
| 4 — Raid state and recovery | Five floors, independent timers, corruption, extraction/recovery items, all raid end types, 30% defeat penalty, 10-min reset, difficulty unlocks | Full raid flow from start to final teleport; no free exit/heal; app closure defeat exactly once; clock tests |
| 5 — Classes and companions | Six classes/12 skills, manual attributes, unlimited level, paid switch, four recruits, AI navigation/role behavior, shared consumables, contract/rescue logic | All classes playable; AI retreats and regroups; unlimited item-based rescue; no permanent death; end rescue rules tested |
| 6 — Complete content/progression | All species/materials/boss patterns, loot tiers/rarity/modifiers, equip requirements, upgrade/crafting/dismantle/enchant, all merchant tiers, quests/achievements | Full progression loop across all five floors/difficulties, no economic exploits, gear/rescue/quest transactions persistent |
| 7 — Polish and balancing | Cohesive pixel art, animation, audio, tutorials, full HUD, accessibility, mobile performance, affordability and reward tuning | No critical placeholders in user-facing release, readable landscape UI, tested performance or explicit device-test blocker |
| 8 — Final delivery | Regression tests, Android workflow, final APK artifact, README/install guide, status and remaining defects | Actual APK build succeeds and artifact is accessible; test report truthful; offline launch verified if device/emulator available |

Phases may overlap when dependencies warrant. Phase 3's first-floor vertical slice is an internal milestone, not permission to omit remaining four floors. All five bosses, six classes, six interiors and full contract/economy mechanics are release requirements. Temporary assets are acceptable early; replace them before declaring release complete.

## 2. Implementation acceptance tests

Use automated domain/integration tests wherever possible; use engine headless harness for data and world checks. For manual Android tests, record device/emulator, version, observed result; if unavailable, mark NOT RUN, not PASS. Inject fake time, seeds and RNG for deterministic test cases. Do not hardcode special outcomes in production just to pass tests.

| ID | Scenario | Expected result |
|---|---|---|
| SLOT-01 | Create three characters, change wallets, unlocks and stock | Independent slots, no cross-slot transfer; fourth slot not offered |
| SLOT-02 | Restart in village after transactions | Correct saved progress; no raid defeat |
| VIL-01 | Enter all six building doors and interact | Walkable distinct interiors, correct service and exit |
| VIL-02 | Rest with injured party | Free recovery; does not clear dungeon cooldown |
| MAP-01 | Generate ≥100 seeds per floor | All boss chambers reachable, valid stairs, no spawn in wall, bounded retries |
| MAP-02 | Reveal and inspect minimap | Only explored tiles shown; player can navigate and discover boss without key |
| RAID-01 | Enter floor 1, then floor 2 | Independent 900-second grace starts immediately at each entry; no carryover corruption |
| RAID-02 | Advance fake active time to 899s, 900s, 1200s | Base stats until grace ends; at 1200s default C=1.25; no hard loss |
| RAID-03 | Enemy injured while corruption increases | Same HP percentage (rounding allowed); new spawns and boss use same multiplier |
| RAID-04 | Boss 1–4 defeat | Stops corruption growth/reinforcements; optional exploration; next floor opens; no backtracking |
| RAID-05 | Enter next floor without elixir | Existing HP persists; no automatic free recovery |
| RAID-06 | Enter next floor with auto heal + one elixir | One consumed if needed, living party healed, no downed rescue; timer starts |
| RAID-07 | Clear floor 5 | Final loot awarded once, auto rescue resolution, forced village teleport, next mode unlock, 600s cooldown |
| RAID-08 | Attempt exit without item | Denied; entrance/safe room do not provide free exit |
| RAID-09 | Attempt return cast and get hit | Interrupted, item retained; successful cast consumes one, keeps loot, resets dungeon |
| RAID-10 | Defeat with secured 500 B + raid 101 B and 11 newly gained material | Lose 30 B and 3 material; retained gear/EXP; secured funds/items unchanged |
| RAID-11 | Kill app in raid and reopen twice | Standard defeat applied once only; no duplicate penalties/rewards/rescues; village load |
| RAID-12 | Pause/background and resume same process | No active simulation time advances; no penalty |
| RAID-13 | Reenter after 600 real-world seconds | Fresh raid starts floor 1; new seed/fog/bosses; selected difficulty persists |
| RAID-14 | Increase player level while preserving floor/mode/party | Enemy stats do not scale with level |
| RAID-15 | Enter with 1 vs 5 characters, then lose contract | Partial multipliers as configured, locked for raid; no mid-raid recalculation |
| RAID-16 | Corruption at extreme elapsed time | Stat growth unbounded in gameplay, finite safe arithmetic; reward cap enforced |
| CLS-01 | Select each class, use basic attack and both skills | Exactly 2 distinct active skills; cooldown/hit effects valid |
| CLS-02 | Gain multiple levels including crossing 100 | No level cap; exactly five points per earned level; no duplicate point grants |
| CLS-03 | Allocate beyond available points, change class with insufficient funds | Invalid operation rejected; paid change retains progress, handles gear safely |
| AI-01 | Recruit four companions, attempt fifth/duplicate identity | Cap four, no duplicate individual; duplicate classes allowed |
| AI-02 | Increase player level/gear | Companion role-compatible equivalent progress, no transferable gear or free HP refill |
| AI-03 | Mage/Ranger/Cleric threatened at high HP | Moves out of impending damage, maintains distance, avoids wall/dead end |
| AI-04 | Backline low HP and potion/cleric available | Retreats, uses shared potion or seeks healing, returns when safe |
| AI-05 | Narrow corridors, hazard, separated party | No blocking, path replan/regroup, no independent exit/next floor |
| AI-06 | Two companions try last potion at once | One valid consumption; stock never negative |
| CON-01 | Down companion, rescue with no feather | No rescue, contract expires after 20 active seconds, returns to Guild |
| CON-02 | Rescue same companion multiple times on one floor | Each consumes one feather, restores 50% HP; no artificial rescue cap |
| CON-03 | Timer expires before interaction completes | Contract terminates; no free late rescue; item not consumed for failed rescue |
| CON-04 | Extract or defeat with 3 downed and 2 feathers | Exactly 2 saved at 50% HP, 1 contract terminated; deterministic order |
| CON-05 | Clear final boss with downed companions | Same end rescue policy, immediate forced exit; no free revival |
| CON-06 | Rehire previously terminated companion | Pay again, same identity retained, current player level/gear synced |
| ECO-01 | Pay 5 G from 500 B equivalent | Purchase succeeds regardless of denomination; exact integer accounting |
| ECO-02 | Buy/sell with insufficient funds or stock | No partial mutation, negative counts or duplicate items |
| ECO-03 | Refresh shop after 29:59 vs 30:00 window change | Stock stable within same window, new offers after rollover, purchased stock stays spent |
| ECO-04 | Close app several refresh intervals, reopen | Latest window stock only; no free currency; no immediate reroll on repeated launch |
| ECO-05 | Low-level player sees high-tier Mythic offer | No progression gating on listing/buying; equip denied by level/class; steep price |
| ECO-06 | Check ordinary coins and corruption/difficulty cap | Low configured payouts, bounded rewards; no exploit cycling craft/resale/dismantle |
| GEAR-01 | Generate items across six rarities | Distinct tier/rarity/required level/modifiers persisted; no reroll on load |
| GEAR-02 | Force failed upgrade using deterministic RNG | Only cost/materials lost; gear level and modifiers unchanged |
| GEAR-03 | Upgrade to +10 and attempt further upgrade | Max +10 enforced, no further charge |
| GEAR-04 | Attempt to sell/dismantle companion equipment | Denied; no generated tradeable item |
| INV-01 | Fill inventory and acquire final boss rewards | Protected equipment safely delivered to home overflow; no loss or duplication |
| QST-01 | Complete repeatable quest and claim twice | Single reward; accepted quest persists through board refresh |
| QST-02 | Clear raid/earn achievement and reload | Achievement recorded once; harder mode stays unlocked |
| SAVE-01 | Simulate interrupted transaction and corrupt primary snapshot | Recover last valid save, no partially applied money/contract mutation |
| SAVE-02 | Crash after committed final clear before teleport | No duplicate reward, no reinterpretation as defeat |
| UI-01 | Landscape multi-touch movement + skill, pause and menus | Responsive, no accidental actions, readable HUD, proper touch handling |
| AND-01 | Install exported APK and launch in airplane mode | Native offline game, no login, main menu and gameplay work |
| AND-02 | Android background/force-stop lifecycle | Pause or defeat as specified; saved slot intact |
| AND-03 | Stress populated room with four companions | Record FPS/frame pacing, memory, navigation; tune spawn limits |

## 3. Required quality checks and final handoff

- Run headless import and all automated tests; show commands, exact counts and failures. Add unit/integration tests as systems are implemented rather than only at end.
- Verify data IDs, required 5 floors/5 bosses/6 classes/12 skills/6 interiors, six rarities, three slots, item prices/loot tables and licenses. No hidden placeholder features presented as complete.
- Playtest solo and five-member party, deliberately fail a raid, extract, clear five floors, unlock next mode, and rehire a terminated companion. Test early economy affordability and higher-rarity price curve; record balancing changes.
- Build actual Android APK in GitHub Actions with pinned compatible engine and templates. Publish workflow artifact, link run and artifact if available. No secret signing key in repo. Debug APK acceptable for user testing; distinguish from production-signed release.
- Provide install steps, version/commit, minimum device requirements as actually configured, what is implemented, what was tested, known issues and any missing requirements. Do not claim installation onto phone without actual device access.
- User-approved MUSTs remain unchanged unless user requests a change. Proposed defaults may be adjusted and documented. If time/tooling prevents full implementation, commit working phase, update status and explicitly list outstanding gates rather than claiming full delivery.
