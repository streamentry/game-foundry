using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Design measurement, not wired into play (vision run 20261129-0801, idea 1: a player who looks back).
    /// A deterministic player that follows the water like FollowTheWater, and when the water stalls it looks back:
    /// it tries each wet cell in index order (the spring, cell 0, is skipped) with one to three taps, and keeps the
    /// first taps that leave more wet cells than before. Test taps that are not kept are undone.
    /// No clock, no randomness, no Unity.
    /// </summary>
    public static class LookBackWalker
    {
        private const int MaxWetTaps = 3;
        private const int MaxSteps = 10000;
        private const int Spring = 0;


        /// <summary>
        /// Tap count of the look-back simulation, or -1 when it stalls (no move of either kind) or needs more than
        /// maxTaps taps. Design measurement only.
        /// </summary>
        public static int Taps(LinkedForkBoard board, int maxTaps)
        {
            LinkedForkPlay play = Simulate(board, maxTaps);
            return play == null ? -1 : play.Taps;
        }

        /// <summary>
        /// The play the look-back simulation reaches, or null when it stalls or needs more than maxTaps taps.
        /// Returned for inspection, so a caller can check that it is solved. Design measurement only.
        /// </summary>
        public static LinkedForkPlay Simulate(LinkedForkBoard board, int maxTaps)
        {
            if (board == null) throw new ArgumentNullException(nameof(board));
            var play = new LinkedForkPlay(board);
            int size = board.Board.Size;
            for (int step = 0; !play.Solved; step++)
            {
                if (step >= MaxSteps) return null;
                bool moved = Advance(play, size) || LookBack(play);
                if (!moved || play.Taps > maxTaps) return null;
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

        // Step A: wets the lowest-index dry cell that touches the wet region and keeps its taps. False when none can be wetted.
        private static bool Advance(LinkedForkPlay play, int size)
        {
            bool[] wet = play.Wet();
            for (int cell = 0; cell < wet.Length; cell++)
            {
                if (wet[cell] || !TouchesWater(wet, size, cell)) continue;
                int taps = TapsToWet(play, cell);
                if (taps == 0) continue;
                for (int i = 0; i < taps; i++) play.Tap(cell);
                return true;
            }
            return false;
        }

        // Step B: for each wet cell in index order, tries one to three taps and keeps the first that leaves more wet cells
        // than before. Every test tap that is not kept is undone. False when no wet cell helps.
        private static bool LookBack(LinkedForkPlay play)
        {
            bool[] wet = play.Wet();
            int before = CountWet(wet);
            for (int cell = 0; cell < wet.Length; cell++)
            {
                if (!wet[cell] || cell == Spring) continue;
                int taps = TapsToMore(play, cell, before);
                if (taps > 0)
                {
                    for (int i = 0; i < taps; i++) play.Tap(cell);
                    return true;
                }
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

        // The first of one to three taps on the cell after which more cells are wet than before, with every test tap undone; 0 when none is.
        private static int TapsToMore(LinkedForkPlay play, int cell, int before)
        {
            int found = 0;
            int tested = 0;
            for (int k = 1; k <= MaxWetTaps && found == 0; k++)
            {
                play.Tap(cell);
                tested = k;
                if (CountWet(play.Wet()) > before) found = k;
            }
            for (int i = 0; i < tested; i++) play.Undo();
            return found;
        }

        private static int CountWet(bool[] wet)
        {
            int count = 0;
            for (int i = 0; i < wet.Length; i++)
                if (wet[i]) count++;
            return count;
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
