# Game Foundry skill index

Agent skills to load when you **create, edit or upgrade a game**. Required by [AGENTS.md](../../AGENTS.md#skills-for-game-work-great-or-nothing).

**Quality bar: great or nothing.** Every screen, sound, word and motion a player meets should feel joyful and deliberate. A detail that is merely "fine" is a defect to fix, not a compromise to ship. Load the right skill *before* designing or coding, apply it, then prove the result with real captures and the repo gates (contrast, 16 px text floor, safe area, UI sweep). Skills raise the craft; they never replace player evidence, the 40+ audience rules, or the store, rights and privacy gates.

Last reviewed 2026-12-09. Star counts and descriptions are as read on that date.

## 1. Use first: installed in this workspace

These are loaded today through the `gamedev` plugin (source: [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills), ~14K stars, 79 skills checked on real engines). Call them with the Skill tool.

| When you are… | Load |
| --- | --- |
| Unsure which skill applies | `gamedev:router` |
| Defining art direction, icons, sprites, textures, AI-generated art, licence records | `gamedev:create-game-assets` ([SKILL.md](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/main/skills/disciplines/create-game-assets/SKILL.md)) |
| Making a mechanic feel satisfying (tweens, squash, hit-stop, feedback) | `gamedev:game-feel` |
| Laying out HUDs, menus, safe areas, accessibility minimums | `gamedev:game-ui-ux` + `gamedev:godot-ui-control` |
| Sound and music direction | `gamedev:audio-design` + `gamedev:godot-audio` |
| Grid/logic puzzles, unique solutions, undo, solver-checked levels | `gamedev:puzzle` |
| Card and board games | `gamedev:card-game` |
| Animation and Tweens in Godot | `gamedev:godot-animation` |
| Headless GDScript tests | `gamedev:godot-gdscript-headless-testing` |
| Shaders, atmosphere, texture | `gamedev:godot-shaders`, `gamedev:shader-programming` |
| Save data | `gamedev:save-systems` |
| Mobile export | `gamedev:godot-export` |
| Mosselora (Unity) | `gamedev:unity-*` skills |

## 2. Reference skills (read, adapt, do not install blindly)

Read these for method and checklists. Do not run their scripts or hooks, or add them as dependencies, without auditing them first (AGENTS.md: no unaudited third-party code).

### Game art and visual design

| Source | What it gives us | Notes |
| --- | --- | --- |
| [Game Art Principles (davila7)](https://www.getclaudeskills.com/skills/game-art-principles-davila7) | Art-style decision tree, style comparison matrix, 2D/3D asset pipeline, palette guidance, the 12 animation principles applied to games, resolution rules, naming, anti-patterns | From davila7/claude-code-templates (MIT). Same skill also listed at [skillsclaude.org/game-art-2](https://skillsclaude.org/skills/game-art-2). |
| [Game Art (umairinayat)](https://www.skillsdirectory.com/skills/umairinayat-game-art) | Near-identical outline to the davila7 skill (style, pipelines, colour, animation, naming) | From umairinayat/Specter-AI. Use one of the two, not both. |
| [Game Art & Visual Design (mcpmarket)](https://mcpmarket.com/tools/skills/game-art-visual-design) | Game-art visual design skill | Page returned HTTP 429 on 2026-12-09; contents not yet verified. Read before relying on it. |
| [awesomeskill.ai: game-art tag](https://awesomeskill.ai/tag/game-art) | Directory of ~7 art skills (Scenario identity library, Blender UV baking, SpriteCook sprites, asset review pairs) | Mostly tool-specific (Scenario, Blender, SpriteCook); useful only if we adopt that tool. |

### Game design and studio workflow

| Source | What it gives us | Notes |
| --- | --- | --- |
| [Claude-Code-Game-Studios: design-system skill](https://github.com/Donchitos/Claude-Code-Game-Studios/blob/main/.claude/skills/design-system/SKILL.md) | Section-by-section GDD authoring for one system, with dependency cross-checks and review lenses | Repo: 49 agents, 75 workflow skills (~43K stars). Borrow the GDD discipline and review lenses; our per-game `DESIGN.md` stays the source of truth. |
| [Atlas-Agent-Teams: game-dev team](https://github.com/MonumentalSystems/Atlas-Agent-Teams#game-dev) | Six-role team (explorer, engine, gameplay, level designer, asset pipeline, QA/playtest) with Feature/Mechanic/Bugfix/Optimization workflows | Useful role split; our roles are in AGENTS.md (Scout, Producer, Builder, Reviewer, Publisher). |
| [Andrew1326/dominations](https://github.com/Andrew1326/dominations) | Example `.claude/` setup: architect, dev, reviewer, strategist agents and plan/review/reflect commands | The game itself is an imitation of an existing title. Study only the agent setup; never its game design (AGENTS.md: no clones). |

### Broader catalogues

| Source | What it gives us | Notes |
| --- | --- | --- |
| [Jeffallan/claude-skills](https://github.com/Jeffallan/claude-skills) | 72 full-stack skills (API, architecture, testing, etc.) | General engineering, not game-specific. |
| [majiayu000/claude-skill-registry](https://github.com/majiayu000/claude-skill-registry) | Searchable catalogue of Claude Code skills with source links; ~65 game-related SKILL.md files | Use to discover a skill for a gap; vet each one before use. |

## 3. How to apply a skill

1. Name the skill(s) you loaded in the PR or run log, and what they changed.
2. Apply it against the game's own `DESIGN.md` identity: skills give craft, not a house style. Two titles must never share both palette and type pairing.
3. Verify with evidence: `tools/qa_shot.gd` captures at 414×896 and 375×667, the vendored gates, and headless tests. Look at every capture.
4. If a detail still feels ordinary, keep going or cut it. Do not ship it.

## Adding a skill here

Add a row with source URL, what it gives us, and an honest note (licence, overlap, unverified). Mark anything not read as unverified.
