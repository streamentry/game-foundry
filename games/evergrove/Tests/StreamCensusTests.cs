using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-2001: the 4x4 stream census. Every Hamiltonian channel layout is
/// enumerated once, each uniquely solvable layout is classified by how much deduction it
/// needs, and the measured counts are pinned so a change to the rules shows up here.
/// </summary>
internal static class StreamCensusTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("StreamCensusTests failed: " + message);
    }

    private static string ShippedLayout(int index)
    {
        Puzzle board = PuzzleCatalog.Get(index);
        var chars = new char[board.CellCount];
        for (int i = 0; i < chars.Length; i++)
        {
            switch (board.Kinds[i])
            {
                case PipeKind.End: chars[i] = 'E'; break;
                case PipeKind.Straight: chars[i] = 'I'; break;
                default: chars[i] = 'L'; break;
            }
        }
        return new string(chars);
    }

    public static int Run()
    {
        string[] layouts = StreamCensus.AllLayouts4x4();
        Expect(layouts.Length > 0, "no 4x4 layouts were enumerated");
        for (int i = 0; i < layouts.Length; i++)
        {
            string layout = layouts[i];
            Expect(layout.Length == 16, "layout must have 16 cells: " + layout);
            int ends = 0;
            foreach (char c in layout)
            {
                Expect(c == 'E' || c == 'I' || c == 'L', "unknown tile in layout: " + layout);
                if (c == 'E') ends++;
            }
            Expect(ends == 2, "layout must have exactly two ends: " + layout);
            if (i > 0)
                Expect(string.CompareOrdinal(layouts[i - 1], layout) < 0,
                    "layouts must be distinct and sorted ordinal at " + layout);
        }

        for (int index = 6; index <= 11; index++)
        {
            string shipped = ShippedLayout(index);
            Expect(Array.BinarySearch<string>(layouts, shipped, StringComparer.Ordinal) >= 0,
                "shipped 4x4 board " + index + " must be a census layout: " + shipped);
            Expect(StreamCensus.Classify(shipped) == StreamDepth.Neighbour,
                "shipped 4x4 board " + index + " must classify as Neighbour: " + shipped);
        }

        StreamCensus.Census first = StreamCensus.Run();
        StreamCensus.Census second = StreamCensus.Run();
        Expect(first.Layouts == second.Layouts && first.Unique == second.Unique &&
               first.Neighbour == second.Neighbour && first.OneTrial == second.OneTrial &&
               first.Deeper == second.Deeper, "Run must be deterministic");
        Expect(first.Layouts == layouts.Length, "Layouts must equal the enumerated layout count");
        Expect(first.Unique <= first.Layouts, "Unique must not exceed Layouts");
        Expect(first.Neighbour + first.OneTrial + first.Deeper == first.Unique,
            "depth counts must partition Unique");

        Expect(first.Layouts == 276, "measured layouts " + first.Layouts + " expected 276");
        Expect(first.Unique == 276, "measured unique " + first.Unique + " expected 276");
        Expect(first.Neighbour == 276, "measured neighbour " + first.Neighbour + " expected 276");
        Expect(first.OneTrial == 0, "measured one-trial " + first.OneTrial + " expected 0");
        Expect(first.Deeper == 0, "measured deeper " + first.Deeper + " expected 0");

        string[] neighbours = StreamCensus.LayoutsAt(StreamDepth.Neighbour);
        Expect(neighbours.Length == first.Neighbour, "LayoutsAt(Neighbour) must match the census count");
        string[] oneTrial = StreamCensus.LayoutsAt(StreamDepth.OneTrial);
        Expect(oneTrial.Length == first.OneTrial, "LayoutsAt(OneTrial) must match the census count");

        foreach (string layout in oneTrial)
        {
            var ones = new int[layout.Length];
            for (int i = 0; i < ones.Length; i++) ones[i] = 1;
            var puzzle = new Puzzle("census", layout, ones, ones);
            Expect(StreamCensus.SolutionCount(layout, 2) == 1, "one-trial layout must be unique: " + layout);
            Expect(DeductionDepth.ForcedMoves(puzzle, false) < DeductionDepth.RotatableTiles(puzzle, false),
                "one-trial layout must not be settled by propagation alone: " + layout);
        }

        // Probe from every orientation that does not spill off the edge lands on the stored solution for
        // all 12 shipped boards. Arc consistency inside Probe settles these alone, so the probing removal
        // step is still not reached by any shipped or census board (vision run 20261130-2001 log).
        for (int index = 0; index < PuzzleCatalog.Count; index++)
        {
            Puzzle board = PuzzleCatalog.Get(index);
            var start = new bool[board.CellCount][];
            for (int i = 0; i < board.CellCount; i++)
            {
                int orientations = PipeRules.OrientationCount(board.Kinds[i]);
                start[i] = new bool[orientations + 1];
                for (int r = 1; r <= orientations; r++)
                {
                    bool spills = false;
                    for (int d = 0; d < 4; d++)
                        if (PipeRules.Neighbor(i, d, board.Size) < 0 && PipeRules.HasPort(board.Kinds[i], r, d)) spills = true;
                    start[i][r] = !spills;
                }
            }
            bool[][] probed = StreamCensus.Probe(board, start);
            for (int i = 0; i < board.CellCount; i++)
            {
                int orientations = PipeRules.OrientationCount(board.Kinds[i]);
                if (orientations <= 1) continue;
                for (int r = 1; r <= orientations; r++)
                    Expect(probed[i][r] == (r == board.Solution[i]),
                        board.Name + " tile " + i + " orientation " + r + " after probing");
            }
        }

        return assertions;
    }
}
