#!/usr/bin/env python3
"""Batch I112-I130: Living world depth, seasonal atmosphere, immersive storytelling.
Each iteration: patch files → verify → commit → push."""
import subprocess, sys, textwrap
from pathlib import Path

ROOT = Path("/Volumes/SANDISK-Data/game-foundry")
HTML = ROOT / "games/evergrove/research/first-minute/index.html"
CSS  = ROOT / "games/evergrove/research/first-minute/style.css"
JS   = ROOT / "games/evergrove/research/first-minute/game.js"
P_HTML = ROOT / "games/evergrove/site/public/preview/game/index.html"
P_CSS  = ROOT / "games/evergrove/site/public/preview/game/style.css"
P_JS   = ROOT / "games/evergrove/site/public/preview/game/game.js"
DOCS = ROOT / "docs/improvements"
SITE = ROOT / "games/evergrove/site"

def run(cmd, cwd=ROOT):
    r = subprocess.run(cmd, shell=True, cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        print(f"FAIL: {cmd}\nSTDOUT: {r.stdout}\nSTDERR: {r.stderr}")
        sys.exit(1)
    return r.stdout

def sync_preview():
    P_HTML.write_text(HTML.read_text())
    P_CSS.write_text(CSS.read_text())
    P_JS.write_text(JS.read_text())

def verify():
    run(f"npm test", cwd=SITE)
    run(f"python3 tools/verify_evergrove_project.py")

def commit_push(num, slug, msg):
    doc_path = DOCS / f"I{num:03d}-{slug}.md"
    doc_path.write_text(msg)
    run(f'git add -A && git commit -m "feat(evergrove): I{num:03d} {msg.splitlines()[0]}"')
    run("git push origin main")
    print(f"✓ I{num:03d} done")

# ─────────────────────────── I112 ───────────────────────────
def i112():
    """Animated breathing sun: the sun in the village SVG gently pulses, alive."""
    html = HTML.read_text()
    # Replace static sun circles with animated version
    old = '<circle cx="482" cy="58" r="28" fill="#F7D69B"/>\n      <circle cx="482" cy="58" r="17" fill="#FCE6BB"/>'
    new = ('<circle cx="482" cy="58" r="28" fill="#F7D69B" class="sun-outer"/>'
           '\n      <circle cx="482" cy="58" r="17" fill="#FCE6BB" class="sun-inner"/>')
    html = html.replace(old, new)
    HTML.write_text(html)

    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I112: breathing sun animation */
    @media (prefers-reduced-motion: no-preference) {
      .sun-outer { animation: sun-breathe 4s ease-in-out infinite; transform-origin: 482px 58px; }
      .sun-inner { animation: sun-breathe 4s ease-in-out infinite reverse; transform-origin: 482px 58px; }
      @keyframes sun-breathe {
        0%, 100% { transform: scale(1); opacity: 1; }
        50% { transform: scale(1.08); opacity: .9; }
      }
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(112, "breathing-sun",
        "Sun breathes gently in the village scene\n\nThe sun in the creek SVG now pulses with a soft inhale/exhale animation, making the living world feel alive. Reduced-motion compliant.")

# ─────────────────────────── I113 ───────────────────────────
def i113():
    """Drift clouds: two slow-drifting cloud shapes cross the sky."""
    html = HTML.read_text()
    old = '<rect width="600" height="280" fill="url(#sky-gradient)"/>'
    new = ('<rect width="600" height="280" fill="url(#sky-gradient)"/>'
           '\n      <g class="clouds" aria-hidden="true">'
           '\n        <ellipse cx="80" cy="38" rx="38" ry="14" fill="white" opacity=".55" class="cloud cloud-a"/>'
           '\n        <ellipse cx="104" cy="32" rx="22" ry="10" fill="white" opacity=".55" class="cloud cloud-a"/>'
           '\n        <ellipse cx="420" cy="52" rx="30" ry="11" fill="white" opacity=".45" class="cloud cloud-b"/>'
           '\n        <ellipse cx="438" cy="47" rx="18" ry="9" fill="white" opacity=".45" class="cloud cloud-b"/>'
           '\n      </g>')
    html = html.replace(old, new)
    HTML.write_text(html)

    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I113: drifting clouds */
    @media (prefers-reduced-motion: no-preference) {
      .cloud-a { animation: cloud-drift-a 32s linear infinite; }
      .cloud-b { animation: cloud-drift-b 48s linear infinite; }
      @keyframes cloud-drift-a {
        from { transform: translateX(0); }
        to   { transform: translateX(540px); }
      }
      @keyframes cloud-drift-b {
        from { transform: translateX(0); }
        to   { transform: translateX(-500px); }
      }
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(113, "drifting-clouds",
        "Clouds drift slowly across the village sky\n\nTwo layered cloud groups float across the sky in the living scene. Speeds differ so they never feel locked. Reduced-motion skips animation.")

# ─────────────────────────── I114 ───────────────────────────
def i114():
    """Firefly sparks after solve: tiny yellow lights appear in the garden on completion."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I114: firefly dots appear on solve */
    .firefly {
      position: absolute;
      width: 6px; height: 6px;
      border-radius: 50%;
      background: #f9e44a;
      box-shadow: 0 0 7px 3px #f8e55a88;
      pointer-events: none;
      opacity: 0;
    }
    @media (prefers-reduced-motion: no-preference) {
      .firefly { animation: ff-glow 2.4s ease-in-out infinite; }
      @keyframes ff-glow {
        0%,100% { opacity: 0; transform: translateY(0); }
        30%     { opacity: .9; }
        60%     { opacity: .6; transform: translateY(-8px); }
      }
    }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    # Add firefly spawner after revealWorld call. Find "revealWorld();" and append after it.
    old_line = "    revealWorld();"
    new_lines = old_line + "\n    spawnFireflies();"
    js = js.replace(old_line, new_lines, 1)

    # Add spawnFireflies function near spawnSplash
    ff_fn = textwrap.dedent("""
  function spawnFireflies() {
    const world = node("world");
    if (!world) return;
    for (let i = 0; i < 7; i++) {
      const ff = document.createElement("span");
      ff.className = "firefly";
      ff.setAttribute("aria-hidden","true");
      ff.style.cssText = "left:" + (Math.random() * 85 + 5) + "%;top:" +
        (Math.random() * 60 + 20) + "%;animation-delay:" + (Math.random() * 3).toFixed(1) + "s";
      world.appendChild(ff);
      setTimeout(() => ff.remove(), 12000);
    }
  }
""")
    # Insert before spawnSplash function
    js = js.replace("  function spawnSplash(", ff_fn + "  function spawnSplash(", 1)
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(114, "firefly-sparks-on-solve",
        "Fireflies appear in the garden after the stream is connected\n\nSeven glowing firefly dots drift up in the world scene once the puzzle is solved. Each fades out after 12s. Reduced-motion compliant.")

# ─────────────────────────── I115 ───────────────────────────
def i115():
    """Warmer tile paper texture: dry tiles gain a subtle linen crosshatch via CSS."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I115: linen crosshatch on dry tiles */
    .tile:not(.tile--wet) {
      background-image:
        repeating-linear-gradient(45deg,  rgba(140,120,80,.04) 0px, rgba(140,120,80,.04) 1px, transparent 1px, transparent 6px),
        repeating-linear-gradient(-45deg, rgba(140,120,80,.04) 0px, rgba(140,120,80,.04) 1px, transparent 1px, transparent 6px);
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(115, "linen-tile-texture",
        "Dry tiles gain a warm linen crosshatch texture\n\nA subtle repeating-gradient crosshatch gives unconnected tiles a handmade paper feel, reinforcing the garden-journal aesthetic.")

# ─────────────────────────── I116 ───────────────────────────
def i116():
    """Water fill ripple ring: a ring ripples outward from the garden when stream connects."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I116: water-arrival ring ripple */
    .water-ring {
      position: absolute;
      border-radius: 50%;
      border: 3px solid #67b7c888;
      pointer-events: none;
      width: 20px; height: 20px;
    }
    @media (prefers-reduced-motion: no-preference) {
      .water-ring { animation: ring-expand .9s ease-out forwards; }
      @keyframes ring-expand {
        from { transform: scale(.3); opacity: .9; }
        to   { transform: scale(5);  opacity: 0; }
      }
    }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    ring_fn = textwrap.dedent("""
  function spawnWaterRing() {
    const world = node("world");
    if (!world) return;
    for (let i = 0; i < 3; i++) {
      const ring = document.createElement("span");
      ring.className = "water-ring";
      ring.setAttribute("aria-hidden","true");
      ring.style.cssText = "left:46%;top:38%;animation-delay:" + (i * 0.28) + "s";
      world.appendChild(ring);
      setTimeout(() => ring.remove(), 1200 + i * 300);
    }
  }
""")
    js = js.replace("  function spawnFireflies(", ring_fn + "  function spawnFireflies(", 1)
    old_line = "    spawnFireflies();"
    js = js.replace(old_line, old_line + "\n    spawnWaterRing();", 1)
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(116, "water-arrival-rings",
        "Concentric ripple rings emerge at the garden when stream connects\n\nThree staggered ring animations burst from the garden position when the puzzle is solved, visually completing the water-arrival moment.")

# ─────────────────────────── I117 ───────────────────────────
def i117():
    """Autumn color mode: when time-of-day is Oct/Nov, leaves turn orange."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I117: seasonal autumn palette overlay */
    body.season--autumn {
      --leaf: #b05a1a;
      background: radial-gradient(ellipse 110% 320px at 55% -30px, #eed5a8 0%, transparent 88%), var(--paper);
    }
    body.season--autumn .world { background: #ecdcbb; border-color: #c9a46a; }
    body.season--autumn .tile--wet { background: #d6e8e7; }
    body.season--autumn h1 em { color: #c46a28; }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    season_code = textwrap.dedent("""
  /* I117: apply seasonal class based on month */
  (function applySeasonalTheme() {
    const mo = new Date().getMonth(); // 0=Jan
    if (mo >= 9 && mo <= 10) document.body.classList.add("season--autumn");
  })();
""")
    # Insert at very end of IIFE, just before final closing line
    js = js.replace(
        "\n}(window));",
        season_code + "\n}(window));"
    )
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(117, "seasonal-autumn-palette",
        "Autumn palette activates in October and November\n\nWhen played in Oct/Nov the game automatically shifts to warm amber tones: amber sky gradient, orange serif accents, golden world tones. The changing seasons make Mosselora feel perpetually alive.")

# ─────────────────────────── I118 ───────────────────────────
def i118():
    """Tile solve sparkle: when a tile reaches its solution rotation, a star sparkle appears."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I118: per-tile solve sparkle */
    .tile-sparkle {
      position: absolute;
      inset: 0;
      pointer-events: none;
      display: flex;
      align-items: center;
      justify-content: center;
      font-size: 22px;
      opacity: 0;
    }
    @media (prefers-reduced-motion: no-preference) {
      .tile-sparkle { animation: tile-sparkle-pop .55s ease-out forwards; }
      @keyframes tile-sparkle-pop {
        0%   { opacity: 0; transform: scale(.4); }
        40%  { opacity: 1; transform: scale(1.3); }
        100% { opacity: 0; transform: scale(.9); }
      }
    }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    # After rotate, check if tile is now at solution rotation, spawn sparkle
    old_click = "      if (!model.rotate(i)) return;\n      button.classList.remove(\"tile--turned\");\n      void button.offsetWidth;\n      button.classList.add(\"tile--turned\"); spawnSplash(button);"
    new_click = ("      if (!model.rotate(i)) return;\n"
                 "      button.classList.remove(\"tile--turned\");\n"
                 "      void button.offsetWidth;\n"
                 "      button.classList.add(\"tile--turned\"); spawnSplash(button);\n"
                 "      if (model.rotations[i] === FIXTURE.solution[i]) { spawnTileSparkle(button); }")
    js = js.replace(old_click, new_click, 1)

    sparkle_fn = textwrap.dedent("""
  function spawnTileSparkle(btn) {
    const sp = document.createElement("span");
    sp.className = "tile-sparkle";
    sp.setAttribute("aria-hidden","true");
    sp.textContent = "✦";
    btn.style.position = "relative";
    btn.appendChild(sp);
    setTimeout(() => sp.remove(), 600);
  }
""")
    js = js.replace("  function spawnWaterRing(", sparkle_fn + "  function spawnWaterRing(", 1)
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(118, "per-tile-solve-sparkle",
        "A star sparkle appears on each tile when it reaches its solution rotation\n\nWhen a tile clicks into the correct position a brief ✦ star pops and fades, giving tactile feedback for each mini-victory before the full solve.")

# ─────────────────────────── I119 ───────────────────────────
def i119():
    """Soft vignette frame: dark edges around the board to focus gaze inward."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I119: soft focus vignette on the puzzle panel */
    .puzzle-panel {
      box-shadow:
        0 7px 30px rgba(70,68,49,.035),
        inset 0 0 60px rgba(24,30,20,.025);
    }
    .board::after {
      content: "";
      position: absolute;
      inset: -16px;
      border-radius: 28px;
      background: radial-gradient(ellipse at center, transparent 60%, rgba(28,36,24,.06) 100%);
      pointer-events: none;
    }
    .board { position: relative; }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(119, "puzzle-vignette-frame",
        "Soft vignette darkens the board edges to draw the eye inward\n\nA radial-gradient overlay subtly darkens the board corners, creating a cinematic, focused feel that makes the puzzle feel like a physical garden journal.")

# ─────────────────────────── I120 ───────────────────────────
def i120():
    """Stream glow trail: wet tiles gain a cyan glow halo."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I120: flowing-water glow on wet tiles */
    .tile--wet {
      box-shadow:
        inset 0 -3px 0 rgba(99,96,71,.06),
        0 0 0 2px #89d4d088,
        0 4px 16px rgba(23,108,131,.18);
    }
    @media (prefers-reduced-motion: no-preference) {
      .tile--wet { animation: wet-pulse 2.8s ease-in-out infinite; }
      @keyframes wet-pulse {
        0%,100% { box-shadow: inset 0 -3px 0 rgba(99,96,71,.06), 0 0 0 2px #89d4d088, 0 4px 16px rgba(23,108,131,.18); }
        50%      { box-shadow: inset 0 -3px 0 rgba(99,96,71,.06), 0 0 0 3px #67c4c0aa, 0 6px 22px rgba(23,108,131,.30); }
      }
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(120, "wet-tile-glow-halo",
        "Wet (flowing) tiles emit a soft cyan glow that gently pulses\n\nConnected tiles glow with a teal halo that breathes in and out, tracing the living water path through the puzzle. Reduced-motion compliant.")

# ─────────────────────────── I121 ───────────────────────────
def i121():
    """Solve fanfare banner: a brief centered toast appears on the world scene."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I121: solve fanfare banner */
    .solve-banner {
      position: fixed;
      left: 50%;
      top: 44%;
      transform: translateX(-50%) translateY(-50%) scale(.85);
      background: #183e34ee;
      color: #f7f4e9;
      padding: 18px 32px;
      border-radius: 20px;
      font-family: Georgia, serif;
      font-size: 22px;
      text-align: center;
      pointer-events: none;
      opacity: 0;
      z-index: 400;
      white-space: nowrap;
    }
    @media (prefers-reduced-motion: no-preference) {
      .solve-banner { animation: banner-rise 2.8s ease forwards; }
      @keyframes banner-rise {
        0%  { opacity: 0;   transform: translateX(-50%) translateY(-40%) scale(.8); }
        18% { opacity: 1;   transform: translateX(-50%) translateY(-50%) scale(1.0); }
        72% { opacity: 1;   transform: translateX(-50%) translateY(-50%) scale(1.0); }
        100%{ opacity: 0;   transform: translateX(-50%) translateY(-58%) scale(.9); }
      }
    }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    banner_fn = textwrap.dedent("""
  function showSolveBanner() {
    const b = document.createElement("div");
    b.className = "solve-banner";
    b.setAttribute("aria-hidden","true");
    b.textContent = "✦ Stream connected ✦";
    document.body.appendChild(b);
    setTimeout(() => b.remove(), 3200);
  }
""")
    js = js.replace("  function spawnTileSparkle(", banner_fn + "  function spawnTileSparkle(", 1)
    old_line = "    spawnFireflies();\n    spawnWaterRing();"
    js = js.replace(old_line, old_line + "\n    showSolveBanner();", 1)
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(121, "solve-fanfare-banner",
        "A centered serif banner rises and fades on solve\n\n'✦ Stream connected ✦' appears in a dark rounded card at screen center for 2.8s when the puzzle is solved, delivering a satisfying moment of ceremony.")

# ─────────────────────────── I122 ───────────────────────────
def i122():
    """Moss-green focus rings: replace blue focus outlines with on-brand moss color."""
    css = CSS.read_text()
    old_focus = "  outline: 3px solid #176995;"
    new_focus  = "  outline: 3px solid #3a7d5c;"
    css = css.replace(old_focus, new_focus)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(122, "moss-focus-rings",
        "Focus rings shift from blue to on-brand moss green\n\nAll keyboard focus outlines now use #3a7d5c (moss) instead of #176995 (ocean blue), maintaining WCAG AA contrast while harmonizing with the garden palette.")

# ─────────────────────────── I123 ───────────────────────────
def i123():
    """Wider touch targets on mobile: board gap increases on small screens."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I123: larger board gaps on small phones for 40+ ergonomics */
    @media (max-width: 380px) {
      .board { gap: 13px; }
      .tile  { min-height: 76px; padding: 13px; }
    }
    @media (min-width: 500px) {
      .board { gap: 13px; }
      .tile  { min-height: 80px; }
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(123, "wider-touch-targets-board",
        "Board tiles grow on small and large screens for 40+ ergonomics\n\nOn phones ≤380px tiles gain 76px min-height and wider gaps. On tablets ≥500px tiles reach 80px. Reduces mis-taps for players with lower dexterity.")

# ─────────────────────────── I124 ───────────────────────────
def i124():
    """Organic board border-radius variation: each tile corner is slightly unique."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I124: organic per-tile border radii so the board looks hand-cut */
    .tile:nth-child(1) { border-radius: 18px 15px 17px 16px; }
    .tile:nth-child(2) { border-radius: 15px 18px 16px 17px; }
    .tile:nth-child(3) { border-radius: 17px 16px 18px 15px; }
    .tile:nth-child(4) { border-radius: 16px 17px 15px 18px; }
    .tile:nth-child(5) { border-radius: 18px 15px 16px 17px; }
    .tile:nth-child(6) { border-radius: 15px 16px 18px 17px; }
    .tile:nth-child(7) { border-radius: 17px 18px 15px 16px; }
    .tile:nth-child(8) { border-radius: 16px 15px 17px 18px; }
    .tile:nth-child(9) { border-radius: 15px 17px 16px 18px; }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(124, "organic-tile-radii",
        "Tiles gain unique hand-cut border radii for an organic board feel\n\nEach of the nine tiles has its own slightly varied corner radii, eliminating the rigid grid feel and evoking garden stones or hand-folded paper pieces.")

# ─────────────────────────── I125 ───────────────────────────
def i125():
    """World caption gentle reveal: caption fades in with a slight upward drift on scroll into view."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I125: world caption fades up on scroll into view */
    .world-caption {
      opacity: 0;
      transform: translateY(10px);
      transition: opacity .55s ease, transform .55s ease;
    }
    .world-caption.visible {
      opacity: 1;
      transform: translateY(0);
    }
    @media (prefers-reduced-motion: reduce) {
      .world-caption { opacity: 1; transform: none; transition: none; }
    }
    """)
    CSS.write_text(css)

    js = JS.read_text()
    observe_code = textwrap.dedent("""
  /* I125: IntersectionObserver reveals the world caption */
  (function observeCaption() {
    const cap = document.querySelector(".world-caption");
    if (!cap || !("IntersectionObserver" in window)) {
      if (cap) cap.classList.add("visible"); return;
    }
    const obs = new IntersectionObserver(entries => {
      entries.forEach(e => { if (e.isIntersecting) { cap.classList.add("visible"); obs.disconnect(); } });
    }, { threshold: 0.3 });
    obs.observe(cap);
  })();
""")
    js = js.replace(
        "\n}(window));",
        observe_code + "\n}(window));"
    )
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(125, "world-caption-scroll-reveal",
        "World caption fades up as it enters the viewport\n\nAn IntersectionObserver triggers a gentle opacity+translateY reveal when the village caption scrolls into view, adding cinematic pacing to the discovery moment.")

# ─────────────────────────── I126 ───────────────────────────
def i126():
    """Pipe channel weight: thicker stroke on straight pipes (I-tiles) for visual hierarchy."""
    js = JS.read_text()
    # Update tileIcon to use thicker stroke for I-type tiles
    old_svg = ("'<svg viewBox=\"0 0 100 100\" aria-hidden=\"true\" focusable=\"false\">' +\n"
               "      '<g fill=\"none\" stroke=\"currentColor\" stroke-width=\"18\" stroke-linecap=\"round\">' +")
    new_svg = ("'<svg viewBox=\"0 0 100 100\" aria-hidden=\"true\" focusable=\"false\">' +\n"
               "      '<g fill=\"none\" stroke=\"currentColor\" stroke-width=\"' + (FIXTURE.layout[i] === 'I' ? '20' : '17') + '\" stroke-linecap=\"round\">' +")
    js = js.replace(old_svg, new_svg, 1)
    JS.write_text(js)
    sync_preview()
    verify()
    commit_push(126, "pipe-channel-weight-hierarchy",
        "Straight (I-type) pipes draw with slightly heavier strokes\n\nStraight-through channels use stroke-width 20 vs 17 for elbow/end tiles, creating visual hierarchy that helps players distinguish pipe types at a glance — especially at small sizes.")

# ─────────────────────────── I127 ───────────────────────────
def i127():
    """Choice panel icon size boost: choice icons grow to 32px for legibility."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I127: larger choice icons for 40+ legibility */
    .choice-button > span:first-child {
      font-size: 32px;
      line-height: 1;
      display: block;
      margin-bottom: 6px;
    }
    .choice-button {
      gap: 6px;
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(127, "choice-icon-size-boost",
        "Choice buttons display 32px icons for 40+ legibility\n\nThe tree ♧, bridge ⌁, and flower ✿ icons on the choice panel grow to 32px and gain breathing room, making each option easier to identify without reading the label.")

# ─────────────────────────── I128 ───────────────────────────
def i128():
    """Masthead sticky on scroll: the brand header stays pinned on tablet and up."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I128: sticky masthead on tablet+ */
    @media (min-width: 480px) {
      .masthead {
        position: sticky;
        top: max(0px, env(safe-area-inset-top));
        z-index: 90;
        background: rgba(247,244,233,.92);
        backdrop-filter: blur(8px);
        -webkit-backdrop-filter: blur(8px);
        margin-bottom: 0;
        padding: 10px 0;
        border-bottom: 1px solid rgba(72,80,60,.08);
      }
    }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(128, "sticky-masthead-tablet",
        "Brand masthead sticks to the top while scrolling on tablet+\n\nOn screens ≥480px the Mosselora header becomes sticky with a frosted-glass backdrop, keeping the game identity and ☰ menu button always reachable without scrolling back up.")

# ─────────────────────────── I129 ───────────────────────────
def i129():
    """Leafy divider between world and choices: a subtle botanical separator SVG."""
    html = HTML.read_text()
    divider = textwrap.dedent("""
  <div class="botanical-divider" aria-hidden="true">
    <svg viewBox="0 0 320 24" class="divider-svg">
      <path d="M0 12 Q40 4 80 12 Q120 20 160 12 Q200 4 240 12 Q280 20 320 12"
            fill="none" stroke="#8dab8d" stroke-width="1.5" stroke-dasharray="6 3"/>
      <circle cx="160" cy="12" r="4" fill="#6a9472"/>
      <path d="M152 12 Q156 6 160 12 M168 12 Q164 6 160 12" fill="none" stroke="#6a9472" stroke-width="1.5"/>
    </svg>
  </div>
""")
    old = '\n  <section id="choices"'
    html = html.replace(old, "\n" + divider + "\n  <section id=\"choices\"", 1)
    HTML.write_text(html)

    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I129: botanical divider */
    .botanical-divider { text-align: center; margin: 20px 0 10px; opacity: .7; }
    .divider-svg { width: 100%; max-width: 320px; height: 24px; }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(129, "botanical-divider",
        "A leafy SVG wave divides the world scene from the choice panel\n\nA dashed botanical separator with a central leaf motif marks the transition from puzzle to world-building, reinforcing the hand-crafted garden journal identity.")

# ─────────────────────────── I130 ───────────────────────────
def i130():
    """Memory card warm tint: the memory panel gets a warmer background wash."""
    css = CSS.read_text()
    css += textwrap.dedent("""
    /* I130: memory panel warm parchment tint */
    .memory-panel {
      background: linear-gradient(160deg, #fdf6e8 0%, #f7f0dc 100%);
      border: 1px solid #d8c99a;
      border-radius: 20px;
      padding: 28px 24px 22px;
      margin-top: 24px;
    }
    .memory-panel .eyebrow { color: #7a6030; }
    #memory-title { color: #3a2e1a; }
    #memory-text  { color: #4a3e28; line-height: 1.65; }
    .memory-footnote { color: #7a6a44; font-size: .82rem; border-top: 1px solid #d8c99a; padding-top: 12px; margin-top: 16px; }
    """)
    CSS.write_text(css)
    sync_preview()
    verify()
    commit_push(130, "memory-panel-parchment-tint",
        "Memory panel glows with warm parchment tones\n\nThe 'The Place Remembers' panel gets a golden-parchment gradient background and warm text tones, evoking an aged letter or keepsake — reinforcing that the player's choice is meaningful and preserved.")

if __name__ == "__main__":
    funcs = [i112,i113,i114,i115,i116,i117,i118,i119,i120,
             i121,i122,i123,i124,i125,i126,i127,i128,i129,i130]
    start = int(sys.argv[1]) if len(sys.argv) > 1 else 112
    for fn in funcs:
        num = int(fn.__name__[1:])
        if num >= start:
            print(f"→ Running I{num:03d}: {fn.__doc__}")
            fn()
    print("✓ Batch I112–I130 complete")
