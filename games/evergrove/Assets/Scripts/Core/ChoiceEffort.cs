using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Measurement only, NOT wired into the app; vision run 20261202-0102 idea 1.
    /// Asks whether a village choice changes how much work the next water board asks of the player:
    /// the fewest taps to bring every tile to its solution (one tap is WorldModel.Rotate, rotation + 1
    /// with wrap), plus the rotatable and forced-move counts from DeductionDepth.
    /// Finding: the choice changes the effort on 9 of 11 chapters, by at most 2 taps; Bridge needs the
    /// fewest taps on the most chapters (4) and in total (175 against 177 for Flowers and 180 for ShadeTree),
    /// but no choice is consistently the gentlest. Counts are pinned in ChoiceEffortTests.
    /// </summary>
    public static class ChoiceEffort
    {
        public struct Effort
        {
            public int MinTurns;
            public int RotatableTiles;
            public int ForcedMoves;
        }

        /// <summary>
        /// Fewest taps from rotation `from` to any rotation whose open sides equal those of rotation `to`.
        /// A tap moves rotation r to r % orientations + 1, exactly as WorldModel.Rotate does.
        /// </summary>
        public static int TurnsForTile(PipeKind kind, int from, int to)
        {
            int orientations = PipeRules.OrientationCount(kind);
            if (from < 1 || from > orientations || to < 1 || to > orientations)
                throw new ArgumentOutOfRangeException(nameof(from));

            int rotation = from;
            for (int taps = 0; taps < orientations; taps++)
            {
                if (SameOpenings(kind, rotation, to)) return taps;
                rotation = rotation % orientations + 1;
            }
            throw new InvalidOperationException("Every rotation cycles back to the target.");
        }

        /// <summary>Sum of taps from the start rotation to the solution over every tile except the landmark.</summary>
        public static int MinTurns(Puzzle puzzle)
        {
            int total = 0;
            for (int i = 0; i < puzzle.CellCount; i++)
            {
                if (puzzle.IsAnchored(i)) continue;
                total += TurnsForTile(puzzle.Kinds[i], puzzle.Initial[i], puzzle.Solution[i]);
            }
            return total;
        }

        public static Effort Of(Puzzle puzzle)
        {
            return new Effort
            {
                MinTurns = MinTurns(puzzle),
                RotatableTiles = DeductionDepth.RotatableTiles(puzzle, true),
                ForcedMoves = DeductionDepth.ForcedMoves(puzzle, true),
            };
        }

        private static bool SameOpenings(PipeKind kind, int a, int b)
        {
            for (int d = 0; d < 4; d++)
            {
                if (PipeRules.HasPort(kind, a, d) != PipeRules.HasPort(kind, b, d)) return false;
            }
            return true;
        }
    }
}
