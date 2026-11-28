using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Design measurement, not wired into play (vision run 20261129-0401, idea 1: "Can you just follow the water?").
    /// A deterministic least-thoughtful player: each step it wets the lowest-index dry cell that touches the wet
    /// region, using one to three taps, and keeps those taps only when the cell turns wet. Tests that fail are undone.
    /// No clock, no randomness, no Unity.
    /// </summary>
    public static class FollowTheWater
    {
        private const int MaxWetTaps = 3;

        /// <summary>
        /// Tap count of the water-following simulation, or -1 when it stalls (no dry neighbour can be wetted)
        /// or needs more than maxTaps taps. Design measurement only.
        /// </summary>
        public static int Taps(LinkedForkBoard board, int maxTaps)
        {
            LinkedForkPlay play = Simulate(board, maxTaps);
            return play == null ? -1 : play.Taps;
        }

        /// <summary>
        /// The play the water-following simulation reaches, or null when it stalls or needs more than maxTaps taps.
        /// Returned for inspection, so a caller can check that it is solved. Design measurement only.
        /// </summary>
        public static LinkedForkPlay Simulate(LinkedForkBoard board, int maxTaps)
        {
            if (board == null) throw new ArgumentNullException(nameof(board));
            var play = new LinkedForkPlay(board);
            int size = board.Board.Size;
            while (!play.Solved)
            {
                if (!Advance(play, size, maxTaps)) return null;
            }
            return play;
        }

        /// <summary>
        /// Design measurement, not wired into play: the simulation's tap count for each seed that
        /// <see cref="LinkedForkChapter.DrawByLevel"/> returns, with the budget budgetFactor times the board's
        /// <see cref="LinkedForkPlay.FewestTaps"/>. Entries are -1 where the simulation stalls or runs over budget.
        /// </summary>
        public static int[] ChapterOutcome(int length, int seedLimit, int budgetFactor)
        {
            int[] seeds = LinkedForkChapter.DrawByLevel(length, seedLimit);
            var outcome = new int[seeds.Length];
            for (int i = 0; i < seeds.Length; i++)
            {
                LinkedForkBoard board = LinkedForks.Generate(seeds[i]);
                outcome[i] = Taps(board, budgetFactor * LinkedForkPlay.FewestTaps(board));
            }
            return outcome;
        }

        // Wets one dry cell that touches the wet region and keeps its taps. False when none can be wetted or the kept taps exceed maxTaps.
        private static bool Advance(LinkedForkPlay play, int size, int maxTaps)
        {
            bool[] wet = play.Wet();
            for (int cell = 0; cell < wet.Length; cell++)
            {
                if (wet[cell] || !TouchesWater(wet, size, cell)) continue;
                int taps = TapsToWet(play, cell);
                if (taps == 0) continue;
                for (int i = 0; i < taps; i++) play.Tap(cell);
                return play.Taps <= maxTaps;
            }
            return false;
        }

        // The first of one to three taps on the cell that wets it, with every test tap undone; 0 when none does.
        private static int TapsToWet(LinkedForkPlay play, int cell)
        {
            int found = 0;
            int tested = 0;
            for (int k = 1; k <= MaxWetTaps && found == 0; k++)
            {
                play.Tap(cell);
                tested = k;
                if (play.Wet()[cell]) found = k;
            }
            for (int i = 0; i < tested; i++) play.Undo();
            return found;
        }

        // True when the cell shares an edge with a wet cell on the square grid.
        private static bool TouchesWater(bool[] wet, int size, int cell)
        {
            for (int other = 0; other < wet.Length; other++)
            {
                if (wet[other] && LinkedForks.Adjacent(size, cell, other)) return true;
            }
            return false;
        }
    }
}
