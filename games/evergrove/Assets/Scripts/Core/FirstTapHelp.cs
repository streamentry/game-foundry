namespace Evergrove.Core
{
    /// <summary>
    /// Measures what a single clockwise tap on each turnable tile does to the connected
    /// water count, starting from the board's authored initial orientations. Pure and
    /// deterministic: the puzzle and its arrays are never mutated.
    /// </summary>
    public static class FirstTapHelp
    {
        private const int OneClockwiseTap = 1;

        public readonly struct Result
        {
            public readonly int Helpful;
            public readonly int Neutral;
            public readonly int Harmful;
            public readonly int Turnable;

            public Result(int helpful, int neutral, int harmful, int turnable)
            {
                Helpful = helpful;
                Neutral = neutral;
                Harmful = harmful;
                Turnable = turnable;
            }
        }

        public static Result Measure(Puzzle puzzle)
        {
            if (puzzle == null) return new Result(0, 0, 0, 0);
            int baseline = PipeRules.Inspect(puzzle, puzzle.Initial).ConnectedCount;
            int helpful = 0, neutral = 0, harmful = 0, turnable = 0;
            for (int index = 0; index < puzzle.CellCount; index++)
            {
                if (puzzle.IsAnchored(index)) continue;
                turnable++;
                int change = ConnectedAfterTap(puzzle, index) - baseline;
                if (change > 0) helpful++;
                else if (change == 0) neutral++;
                else harmful++;
            }
            return new Result(helpful, neutral, harmful, turnable);
        }

        /// <summary>Connected count after one clockwise step on a copy of the initial orientations.</summary>
        private static int ConnectedAfterTap(Puzzle puzzle, int index)
        {
            int[] rotations = (int[])puzzle.Initial.Clone();
            int orientations = PipeRules.OrientationCount(puzzle.Kinds[index]);
            // Rotations are 1-based, so the clockwise successor of the last orientation wraps to 1.
            rotations[index] = rotations[index] % orientations + OneClockwiseTap;
            return PipeRules.Inspect(puzzle, rotations).ConnectedCount;
        }
    }
}
