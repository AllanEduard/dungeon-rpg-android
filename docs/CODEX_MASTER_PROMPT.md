# Codex master prompt — Beneath the Village

Copy everything below the divider into Codex after adding the accompanying GDD, TDD and roadmap to the repository (prefer `docs/`) or making them available in the Codex task context.

---

Develop **Beneath the Village**, an actual installable, completely offline 2D top-down pixel-art Android dungeon RPG, in the GitHub repository I have selected. The working title can remain for now.

Read these documents completely before editing:

- `GAME_DESIGN_DOCUMENT.md` — authoritative consolidated gameplay specification.
- `TECHNICAL_DESIGN_DOCUMENT.md` — technical implementation, persistence, AI, formulas, build and testing guidance.
- `IMPLEMENTATION_ROADMAP.md` — phases, acceptance tests and completion criteria.

Find the files at the repository root or `docs/`, whichever is available. If both copies exist, use the latest explicitly provided version and record which files you used. The GDD's MUST requirements are binding; the TDD and roadmap describe how to implement and verify them. Defaults and numerical examples are starting points, not immutable balance. Do not resurrect superseded rules or introduce major features not specified. Where technical details remain open, choose the simplest practical implementation and document it.

## Objective

Implement the game itself, not just a plan, UI mockup, web game, design document, or first-floor demo. Use Godot 4 stable with GDScript unless existing repository constraints demand a justified alternative that still delivers a native offline Android APK. Do not require my laptop, online gameplay, server, external AI, or accounts. Use GitHub Actions for builds and produce an installable APK artifact. I will download and install the APK on my Android device if you cannot access it directly. Do not claim you installed or tested it on a phone unless you actually did.

## Non-negotiable gameplay snapshot

- Six physically explorable village buildings: home, shop, blacksmith, alchemist, adventurers' guild, enchanter.
- Five procedural maze floors, one accessible-on-discovery boss each. Independent 15-minute grace starts upon entering each floor; after it, monster/boss stats grow linearly without gameplay cap, rewards capped. Defeat floor 5 forces teleportation. Every completed, extracted or defeated raid starts a 10-real-world-minute reset.
- Voluntary extraction requires a consumable. Automatic floor-transition HP recovery requires a consumable; otherwise no free recovery. Closing the app during raid counts as defeat. Pause/temporary background with live process is not defeat.
- Six selectable classes with exactly two active skills each, paid switching, unlimited player level, five manually allocated attribute points per level. Gear requires level and class, random modifiers, six rarities, upgrades through +10; failure consumes currency/materials only.
- Up to four AI companions, one-time paid contracts with no salary; level/gear automatically scale with player. Intelligent role-based behavior, self-preservation and retreat from combat, repositioning, healing and regrouping. They cannot independently leave dungeon. Partial enemy scaling locked at raid entry, not player-level scaling.
- Companion zero HP means 20-second incapacitation, not death. Rescue requires one item, restores 50% HP, unlimited times while supplies last. At extraction/defeat auto-consume available rescue items; otherwise contract ends and companion returns to Guild; rehire requires payment. No permanent companion deaths or memorials. Shared player consumables.
- Low currency rewards; 10 bronze=1 silver, 10 silver=1 gold, all interchangeable. Defeat loses 30% of newly acquired raid currency/materials, not secured wealth/gear/XP. Shop refreshes every 30 real-world minutes including offline, offers all tiers/rarities regardless of progress, enormous prices for high rarity. No free stock reroll on restart.
- Repeatable guild quests and permanent achievements. Three independent persistent save slots. Offline mobile landscape controls and coherent pixel-art assets.

## How to execute

1. Inspect existing repository, branch, files and environment. Preserve unrelated work. Verify stable Godot version, matching export templates, compatible Android SDK/JDK and CI permissions. Establish a runnable project and build baseline.
2. Create/update `docs/IMPLEMENTATION_STATUS.md` to track actual progress, decisions, test results and blockers. Implement phases in roadmap order, starting with movement and save integrity. Run tests at each milestone. Keep code modular but simple; store tuning parameters in validated data rather than hardcoding them across scripts.
3. Implement the complete required mechanics incrementally. Do not simplify away AI behavior, actual interiors, five floors, six classes or transactions merely to make the build pass. Use original or properly licensed pixel-art/audio assets; document attribution. Replace placeholders before calling it finished. Do not use paid dependencies without approval.
4. Prioritize correctness of currency/loot provenance, contract rescue, raid end and crash recovery. Defeat must be applied exactly once; avoid duplicate loot or currency generation. Verify seed reachability, autonomous retreat, shared inventory, shop timers and level/rarity restrictions using deterministic tests.
5. Run headless Godot import/tests, Android export and available emulator/device checks. Fix failures. Set up a pinned GitHub Actions workflow that uploads a real Android APK artifact. A debug-signed APK for testing is acceptable; do not commit signing credentials or claim release signing if not configured.
6. Update README with controls, installation, requirements, build commands, asset licenses and known limitations. Provide the actual GitHub Actions run/artifact link when available, commit/branch, verified test outcomes, and outstanding gates. If any tools/permissions prevent completion, implement what can be done and report exact blockers. Do not fabricate successful tests, builds, screenshots, installation or completed features.

Do not spend the entire task producing another plan. Start implementing and continue through verified milestones as far as the environment permits. If the task must be continued in another run, leave a clean runnable checkpoint and an accurate implementation status with the next concrete step. Do not restart from scratch on continuation. Keep the game design consistent with the supplied documents.
