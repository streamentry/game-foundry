using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Measures the work each stream board asks of the player, so a chapter that quietly
    /// asks for less than the one before it is caught. This measures WORK (board size, tiles
    /// that can turn, tiles that start wrong, minimum clockwise taps), not reasoning depth.
    /// Pure: no randomness, no clock, no Unity. Nothing here is wired into play.
    /// </summary>
    public static class ChapterCurve
    {
        /// <summary>Work measured for one board. Forced is information only and is never compared.</summary>
        public sealed class Rung
        {
            public Rung(int chapter, int size, int turnable, int misaligned, int minTaps, int forced)
            {
                Chapter = chapter;
                Size = size;
                Turnable = turnable;
                Misaligned = misaligned;
                MinTaps = minTaps;
                Forced = forced;
            }

            /// <summary>1-based stream number, as in PuzzleProfile.chapter.</summary>
            public int Chapter { get; private set; }
            public int Size { get; private set; }
            /// <summary>Tiles that can turn, with the landmark ignored.</summary>
            public int Turnable { get; private set; }
            /// <summary>Tiles whose starting orientation differs from the solution.</summary>
            public int Misaligned { get; private set; }
            /// <summary>Total clockwise taps from the start to the solution.</summary>
            public int MinTaps { get; private set; }
            /// <summary>Forced moves from local deduction. Information only.</summary>
            public int Forced { get; private set; }
        }

        /// <summary>
        /// Zero-based chapter indices an editor chose to ease on purpose. Empty unless the
        /// founder names a rest. A listed index is excluded from the step-back report.
        /// </summary>
        public static readonly int[] IntendedRests = new int[0];

        /// <summary>
        /// Measures one board. Chapter is zero-based (index into PuzzleCatalog). The landmark is
        /// ignored for Turnable, so rotated variants compare with their base board.
        /// </summary>
        public static Rung Measure(int chapter, int variant)
        {
            PuzzleProfile profile = PuzzleDiagnostics.Analyze(chapter, variant);
            Puzzle puzzle = ReactiveWatercourses.ForChapter(chapter, variant);
            return new Rung(
                chapter + 1,
                puzzle.Size,
                DeductionDepth.RotatableTiles(puzzle, false),
                profile.initiallyMisalignedTiles,
                profile.minimumClockwiseTaps,
                DeductionDepth.ForcedMoves(puzzle));
        }

        /// <summary>The base (variant 0) rung for every catalogue chapter, in stream order.</summary>
        public static Rung[] Base()
        {
            var rungs = new Rung[PuzzleCatalog.Count];
            for (int chapter = 0; chapter < rungs.Length; chapter++)
                rungs[chapter] = Measure(chapter, 0);
            return rungs;
        }

        /// <summary>
        /// Zero-based indices c (c &gt;= 2) where the board is no larger than chapter c-1 and has
        /// fewer turnable tiles AND fewer misaligned tiles than it. All three must hold. Index 0
        /// (the 3x3 opener) and index 1 are never reported, because index 1 is not compared.
        /// </summary>
        public static int[] StepBacks(Rung[] rungs)
        {
            if (rungs == null) throw new ArgumentNullException(nameof(rungs));
            var found = new int[rungs.Length];
            int count = 0;
            for (int c = 2; c < rungs.Length; c++)
            {
                Rung previous = rungs[c - 1];
                Rung current = rungs[c];
                if (current.Size <= previous.Size &&
                    current.Turnable < previous.Turnable &&
                    current.Misaligned < previous.Misaligned)
                {
                    found[count++] = c;
                }
            }
            var result = new int[count];
            Array.Copy(found, result, count);
            return result;
        }
    }
}
