# Bastion vs AI — Godot 2D Tower Defense

A complete **Godot 4.3+ (GDScript)** 2D Tower Defense game featuring an **Adaptive Attacker AI** that analyzes your defense layout, exploits weaknesses, manages wave budgets, and dynamically chooses attack paths.

## How to Run
1. Open **Godot Engine 4.3+** (compatible with 4.2–4.4).
2. Click **Import** and select `project.godot`.
3. Press **F5** (or **Play**) to launch.

## Game Features
- **6 Distinct Towers (5 Upgrade Tiers each)**:
  1. **Arrow Tower** (`1`) — Fast single-target physical DPS.
  2. **Cannon Tower** (`2`) — Splash AoE explosive damage (counters Swarms).
  3. **Frost Tower** (`3`) — AoE slow + reveals Stealth units.
  4. **Tesla Tower** (`4`) — Chain lightning + 2.2x Shield damage + high Armor Pierce.
  5. **Sniper Tower** (`5`) — Long-range 100% Armor Pierce + True Sight (anti-Stealth).
  6. **Alchemist Tower** (`6`) — Burn DoT + Armor Shred + Anti-Heal (counters Regenerators & Healers).
- **10 Normal Enemy Types + 3 Bosses (30 Waves Total)**:
  - Normal: *Scout, Raider, Swarm Mite, Ironclad, Aegis Drone, Troll Brute, Shadow Stalker (Stealth), Wind Runner, Juggernaut, Field Medic*.
  - Bosses: **Frostmaw Goliath** (Wave 10), **Obsidian Dreadnought** (Wave 20), **Void Sovereign** (Wave 30).
- **2 Maps**:
  - **Snowy Pass**: Classic single-path map (`1.0x` AI budget).
  - **Whispering Woods**: Dual-path map (`1.5x` AI budget) where the AI evaluates tower coverage on both trails and sends squads down the weaker path.
- **Attacker AI Logic (`scripts/ai/attacker_ai.gd`)**:
  - Scores player defense gaps (AoE, Armor Pierce, Slow, Shield Break, Anti-Heal, True Sight, and per-path DPS).
  - Can **skip a wave** to bank 100% of that wave's budget (+15% tactical reserve) for a surge wave—strictly limited to **at most 1 skip per 10-wave boss cycle** (never skipping boss waves 10, 20, 30).
- **Persistence**: Local JSON saves for Settings (`user://settings.json`), Statistics (`user://stats.json`), and Mid-Session Save/Resume (`user://savegame.json`).

## Controls & Keybinds
| Key / Input | Action |
| :--- | :--- |
| `1` – `6` | Select tower to build (`1` Arrow, `2` Cannon [Hill], `3` Frost, `4` Tesla, `5` Sniper [Hill], `6` Alchemist) |
| `Left Click` | Place tower on grid cell, select existing tower, or set Tier-5 manual AoE target |
| `Right Click` / `Esc` | Cancel placement or manual AoE aiming, deselect tower, or open Pause Menu |
| `Space` | Send next wave immediately (grants early-wave gold bonus) |
| `F11` | Toggle Fullscreen / Windowed mode |
