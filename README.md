# Beneath the Village

Beneath the Village is an offline, landscape dungeon RPG built in Godot 4.7.2 and GDScript for Android. This is a development build. See [implementation status](docs/IMPLEMENTATION_STATUS.md) for coverage and open release gates.

## Install the Android test build

The APK targets arm64 devices running Android 7.0 (API 24) or newer. Download the APK, open it on the phone, and allow installation from that source if Android prompts. If downloading from GitHub Actions, extract the APK from the `beneath-the-village-android` artifact ZIP first. The game saves locally and works without a game account or network connection.

**0.3.0 Preview** updates **0.2.0 Preview** in place under package ID `com.beneathvillage.preview` and keeps its save slots. Open the new APK directly and choose **Update**. The original `com.beneathvillage.game` installation uses a separate package and signing key. Keep it installed to retain its saves.

**0.9.4 Playtest** uses the same `com.beneathvillage.majorplaytest` package and signing key as **0.9.2 Playtest**. Keep 0.9.2 installed and open the new APK to install it as an update. Each Android package maintains its own save directory.

The project continues to load schema-1 saves. Use the export preset that matches the installed package and sign it with that package’s previous key. The `Android Playtest`, `Android Preview`, and `Android` presets target `com.beneathvillage.majorplaytest`, `com.beneathvillage.preview`, and `com.beneathvillage.game`, respectively. CI can reuse a debug keystore through the private `ANDROID_DEBUG_KEYSTORE_BASE64` repository secret. Without that secret it generates a temporary key.

## Play

- Select one of three slots and create an adventurer. Use the joystick to move. Contextual controls appear by village doors, service counters, the dungeon entrance, and lootable chests.
- Attack, dodge, use class skills, and watch enemy telegraphs. **Map** shows explored corridors. The party commands and return scroll are in **Pause**.
- Tap the portrait and health panel to open **Character profile**. Tap a gear slot to see compatible pieces and compare them. Equip and allocate points in the village. Open the visible **Attributes** tab to preview and apply pending points.
- Open **Adventurer’s pack → Inventory** to assign consumables to the eight-slot dungeon hotbar. Use **Manage hotbar** to clear a slot. A return scroll asks for confirmation before starting its channel. The blacksmith handles upgrades and the general shop buys equipment and materials.
- Merchants list full unit prices and stock. Select a supply to see its effect and buy more than one with **−**, **+**, and **Max**. Craft an early Return Scroll at the Alchemist with four Goblin Ears.
- Superior Healing Potions heal fully and grant a ten-second ward, even at full health. With auto-recovery enabled, an Elixir of Recovery heals and wards the living party when you descend. A successful Phoenix Feather channel restores a downed companion to full health.
- Floors contain roaming groups, corridor ambushes, and larger boss arenas. A floor may also contain a guarded chest, cursed altar, or supply cache. Cursed altars ask before spawning guardians.
- Visit the guild to browse Available, Active, and Achievement cards. The paid attribute reset shows its cost and points to be refunded before confirmation.
- Each floor has a boss and a 15-minute grace period before corruption increases combat difficulty. Open the next floor from the stairs after defeating the boss. Moving or taking damage interrupts a return or rescue channel.
- Desktop controls are WASD or arrow keys, E to interact, Space to attack, Q and R for class skills, Shift to dodge, C for Guardian block, F for potion, M for map, and Escape to pause.

## Build and test

Use Godot **4.7.2 stable** with the matching Android export templates. Set up a compatible JDK (CI uses Temurin 17), Android platform-tools, Build-Tools **36.1.0**, and Android SDK platform 36. Configure the JDK, Android SDK, and a debug keystore in the Godot editor's Android export settings. Put the Godot executable on PATH as `godot`.

```sh
tools/check.sh
godot --headless --path . --export-debug Android build/beneath-the-village.apk
godot --headless --path . --export-debug "Android Preview" build/beneath-the-village-preview.apk
godot --headless --path . --export-debug "Android Playtest" build/beneath-the-village-playtest.apk
```

The GitHub workflow runs on pushes, pull requests, and manual dispatch. It imports and tests the project, exports the debug build, checks the Android signature and package metadata, and uploads the APK and logs. APK export uses the prebuilt Android template and skips a custom Gradle project. The game package ID is `com.beneathvillage.game`.

See [asset credits](LICENSES.md) and the four original specifications in [docs](docs).
