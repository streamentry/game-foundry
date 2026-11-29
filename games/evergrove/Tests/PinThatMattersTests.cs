using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1601, idea 1: a pin that always saves a turn. Compares the candidate anchor rule
/// (ReactiveWatercourses.CandidateAnchor, not wired into play) with production's anchor for the 33 reactive
/// boards (chapters 1..11, variants 1..3). Taps = (target - start + count) % count, as in ProtectedTileTests.
/// </summary>
internal static class PinThatMattersTests
{
    private const int ExpectedMovedPins = 11;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("PinThatMattersTests failed: " + message);
    }

    // Copy of the private ReactiveWatercourses.RotatedOrientation, used to rebuild unpinned starts.
    private static int RotateOrientation(PipeKind kind, int orientation, int turns)
    {
        for (int candidate = 1; candidate <= PipeRules.OrientationCount(kind); candidate++)
        {
            bool matches = true;
            for (int dir = 0; dir < 4; dir++)
            {
                int from = (dir - turns + 4) % 4;
                if (PipeRules.HasPort(kind, orientation, from) != PipeRules.HasPort(kind, candidate, dir))
                {
                    matches = false;
                    break;
                }
            }
            if (matches) return candidate;
        }
        throw new InvalidOperationException("Unable to rotate an authored channel.");
    }

    private static int Taps(PipeKind kind, int start, int target)
    {
        int count = PipeRules.OrientationCount(kind);
        return ((target - start) % count + count) % count;
    }

    // Rebuilds the unpinned rotated start and solution for a variant.
    private static void Rebuild(Puzzle source, int turns, int[] startOut, int[] solutionOut, PipeKind[] kindsOut)
    {
        int size = source.Size;
        for (int i = 0; i < source.CellCount; i++)
        {
            int row = i / size, column = i % size;
            for (int turn = 0; turn < turns; turn++)
            {
                int formerRow = row;
                row = column;
                column = size - 1 - formerRow;
            }
            int target = row * size + column;
            kindsOut[target] = source.Kinds[i];
            startOut[target] = RotateOrientation(source.Kinds[i], source.Initial[i], turns);
            solutionOut[target] = RotateOrientation(source.Kinds[i], source.Solution[i], turns);
        }
    }

    private static bool Throws<TException>(Action action) where TException : Exception
    {
        try
        {
            action();
            return false;
        }
        catch (TException)
        {
            return true;
        }
        catch (Exception)
        {
            return false;
        }
    }

    public static int Run()
    {
        assertions = 0;
        int boards = 0, moved = 0, minSaved = int.MaxValue, maxSaved = int.MinValue, sumSaved = 0;

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle source = PuzzleCatalog.Get(chapter);
            var pairs = new string[4];
            for (int variant = 1; variant <= 3; variant++)
            {
                int cells = source.CellCount;
                int[] start = new int[cells], solution = new int[cells];
                PipeKind[] kinds = new PipeKind[cells];
                Rebuild(source, variant, start, solution, kinds);

                int candidate = ReactiveWatercourses.CandidateAnchor(chapter, variant);
                Expect(candidate >= 0 && candidate < cells, "candidate is on the board");
                Expect(kinds[candidate] != PipeKind.End, "candidate is not an End tile");

                int saved = Taps(kinds[candidate], start[candidate], solution[candidate]);
                Expect(saved >= 1, "candidate saves at least one tap (chapter " + chapter + ", variant " + variant + ")");

                // Production's anchor, computed from the pinned board it actually ships.
                Puzzle production = ReactiveWatercourses.ForChapter(chapter, variant);
                int prodAnchor = production.AnchoredTile;
                int prodSaved = Taps(kinds[prodAnchor], start[prodAnchor], solution[prodAnchor]);
                if (prodSaved >= 1)
                    Expect(candidate == prodAnchor,
                        "production anchor saves taps, so candidate must equal it (chapter " + chapter + ", variant " + variant + ")");
                if (candidate != prodAnchor) moved++;

                int withPin = 0;
                for (int i = 0; i < cells; i++)
                    if (i != candidate) withPin += Taps(kinds[i], start[i], solution[i]);

                boards++;
                sumSaved += saved;
                minSaved = Math.Min(minSaved, saved);
                maxSaved = Math.Max(maxSaved, saved);
                pairs[variant] = candidate + "/" + withPin;
            }
            bool allSame = pairs[1] == pairs[2] && pairs[2] == pairs[3];
            Expect(!allSame, "chapter " + chapter + ": variants do not all give the same candidate and taps left");
        }

        Expect(boards == 33, "eleven chapters times three variants");
        Expect(moved == ExpectedMovedPins, "moved pin count is " + ExpectedMovedPins + " (observed " + moved + ")");

        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateAnchor(0, 1)), "chapter 0 throws");
        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateAnchor(PuzzleCatalog.Count, 1)), "chapter Count throws");
        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateAnchor(1, 0)), "variant 0 throws");
        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateAnchor(1, 4)), "variant 4 throws");

        Console.WriteLine(string.Format(System.Globalization.CultureInfo.InvariantCulture,
            "PinThatMatters: {0} boards, {1} pins moved, savings min/avg/max {2}/{3:0.00}/{4}",
            boards, moved, minSaved, (double)sumSaved / boards, maxSaved));
        return assertions;
    }
}
