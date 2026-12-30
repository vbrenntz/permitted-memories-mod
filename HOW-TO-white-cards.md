# How to add a white card

1. Take any square picture of the monster, in color or in black and white. 512x512 is the best size, and 258x258 is the minimum. Pictures that aren't square are cut to their middle.
2. Save it as `_resources/_card_artwork/white/<card id>.png`, for example `00240.png` for Blue-Eyes White Dragon. Only monsters can have a white version.
3. Open the project in Godot once so the image gets imported. Revert the `project.godot` input line if the editor rewrites it.

That's all. The game turns color pictures into black and white manga ink by itself, and draws the card, its name, its level stars, ATK and DEF. Pictures that are already black and white are shown as they are.

From then on, every time a duel drops that card it has a 2% chance to be the white one. A card can have an alternate and a white version at the same time: one drop is never both.

To send it to players without a new exe, open `tools/deck_publisher.html`, press Publish and push to `main`.

The numbers you may want to change are at the top of `_scripts/white_cards.gd`:

- `DROP_CHANCE`: 0.02 is 2%.
- `RAINBOW_STRENGTH`: 0.6 is 60%. 0 is only black and white, 1 is as strong as the alternates.
- `GLITTER_STRENGTH`: 0 turns the glitter off.
- `INK_STRENGTH`: 1 is manga ink, 0 is a plain grey picture.
- `TEST_DUELIST`: write a duelist's name (for example `"shadi"`) and beating them always gives the white card in `TEST_CARD`. Leave it as `""` in the real game.
