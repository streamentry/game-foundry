using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261130-1601 idea 2: the focused hint says why the tile turns that way.
    /// The reason comes from the same deduction the hint uses. A tile that can face only one
    /// way is named as such, either because every other turn spills water off the edge or
    /// because every other turn leaves a neighbour dry. Any other tile is said to join the
    /// water already running, but only when the current board shows that it touches flowing water.
    /// Pure and deterministic; never throws, and returns "" when no honest reason can be given.
    /// </summary>
    public static class HintReason
    {
        public const string EdgeLine = "It can only face one way: any other turn spills water off the edge.";
        public const string NeighbourLine = "It can only face one way: any other turn can't join its neighbours.";
        public const string JoinLine = "It joins the water already running.";

        /// <summary>
        /// The reason for a hinted tile on the current board. A forced tile gets <see cref="EdgeLine"/> or
        /// <see cref="NeighbourLine"/>; otherwise <see cref="JoinLine"/> only when the tile is wet or next to
        /// a wet tile in <paramref name="rotations"/>; otherwise "".
        /// </summary>
        public static string Line(Puzzle puzzle, int[] rotations, int tile)
        {
            string forced = Line(puzzle, tile);
            if (forced.Length > 0 || puzzle == null || tile < 0 || tile >= puzzle.CellCount ||
                puzzle.IsAnchored(tile) || !PipeRules.ValidRotations(puzzle, rotations)) return forced;
            bool[] wet = PipeRules.Inspect(puzzle, rotations).Flowing;
            if (wet[tile]) return JoinLine;
            for (int d = 0; d < 4; d++)
            {
                int next = PipeRules.Neighbor(tile, d, puzzle.Size);
                if (next >= 0 && wet[next]) return JoinLine;
            }
            return "";
        }

        /// <summary>The board-only reason: <see cref="EdgeLine"/>, <see cref="NeighbourLine"/> or "" (never <see cref="JoinLine"/>).</summary>
        public static string Line(Puzzle puzzle, int tile)
        {
            if (puzzle == null || tile < 0 || tile >= puzzle.CellCount || puzzle.IsAnchored(tile)) return "";
            try
            {
                return Describe(puzzle, tile);
            }
            catch (InvalidOperationException)
            {
                return "";
            }
        }

        private static string Describe(Puzzle puzzle, int tile)
        {
            PipeKind kind = puzzle.Kinds[tile];
            int orientations = PipeRules.OrientationCount(kind);

            int spillFree = 0;
            for (int r = 1; r <= orientations; r++)
            {
                if (!SpillsOffBoard(puzzle, tile, kind, r)) spillFree++;
            }
            if (spillFree == 1) return EdgeLine;

            bool[][] candidates = DeductionDepth.Candidates(puzzle, true);
            int alive = 0;
            for (int r = 1; r < candidates[tile].Length; r++)
            {
                if (candidates[tile][r]) alive++;
            }
            return alive == 1 ? NeighbourLine : "";
        }

        private static bool SpillsOffBoard(Puzzle puzzle, int tile, PipeKind kind, int rotation)
        {
            for (int d = 0; d < 4; d++)
            {
                if (PipeRules.Neighbor(tile, d, puzzle.Size) < 0 && PipeRules.HasPort(kind, rotation, d)) return true;
            }
            return false;
        }
    }
}
