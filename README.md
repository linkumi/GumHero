# Gum Hero

Character exporter for [CombatGum](https://combatgum.app/rogue). Version 0.5.1-alpha, for Turtle WoW Rogues on English clients.

## Install

Download the Gum Hero ZIP and extract it under `Interface/AddOns`. Check that you have `Interface/AddOns/GumHero/GumHero.toc` and `Interface/AddOns/GumHero/media/gum-logo.tga`. If you used GitHub's source ZIP, rename the extracted `GumHero-main` folder to `GumHero`. Restart the game (a reload does not pick up new image files) and enable Gum Hero.

## Export your character

1. Log in on your Rogue with the gear you want to sim.
2. Type `/gumhero` or click the minimap button. The window shows your CombatGum link, already selected.
3. Press Ctrl+C, paste the link into your browser's address bar and press Enter. The link looks like `https://combatgum.app/rogue#import=GUMCHAR1!...` and opens CombatGum with your Rogue loaded.

The link carries your gear, enchants, weapon coatings (poisons and stones), race and talents. Anyone with the link can read the build. CombatGum lists anything it couldn't match.

- **Refresh character** rebuilds the link after you change gear or talents.
- **Select link** selects the link again for Ctrl+C.

## Commands

- `/gumhero` opens or closes the window. `/gumhero character` opens it.
- `/gumhero minimap` shows the minimap button again after **Hide icon**.
- `/gumhero help` lists the commands.

Right-click the minimap button for a small menu; drag it to move it around the minimap.
