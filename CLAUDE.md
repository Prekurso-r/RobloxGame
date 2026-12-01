# Roblox Game — Design Pillars

These are the user's core requirements, distilled from current viral/trending Roblox games.
They are **not ordered by priority** — treat every point as mandatory.

1. **Luck** — the primary gameplay loop must involve luck in some way.
2. **Absurdly large numbers** — values reach sextillion and beyond (needs big-number handling + suffix formatting).
3. **Rapidly incrementing numbers** — luck, currency, roulettes, or all of them visibly tick up fast.
4. **Player-owned plots** — each player has a plot that stores/displays their collected items. The items are the
   main selling point and core of the addictive loop (cf. eggs in "Steal an Egg", seeds in "Throw a Seed!",
   brainrots in "Steal a Brainrot").
5. **Upgradeability** — strength, power, speed, etc.
6. **Roblox studded 3D models** — classic studded aesthetic.
7. **Multiple arenas/biomes** — snow, jungle, outer space, desert, volcanic, etc.
8. **Roulette that luck acts on** — rolls determine which items the player gets.
9. **Money per second per collected item** — every owned item generates passive income.

## Working rules

- **UI preferences** live in the user's Obsidian vault (not accessible yet). Don't invent a UI style; focus on
  gameplay until the user provides those preferences.
- Ideas borrowed from other Roblox games (beyond the list above) must be **proposed to the user first** before
  being added to the design or code.

## Decisions so far

- **Concept: Cast a Critter** — cast at a pond, roulette decides the critter, critters live in tanks on your
  aquarium plot and earn $/s. The user is aware of the overlap with "Fisch" and chose it anyway; we stay distinct
  by having no reeling minigame and making the plot/income loop the core (Fisch has neither).
- **Approved additions:** (1) Rebirth/prestige, (2) Mutations, (4) Index/collection book, (5) Server-wide luck
  events, (9) Plot expansion (buyable tank slots).
- **Not approved yet** (don't add without asking): stealing/raiding, luck potions/gamepasses, offline earnings,
  trading, leaderboards/codes/group rewards.

## Project layout (Rojo)

- `src/shared` → `ReplicatedStorage.Shared`: `Config/*` (all tunables), `Economy` (pure math), `Roller` (luck
  roll), `BigNum` (formatting), `CritterModel`, `StudStyle`, `Remotes`.
- `src/server` → `ServerScriptService.Server`: `init.server.luau` boots `Services/*` (init all, then start all).
  Server is authoritative for every roll, purchase and payout.
- `src/client` → `StarterPlayerScripts.Client`: `Controllers/*` + `UI/PlaceholderUI.luau`. The UI is a
  deliberate placeholder until the Obsidian-vault UI preferences are available; keep its public API when restyling.
- Numbers are plain doubles (good to ~1e308); all display goes through `BigNum`.
- Content: 11 rarities (Common → Secret) and 65 critters (13 per biome). A rarity can have several critters in a
  biome; `Critters.pick(biome, rarity, rng)` chooses one. Every biome must cover every rarity (asserted at load).
- **Rebirth keeps unlocked biomes** (decided when making early rebirths quick: resetting biomes would trap players
  in the first zones). Rebirth cost scales with the deepest unlocked biome and with rebirth count
  (`Economy.rebirthCost`): quick at first, easing to a plateau.
- **Starter Gifts:** the first 3 catches of every new account are scripted Rare/Epic/Legendary on purpose, for
  retention. Always label them as gifts in the UI; never present them as luck. The user asked whether this breaks
  Roblox rules: it shouldn't (no paid rolls), but re-check Roblox's Paid Random Items policy (odds disclosure)
  before adding anything bought with Robux that affects rolls.
- **Tutorial:** ~45s, skippable, `TutorialService` (server) + `TutorialController` / `UI/PlaceholderTutorial` (client).
- **Balancing:** pacing targets are in README ("Balance"). After changing any number in `src/shared/Config/`,
  mirror it in `tools/balance_sim.py` and re-run it.
