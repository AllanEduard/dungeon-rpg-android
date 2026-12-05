# Implementation status

The four attached specifications were copied into this directory unchanged. This checkpoint targets Godot 4.7.2 stable with the matching Android template and uses the Compatibility renderer. The game runs as a native, offline Android project.

## UI and equipment rework

- Profile, Attributes, Home Storage, equipment comparison, Blacksmith Advancement, and both General Shop modes use the fullscreen layout with the existing sprites and Flavia typeface. Companions use the shared equipment comparison. Attribute changes preview locally until Apply.
- Equipment is shared across the eight categories. Each category accepts up to 100 unique IDs, including equipped items. Loot beyond the cap is discarded with a notification. Purchases, buyback and crafting check space before charging. Only eligible item stacks move through Home Storage.
- Tierless equipment uses a category primary stat and the existing rarity bands. Level requirements keep their existing generation and eligibility rules. Pricing and material requirements use the previous entry-level rarity values. Migration retains IDs, locks, equipment assignments, level requirements, advancement and older overflow. It moves the historical Attack and Defense into the tierless stat breakdown, so categories that previously lacked their new primary stat gain that contribution. The original save is archived as `.pre-tierless`.
- Advancement uses the live rarity-based material and currency schedule, including guaranteed single-step success and the first threshold’s saved eligible stats. The older failure schedule ends at +10, so a failure curve for +1 through +30 remains a balance decision.
- General Shop keeps its existing catalogue, accepted sale items and 30-minute stock schedule. It validates live price, quantity and stock before committing, and keeps equipment sales at the Guild.
- Godot 4.7.2 passed 3,030 regression checks. The Android 14 emulator installed the signed Guild Preview update in place, retained the previous Warrior save and produced an identical pre-migration archive. Touch input opened Profile and Attributes and completed a General Shop purchase and sale. Physical-device and frame-pacing coverage remain open.

## Implemented

| Roadmap area | Current checkpoint |
|---|---|
| Project and CI | Godot project, arm64 Android export preset, and Actions workflow that tests, debug-signs, checks the package, and uploads the APK and logs |
| Playable foundation | Three independent save slots, six starting classes, landscape controls with separately tracked joystick and action touches, a camera, collision, and a village HUD |
| Village and economy | Six walkable interiors and their services, free rest, storage and protected gear overflow, integer bronze, deterministic 30-minute stock, buying and selling, crafting, upgrading, dismantling and enchanting |
| Dungeon | Five seeded maze floors with fog, map, five bosses, chests and telegraphed combat. Each floor has its own grace period. A boss stops corruption growth and reinforcement spawns on the current floor. |
| Raid lifecycle | Scroll-based interrupted extraction, optional elixir recovery on stairs, persistent raid marker, process-restart defeat recovery, 30% loss of pending coins and materials, final reward and forced teleport in one save, real-world cooldown, and difficulty unlocks |
| Class and party | Six classes with two skills each, manual attribute allocation, paid class switching, four-companion cap, partial raid-locked party scaling, local threat avoidance and grid pathfinding, healing and rescue, and paid rehire |
| Progression | Eight gear slots, six rarity weights, randomized modifiers, level and class checks, upgrades to +10, several rotating repeatable quest categories and persistent achievements |
| Presentation | Original drawn pixel art, launcher icon, simple animations, synthesized ambience and feedback sounds, audio controls, and post-raid results |

Saves use checksum-validated binary snapshots with a previous revision fallback. Backup recovery protects against common interrupted or damaged writes. The system does not guarantee storage durability through power loss. A new process resolves an active raid by applying defeat against the persisted journal. Because the game is offline, shop and reset times depend on the device clock.

## Verification

- `tools/check.sh` runs Godot headless import, the test suite, and a boot smoke test. The suite passed 605 checks with zero failures. It covers 100 seeds per floor and drives the actual game scene through building services, the five-floor reward and transition loop, extraction, and save-based defeat recovery. Fight outcomes are accelerated in the progression test to exercise the transitions.
- The workspace uses Godot 4.7.2, matching Android templates, OpenJDK 21, and Android Build-Tools 36.1.0 for the local debug APK. CI is configured for Temurin 17. The APK signature and Android manifest are verified independently of Godot.
- Android installation, touchscreen ergonomics, app background and OS force-stop behavior, and frame pacing have not been tested on a device or emulator. No device was attached to the build environment. A graphical desktop smoke test was also unavailable because the shell had no display server.
- The GitHub integration returned 404 for `AllanEduard/dungeon-rpg-android`, and Git could not authenticate to the remote. Commits are local. The automated workflow is configured but has not run on GitHub. Nothing was pushed elsewhere.

## Remaining release work

- Run and observe the GitHub Actions build once the repository grants write access. Smoke-test the resulting APK in airplane mode, including movement plus simultaneous skills, app switching vs process termination, and five-member combat performance.
- Playtest and balance solo and full-party runs across all difficulties. Companion attributes and gear currently use simplified combat projections. Role coordination, path selection around tight corners, and boss patterns need broader playtesting.
- Expand the item and crafting tables so every species material has a distinct use. Current loot credits promptly to the journal, with an overflow chest for protected gear, but does not fully implement ground overflow, backpack slot and stack limits, or persistent gear storage. Complete the inventory comparisons and additional status behaviors.
- Add the remaining presentation and usability work, including more distinct interior layouts and furnishings, directional combat animations, fuller tutorials, and safe-area checks on varied Android devices.

## 0.2.0 mobile interface checkpoint

- Android input now flows from a pressed row or tile through to the shared Godot scroll container. Row and tile controls pass events to their parent and activate on release. The 12-pixel gesture threshold invokes Godot’s native scroll-start cancellation. The modal backdrop catches pointer events outside the panel while gameplay is paused.
- The pack has Equipment, Inventory, and Attributes tabs, item filters and sorting, rarity borders, equipment state, selected-item details and comparison. Displayed attack and defense contributions use the same formulas as combat. Exact-size healing potion selection uses the existing raid potion transaction and cooldown.
- All six service locations have named NPCs, original portraits, dialogue, and tiled actions. Shops, contracts, storage, recipes, gear selection and the pause menu share the same icon tile. Back controls remain fixed while the list moves.
- The original pixel sprite atlas includes six player classes, six companion looks, six village NPCs, nine ordinary species, and five bosses. It includes directional walk, attacks, casts, hit and incapacitated or defeat frames. Already-corrupted enemies are identified visually by an aura. The project has no separate elite spawn mechanic, and the artwork update adds no spawn or progression rules.
- Save schema 1, the slot paths, and the primary Android package ID are preserved. The available keystore signs a new side-by-side Preview under `com.beneathvillage.preview`. Preview saves are independent from the original installation. An in-place update uses the original signing key. CI can use that key through the private debug-keystore secret documented in README.

### 0.2.0 verification

- `tools/check.sh` passed 668 checks with zero failures. The same suite passed against the compiled assets extracted from the signed Preview APK. New checks cover 40-gear and 36-material layouts, scroll bounds and the final tile’s visible hit target, modal world-input isolation, visiting panels without a save write, and merchant, guild, NPC and sprite paths. The original 605 checks remain in the suite.
- Android 7.0 x86-64 software emulator instrumentation received a real Android touchscreen swipe over choice buttons, moved from 0 to 222 and then to the 1065-pixel lower limit, and logged no choice activation during those drags. A subsequent instrumented build exercised the redesigned Equipment and Inventory grids on Android. Equipment reached 907/907 pixels, first and final taps activated once each, and a reverse drag returned to the top. Inventory reached 990/990 pixels with no selection during the drag and its last material tile accepted a tap after layout settled. An emulator update under the same QA signing key loaded an existing schema-1 Warrior slot. The emulator’s software GLES renderer reported shader-link errors. Visual layout was reviewed separately on a desktop OpenGL framebuffer, including the inventory inspector and Alchemist dialogue.
- Both arm64 presets exported locally with version code 2 and version name 0.2.0. The APKs passed signature and 16 KiB alignment checks. The manifests declare Android API 24 minimum and omit Internet and external-storage permissions.
- The original repository history was restored from the `dungeon-rpg-android` bundle at `7bd49d2`. The updates are committed on `ui/mobile-rpg`. GitHub returned 404 for `AllanEduard/dungeon-rpg-android` through the connected account, so the existing Actions job could only be validated locally. The GitHub run and its remote artifact are pending repository access.
- Device-specific performance, Android display cutouts on physical phones, and an in-place upgrade using the original key remain unverified.

## 0.3.0 village and guild checkpoint

- The six village services have distinct exteriors and furnished interiors. The village includes a well, paved square, footpaths, and a ruined stone dungeon entrance. Shared layout data ties collision to the artwork. The village camera follows smoothly and clamps to the scenery. Interiors use fixed framing. The landscape viewport expands with the screen aspect ratio, and the HUD tracks Android safe insets.
- Dungeon chests use closed and opened sprites. A closed chest shows its action in range and awards the same loot through the same raid transaction. The opened sprite is presentation state for the current floor.
- The quest journal has fixed tabs and navigation with a scrollable card area. The original rules determine offer rotation, progress, rewards, claim eligibility, and achievements. The paid attribute reset requires confirmation and uses the existing save transaction for its deduction and point refund.
- The blacksmith shows the grade, tier, enhancement transition, actual chance, owned and required resources, and shortages. For current enhancement `n`, tier `t`, and zero-based rarity rank `r`, the requirement is `ceil((15 + 10n) × (100 + 35(t−1) + 20r) / 100)` bronze and `t + r + floor(n/3)` Slime Gel. The first Common Tier 1 upgrade still costs 15 bronze and 1 gel. A Mythic Tier 2 +1 item costs 59 bronze and 7 gel at 95%. The transaction validates the current quote and inventory before deducting resources. Failure spends the quote and preserves the item's current enhancement.

### 0.3.0 verification

- `tools/check.sh` and the same suite against assets extracted from the signed arm64 Preview APK both passed 906 checks. Coverage includes the existing five-floor loop, all six village services and exits, bounded camera and solid fixtures, chest loot once, guild tab actions, reset cancellation and persistence, and upgrade scaling, failure, shortages, and duplicate-charge protection.
- The arm64 Preview is version code 3 for Android 7.0 and newer. Its signature and 16 KiB alignment passed. It uses the same package ID and signing certificate as 0.2.0 Preview, and its manifest omits Internet and external-storage permissions. Saves from the original `com.beneathvillage.game` package remain in that installation.
- With networking disabled, an Android 7.0 x86-64 emulator installed an instrumented 0.3.0 Preview over a matching signed 0.2.0 Preview and loaded a Warrior save with its wallet and points intact. Android Back canceled the reset at 500 bronze and 2 unspent points. A touchscreen confirmation persisted 300 bronze and 5 unspent points. A touchscreen swipe in Achievements reached the final scroll limit of 272 pixels. The emulator's SwiftShader reported GLES link errors, so visual inspection used the desktop framebuffer.
- The 1200 × 540 desktop OpenGL framebuffer was used to inspect the village, dungeon gate, a shop interior, quest cards, the reset dialog, upgrade inspector, and chest states. Physical-device cutouts, frame pacing, and broader economy playtesting remain open.
- GitHub returned 404 for `AllanEduard/dungeon-rpg-android` through the connected account. The existing workflow could not be dispatched remotely. Its checks and primary APK export ran locally alongside the installable Preview export.


## 0.4.0 economy and character checkpoint

- Rebalanced prices, direct loot, resale, upgrade requirements and several services. Reinforcements still fight and award XP, but permanent coin, gear and material drops come from finite floor loot, bosses and encounters. Old wallets, belongings, shop purchase flags and the 30-minute stock window are preserved.
- Added an eight-slot dungeon hotbar with shared inventory quantities and a save-compatible optional assignment field. The unified character profile uses the existing HUD, gear comparison and attribute rules. It is read-only during a raid and follows the existing modal pause behavior.
- Added up to one seeded optional guarded treasure, cursed altar or supply cache per floor. Encounter rewards and their claim are written together in the raid journal.
- Godot headless import, source and compiled APK payload regression suites, and desktop smoke tests passed. The suite passed 1,011 checks and exercised the modal drag path with injected touchscreen events. The locally produced Playtest APK used the matching 4.7.2 Android runtime and a separate package and signing key. A physical Android device, emulator, prior signing key and authenticated GitHub workflow run were unavailable in this environment.


## 0.5.0 major update

- Nine supply definitions centralize item prices, effects, artwork and shop categories. The Alchemist and gear merchant share the scrollable purchase layout. Bulk transactions use the existing save and stock validation. Prior wallets, possessions, stock windows and eight-slot assignments remain compatible.
- Damage immunity lasts ten active seconds for Superior Healing Potions and eligible on-descent Elixir targets. Return Scrolls and Phoenix Feathers share channel progress with visual feedback. Successful Feather rescue restores full HP. Timed effects are cleared when leaving the dungeon.
- Each floor generates its specified regular population and boss minions. The 95-cell walkable boss arena is 3.8 times the size of an ordinary 25-cell room. Seeded room groups, corridor ambushes, ranged foes and reserved optional encounters share the existing maze, floor and raid lifecycle.
- Enemy AI is proximity-activated with staggered target selection. Companions spread out, maintain range, retreat from telegraphs and regroup. Timed enemy reinforcements and boss summons yield no permanent reward or progression, while optional encounter guards are finite.
- Source and APK-compiled payload passed 1,052 Godot checks. A 120-seed population and reward sweep, desktop render inspection and desktop timing runs were completed. Android installation, physical touch and Android performance remain open. The separately signed ARM64 playtest has its own app package. Ordinary package IDs and the Android Actions workflow remain available in the source.

## 0.6.0 interface overhaul

- The shared Godot Theme, modal shell, choice grids, item inspectors and button states cover the title, play and pause HUDs, profile, pack, village services, quests, contracts, settings, confirmation dialogs and raid results. All art and player data still come from the game.
- Title cards read the established save slots. The profile keeps the eight current equipment slots visible and gives attributes a dedicated tab with a fixed Apply action and a discard confirmation. Inventory and merchant inspectors keep actions visible while either pane scrolls.
- Raw HUD touches distinguish taps from drags and suppress duplicate emulated clicks. Scrollable modals use Godot drag cancellation and block input to the world. Return channeling keeps the HUD active and the shared confirmation reports the interruption rules.
- Raid results show outcome, floor, bosses, enemies, time, coin totals, recorded material counts and party outcomes. The screen renders the already-committed result. Save rules, combat, economy and progression remain on the existing systems.
- The ARM64 Playtest APK retains the 0.5.0 Playtest package and signer and increases the version code to 6. Desktop landscape layout and injected touch tests passed. Native Android install, cutouts, touch behavior and frame pacing still require a device or emulator.
