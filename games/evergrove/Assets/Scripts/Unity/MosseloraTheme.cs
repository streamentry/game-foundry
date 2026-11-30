using UnityEngine;

namespace Evergrove.UnityClient
{
    /// <summary>
    /// Mosselora's restrained playable palette. The ornate botanical identity
    /// belongs in the brand and world, never behind water-pipe instructions.
    /// Unity scene, puzzle rules and versioned save IDs remain compatible.
    /// See games/evergrove/design.md for contrast and device QA obligations.
    /// </summary>
    internal static class MosseloraTheme
    {
        public static readonly Color Paper = Hex("#F9F2E3");
        public static readonly Color Ink = Hex("#183E34");
        public static readonly Color SecondaryInk = Hex("#49645A");
        // Vision run 20261129-1601 idea 4: graphite on watercolour paper. Solid, no alpha, so it reads
        // the same for every eye; >= 4.5:1 on Paper under normal, protanopia, deuteranopia and tritanopia.
        // Lighter than Ink, so found rows (Ink) still read darker than not-yet rows (PencilInk).
        public static readonly Color PencilInk = Hex("#78695B");
        public static readonly Color LeafAction = Hex("#276D54");
        public static readonly Color LeafSoft = Hex("#DFEBDD");
        public static readonly Color Sand = Hex("#F2E7D4");
        public static readonly Color RiverWash = Hex("#DCEDEF");
        public static readonly Color EarthInk = Hex("#765F45");
        public static readonly Color WaterInk = Hex("#176C83");
        /// <summary>Dry copper channel; #9C5A38 passes 3:1 on every tile state, incl. HintFocusTile 3.39:1 (painted UI audit 2026-11-23).</summary>
        public static readonly Color DryChannel = Hex("#9C5A38");
        /// <summary>Spring-connected teal channel; #18717F passes 3:1 on every tile state.</summary>
        public static readonly Color WaterChannel = Hex("#18717F");
        /// <summary>Wet pipe outer channel on the board; darker WaterChannel hue. Its lightness differs from DryChannel under all colour-vision simulations (v1 #92).</summary>
        public static readonly Color WetPipe = Hex("#104953");
        /// <summary>Completed-stream channel (I132), clearer than WetPipe. Vision run 20261128-2001 idea 4: was
        /// #168492, 2.95:1 on AnchoredTile under protanopia; darkened 3% to pass 3:1 on every tile it is drawn on.</summary>
        public static readonly Color SolvedPipe = Hex("#158190");
        public static readonly Color DryTile = Hex("#F4ECDA");
        public static readonly Color WetTile = Hex("#E1F0EC");
        public static readonly Color SolvedTile = Hex("#E4F5EF"); // sunlit water, brighter than wet (I132)
        public static readonly Color StillStreamDeep = Hex("#B9DDD3"); // still path shade with gentle motion off (vision run 20261130-1601 idea 4)
        public static readonly Color TileEdge = Hex("#D5C6A4");
        public static readonly Color CardFill = Hex("#FBF7EC");
        public static readonly Color CardEdge = Hex("#D9CCAB");
        public static readonly Color SagePanel = Hex("#E3EBD6");
        /// <summary>Action tones; white captions pass 4.5:1 on all three.</summary>
        public static readonly Color ForestAction = Hex("#1F5A43");
        public static readonly Color WaterAction = Hex("#1C6F7A");
        public static readonly Color EarthAction = Hex("#A4583A");
        public static readonly Color QuietAction = Hex("#EFE6D2");
        public static readonly Color AnchoredTile = Hex("#F1DEB6");
        public static readonly Color HintRowTile = Hex("#F7E8BB");
        public static readonly Color HintFocusTile = Hex("#E8CB8C");
        /// <summary>Honey hint ring (vision run 20261128-2101, idea 4): ≥3:1 on every tile state and on Paper, for every eye; was #E3A12E, 1.7–2.0:1.</summary>
        public static readonly Color HintRing = Hex("#9A6410");
        /// <summary>Vision run 20261129-0001, idea 4: the shared ring on both axle ends (not wired yet); >= 3:1 on dry, wet and solved tiles and distinct from the pipe inks and hint ring under every colour-vision simulation (ColourVisionTests).</summary>
        public static readonly Color AxleMark = Hex("#515085");
        /// <summary>Protected-landmark frame and badge ink: heavy bark brown, high contrast on AnchoredTile.</summary>
        public static readonly Color LandmarkFrame = Hex("#4A3524");
        public static readonly Color LandmarkPlate = Hex("#FFF9EC");

        private static Color Hex(string html)
        {
            ColorUtility.TryParseHtmlString(html, out Color color);
            return color;
        }

        /// <summary>
        /// One rule for new and refreshed tiles, so undo and hints do not
        /// accidentally repaint a protected landmark or false water state.
        /// </summary>
        public static Color TileFill(bool solved, bool reached, bool anchored,
                                     int hintStep, int hintTile, int index, int size)
        {
            // Hints draw honey rings over the tiles (EvergroveApp) and never repaint
            // them: a hint must not hide where the water already reaches (I91).
            if (anchored) return AnchoredTile;
            return solved ? SolvedTile : reached ? WetTile : DryTile;
        }
    }
}
