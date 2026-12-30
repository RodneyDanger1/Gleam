# Gleam — Sunfire Sanctum (v4.0)

**Gleam** is an original, high-craft 3D crystal puzzle and ancient-ruins expedition game built with **Flutter**, custom **GLSL Fragment Shaders**, and a zero-asset native **Kotlin Procedural PCM Audio Synthesizer**.

---

## Highlights & Core Systems

### 1. Tactile 8×8 Crystal Match Engine
- **7 Accessible Crystal Archetypes**: Distinct hues and geometric silhouettes (Ruby, Topaz, Citrine, Emerald, Sapphire, Amethyst, Diamond) with optional colorblind rune overlays.
- **5 Craftable Special Power Gems**:
  - **Power-Blaster** (`4-in-a-Row`): `3×3` explosive detonation.
  - **Prism Seeker** (`2×2 Square`): Autonomous winged crystal scarab that homes in on high-priority stage objectives, bosses, obstacles, or chain targets (`Seeker + Special` delivers remote strikes; `Seeker + Seeker` launches a 3-target swarm).
  - **Cross-Nova** (`L / T 5-Match`): Full horizontal row + vertical column laser cross.
  - **Prismatic Orb** (`5-Straight`): Chromatic lightning wipe against any swapped color, or mass special conversion when combined with another power crystal.
  - **Super-Nova** (`6+ Straight`): Triple-row + triple-column cataclysmic beam sweep.
- **Prismatic Resonance Collar & Overdrive**: Every match charges the golden perimeter collar (`0 → 100`). Reaching `100%` ignites **Prismatic Overdrive** (`2×` score surge + automatic wave-0 chromatic lightning strike).
- **Dual-Input Ergonomics**: Simultaneous two-tap and directional swipe (`25%` cell threshold) with input buffering, hit-stop flash frames, gravity bounce physics, and adaptive hint shimmer.

### 2. Seven Distinct Modes + 45-Stage Winding Campaign
- **Campaign Expedition**: 45 handcrafted stages across 3 chapters (*Sunlit Ruins*, *Sunken Observatory*, *Astral Sanctum*) along an S-curve constellation world map, featuring dynamic `4–6` color boards, **Ruin Guardian Boss Idols** (HP bars + 3-move hazard cycles), **Spreading Jungle Moss**, **Chromatic Runic Seals**, **Crystal Chains**, **Mirror Nodes**, **Magma Cores**, and physical **Row-7 Relic Chutes**.
- **Classic Progressive**, **60s Blitz Speed** (concurrent mid-cascade input + blazing `2×–10×` speed border), **Endless Zen** (auto-reshuffle + optional binaural breathing ambiance), **90s Excavation Mining**, **Ice-Column Defense** (with 2-hit Frost Shells), and **Crystal Poker Card-Match** (early 3/4-card banking + cursed-rank purification).

### 3. Ancient Ruins 28-Tile Expedition & Meta Loop
- **28-Tile Perimeter Board**: Roll twin dice (`1×` to `20×` High-Roller multipliers) around a 2.5D courtyard with GLSL water shaders, 5-tier upgradable biome landmarks, Sky-Gate shortcut portals, **Temple Vault Heist**, **Cursed Crypt** push-your-luck chests, and **12-Card Oracle Deck** draws.
- **81-Card Holographic Relic Album**: 9 sets × 9 unique heraldic vector cards with live animated `holo_foil.frag` shader overlays and Star Vault trade-ins.
- **Pegged Crystal Plinko & 6-Axis Sanctuary Atelier**: Physics-simulated pegged Plinko drop board and live 3×3 cosmetic preview stage across Gems, Board Frames, Pawns, Dice, VFX, and Identity.
- **Social Raids, Living Flash Tournaments & Save Backup**: Friend code raids, Revenge Strikes, Co-Op Partner Monument, Squad Guild Vault, and portable JSON save export/import.

### 4. Custom Graphics & Procedural Audio Architecture
- **Custom GLSL Shaders (`shaders/`)**: `gem_glint.frag`, `holo_foil.frag`, `shockwave_refract.frag`, `water.frag`, and `gradient_border.frag`.
- **Native Kotlin Procedural Audio (`ProceduralAudioEngine.kt`)**: Thread-safe real-time 44.1 kHz stereo PCM synthesizer with harmonic rising-pitch cascades, wavetable crystal chimes, tactile foley, and adaptive multi-theme ambient music beds—plus Web Audio API synthesis on browser builds.

---

## Project Structure

```text
lib/
├── data/          # Persistence repositories, Google Play Billing/Games bridges, Audio & Social services
├── domain/        # Pure deterministic match-3 engine, campaign blueprints, poker evaluator & meta models
└── ui/            # CustomPainters (board, gems, VFX, backdrop), GLSL material chrome & screens/modals
shaders/           # Flutter FragmentProgram GLSL shaders
assets/            # Defringed 3D crystal/icon sprites, biome landmarks, backdrops & OFL fonts
android/           # Native Kotlin MainActivity, ProceduralAudioEngine & Play Services channel bridges
tool/              # Asset slicing, defringing & audit utilities
test/              # Tier 1–12 unit, property, fuzz, widget & zero-overflow E2E test suites
```

---

## Build & Test Commands

```bash
# Fetch packages
flutter pub get

# Static analysis
flutter analyze

# Run full automated test suite
flutter test

# Android release lint & signed APK build
./android/gradlew -p android :app:lintRelease
flutter build apk --release
```

---

## Credits & Licenses
- **Fonts**: *Fredoka*, *Lilita One*, and *Cinzel* under the SIL Open Font License 1.1 (`LICENSES/OFL_LICENSE.txt`).
- **CC0 Props & Dice Primitives**: Adapted from Kenney Game Assets (CC0 1.0 Public Domain).
