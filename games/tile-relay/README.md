# Tile Relay: Mahjong Connect
Standalone Godot 4.7.2 research playtest of Shisen-Sho / Four Rivers. Match identical numbered tiles through empty orthogonal cells with no more than two turns. A one-cell outer perimeter is legal. All 24 starting boards have eight removable pairs and at least one complete solution; alternate valid sequences are accepted, but some choices lead to dead ends. Hint chooses a move on a complete remaining solution. Undo, restart, daily (UTC, cycles after 24 days), practice, larger text, and copyable original board challenge. Local completed-board history (shown as a 24-mark strip with board names), last practice index, text and Reduce motion preferences, and the in-progress board with its undo history, restored on launch. No ads, timers, network, accounts, or tracking. Numbered tile art is a prototype, not a traditional mahjong face set. No native build or store submission.

Run:
```sh
python3 games/tile-relay/tests/check_content.py
GODOT=godot bash tools/run_game_tests.sh games/tile-relay
```
Open project.godot and press F5. Export later must include content/boards.json. See [design](DESIGN.md), [store draft](STORE.md) and [research](../../docs/research/tile-relay-opportunity-2026-12-03.md). Device layouts, clipboard, readability, professional artwork and player demand unverified.
