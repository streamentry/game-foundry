using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1201, idea 1: does the protected tile ever change nothing? For each of the 33 reactive
/// boards (chapters 1..11, variants 1..3), this measures the taps a player saves by the pin. A tap advances a
/// tile's orientation one step (o -> o % count + 1), so taps = (target - start + count) % count. The rotated
/// start of the anchored tile is rebuilt from the source board, and the copy is checked against production.
/// Not wired into play.
/// </summary>
internal static class ProtectedTileTests
{
    private const int ExpectedNoOpPins = 11;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ProtectedTileTests failed: " + message);
    }

    // Copy of the private ReactiveWatercourses.RotatedOrientation, used to rebuild pre-pin starts.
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

    // Taps are one-way clockwise: o -> o % count + 1.
    private static int Taps(PipeKind kind, int start, int target)
    {
        int count = PipeRules.OrientationCount(kind);
        return ((target - start) % count + count) % count;
    }

    // Rebuilds the rotated source start and solution for a variant, without the pin.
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

    public static int Run()
    {
        assertions = 0;
        int boards = 0, noOp = 0, minSaved = int.MaxValue, maxSaved = int.MinValue, sumSaved = 0;
        var noOpList = new System.Text.StringBuilder();

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle source = PuzzleCatalog.Get(chapter);
            var pairs = new string[4];
            for (int variant = 1; variant <= 3; variant++)
            {
                Puzzle puzzle = ReactiveWatercourses.ForChapter(chapter, variant);
                int cells = puzzle.CellCount;
                int anchor = puzzle.AnchoredTile;
                Expect(anchor >= 0 && anchor < cells, "anchored tile is on the board");

                int[] start = new int[cells], solution = new int[cells];
                PipeKind[] kinds = new PipeKind[cells];
                Rebuild(source, variant, start, solution, kinds);

                for (int i = 0; i < cells; i++)
                {
                    Expect(kinds[i] == puzzle.Kinds[i], "rebuilt kinds match production");
                    Expect(solution[i] == puzzle.Solution[i], "rebuilt solution matches production");
                    if (i != anchor)
                        Expect(start[i] == puzzle.Initial[i], "rebuilt start matches production off the pin");
                }
                Expect(puzzle.Initial[anchor] == puzzle.Solution[anchor], "anchored tile starts at its solution");

                int saved = Taps(kinds[anchor], start[anchor], solution[anchor]);
                int withPin = 0;
                for (int i = 0; i < cells; i++)
                    if (i != anchor) withPin += Taps(kinds[i], start[i], solution[i]);

                boards++;
                sumSaved += saved;
                minSaved = Math.Min(minSaved, saved);
                maxSaved = Math.Max(maxSaved, saved);
                if (saved == 0)
                {
                    noOp++;
                    noOpList.Append(string.Format(" (chapter {0}, variant {1}, anchor {2}, {3})",
                        chapter, variant, anchor, kinds[anchor]));
                }
                pairs[variant] = withPin + "@" + anchor;
            }
            bool allSame = pairs[1] == pairs[2] && pairs[2] == pairs[3];
            Expect(!allSame, "chapter " + chapter + ": variants do not all give the same pinned taps and anchor");
        }

        Console.WriteLine(string.Format(
            "ProtectedTile: {0} boards, {1} no-op pins, savings min/avg/max {2}/{3:0.00}/{4}",
            boards, noOp, minSaved, (double)sumSaved / boards, maxSaved));
        if (noOp > 0) Console.WriteLine("ProtectedTile no-op boards:" + noOpList);

        Expect(boards == 33, "eleven chapters times three variants");
        Expect(noOp == ExpectedNoOpPins, "no-op pin count is " + ExpectedNoOpPins + " (observed " + noOp + ")");
        return assertions;
    }
}
