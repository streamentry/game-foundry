using System;
using System.Collections.Generic;

namespace Evergrove.Core
{
    /// <summary>The three honest shapes a hint reason can take (I438).</summary>
    public enum HintKind
    {
        None = 0,
        Edge = 1,
        Neighbour = 2,
        Join = 3
    }

    /// <summary>
    /// Vision run 20261130-1601 idea 2: the focused hint says why the tile turns that way.
    /// The reason comes from the same deduction the hint uses. A tile that can face only one
    /// way is named as such, either because every other turn spills water off the edge or
    /// because every other turn leaves a neighbour dry. Any other tile is said to join the
    /// water already running, but only when the current board shows that it touches flowing water.
    /// Pure and deterministic; never throws, and returns "" when no honest reason can be given.
    /// I438 adds KindOf and Points so the help sheet can explain the same hint and ring the
    /// squares the deduction actually uses, without inventing a second reason.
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
            switch (KindOf(puzzle, rotations, tile))
            {
                case HintKind.Edge: return EdgeLine;
                case HintKind.Neighbour: return NeighbourLine;
                case HintKind.Join: return JoinLine;
                default: return "";
            }
        }

        /// <summary>
        /// The honest shape of the reason on this board. Edge and Neighbour come from the board
        /// alone (a forced tile); Join needs the current rotations and is given only when the tile
        /// is wet or beside a wet tile. None means no honest reason can be shown.
        /// </summary>
        public static HintKind KindOf(Puzzle puzzle, int[] rotations, int tile)
        {
            if (puzzle == null || tile < 0 || tile >= puzzle.CellCount || puzzle.IsAnchored(tile))
                return HintKind.None;
            string forced = Line(puzzle, tile);
            if (forced == EdgeLine) return HintKind.Edge;
            if (forced == NeighbourLine) return HintKind.Neighbour;
            if (rotations == null || !PipeRules.ValidRotations(puzzle, rotations)) return HintKind.None;
            bool[] wet = PipeRules.Inspect(puzzle, rotations).Flowing;
            if (wet[tile]) return HintKind.Join;
            for (int d = 0; d < 4; d++)
            {
                int next = PipeRules.Neighbor(tile, d, puzzle.Size);
                if (next >= 0 && wet[next]) return HintKind.Join;
            }
            return HintKind.None;
        }

        /// <summary>
        /// The squares the reason points at, in a stable order: the hinted tile first, then the
        /// neighbours that the reason used, north to west. An edge reason points at the tile
        /// alone (its edge side is visible by where it sits). A neighbour reason points at every
        /// in-board neighbour the deduction compared. A join reason points at the wet neighbours
        /// (or the tile alone when it is already wet). Empty when no honest reason exists.
        /// </summary>
        public static int[] Points(Puzzle puzzle, int[] rotations, int tile)
        {
            HintKind kind = KindOf(puzzle, rotations, tile);
            if (kind == HintKind.None) return new int[0];
            var points = new List<int> { tile };
            if (kind == HintKind.Join)
            {
                bool[] wet = PipeRules.Inspect(puzzle, rotations).Flowing;
                if (!wet[tile])
                    for (int d = 0; d < 4; d++)
                    {
                        int next = PipeRules.Neighbor(tile, d, puzzle.Size);
                        if (next >= 0 && wet[next] && !points.Contains(next)) points.Add(next);
                    }
            }
            else if (kind == HintKind.Neighbour)
            {
                for (int d = 0; d < 4; d++)
                {
                    int next = PipeRules.Neighbor(tile, d, puzzle.Size);
                    if (next >= 0 && !points.Contains(next)) points.Add(next);
                }
            }
            return points.ToArray();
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
