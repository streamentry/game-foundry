# Lightweight 1-Minute Playable Web Trials (Zero-WASM, Idea #8)

Self-contained, offline-capable, `< 15 KB` vanilla HTML/JS daily trials designed to let a web searcher play a real 1-minute board immediately without downloading a 30 MB WebAssembly bundle.

## Design & Policy Boundaries
- **Preserves `runlumi.app/games` strict CSP:** `sites/puzzles/` remains static zero-JS HTML per owner decision (`sites/puzzles/src/worker.js`). These trials live separately in `prototypes/web-trials/` until explicitly approved for progressive mounting (for example under an opt-in `/play/` route or sandboxed iframe with its own CSP).
- **Zero external requests:** no CDN scripts, no trackers, no cookies, no third-party fonts.
- **Adults 40+ accessibility:** `>= 48 px` touch targets, `>= 18 px` readable type, high-contrast mode toggle (`>= 7:1`), non-color status cues (icons + text), no timers, undo/reset always visible.
- **Deterministic UTC daily seed + spoiler-free share card:** every visitor gets today's same board and can copy a plain-text result card for WhatsApp/iMessage.

## Trials Included
1. `kakuro.html` — Kakuro Compass 3×3 daily trial (4 verified uniquely-solvable boards)
2. `minesweeper.html` — Minesweeper Table 6×6 no-guess trial (safe first open, Dig/Flag toggle)
3. `nonogram.html` — Nonogram Canvas 5×5 daily trial (5 verified uniquely-determined picture boards)
