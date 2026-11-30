using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-1601 idea 2: the focused hint reason. Every non-anchored tile of all 45
/// boards gets an edge or neighbour line, the edge and neighbour lines never contradict the stored
/// solution, and corner and anchored cases are fixed. Pure and deterministic.
/// </summary>
internal static class HintReasonTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("HintReasonTests failed: " + message);
    }

    public static int Run()
    {
        Expect(HintReason.Line(null, 0) == "", "null puzzle must give an empty line");
        Expect(HintReason.Line(PuzzleCatalog.Get(0), -1) == "", "negative tile must give an empty line");

        Puzzle first = PuzzleCatalog.Get(0);
        Expect(HintReason.Line(first, first.CellCount) == "", "tile at CellCount must give an empty line");

        int anchoredChecks = 0;
        int edgeCount = 0, neighbourCount = 0, joinCount = 0;
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            int maxVariant = chapter == 0 ? 0 : 3;
            for (int variant = 0; variant <= maxVariant; variant++)
            {
                Puzzle board = ReactiveWatercourses.ForChapter(chapter, variant);
                string id = "chapter " + chapter + " variant " + variant;
                bool[][] candidates = DeductionDepth.Candidates(board, true);

                for (int tile = 0; tile < board.CellCount; tile++)
                {
                    string line = HintReason.Line(board, tile);
                    if (board.IsAnchored(tile))
                    {
                        anchoredChecks++;
                        Expect(line == "", id + " anchored tile " + tile + " must give an empty line");
                        continue;
                    }

                    Expect(line == HintReason.EdgeLine || line == HintReason.NeighbourLine || line == "",
                        id + " tile " + tile + " returned an unexpected line");
                    Expect(line != "", id + " tile " + tile + " has no board reason (every catalog tile is forced today)");

                    if (line == HintReason.EdgeLine)
                    {
                        edgeCount++;
                        int only = OnlyEdgeFreeOrientation(board, tile);
                        Expect(only == board.Solution[tile],
                            id + " tile " + tile + " says edge, but its only edge-free turn is not the solution");
                    }
                    else if (line == HintReason.NeighbourLine)
                    {
                        neighbourCount++;
                        Expect(OnlyCandidate(candidates, tile) == board.Solution[tile],
                            id + " tile " + tile + " says neighbours, but its only candidate is not the solution");
                    }
                    else
                    {
                        joinCount++;
                    }
                }
            }
        }
        Expect(anchoredChecks > 0, "no anchored tiles were checked");

        // The three-argument form, as the board calls it: the opening hint target always has a reason,
        // and it is the board-only reason. Invalid rotations fall back to the board-only reason.
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
            for (int variant = 0; variant <= (chapter == 0 ? 0 : 3); variant++)
            {
                Puzzle board = ReactiveWatercourses.ForChapter(chapter, variant);
                int target = HintPlanner.SelectTarget(board, board.Initial);
                string spoken = HintReason.Line(board, board.Initial, target);
                Expect(spoken.Length > 0 && spoken == HintReason.Line(board, target),
                    "opening hint target has its board reason, chapter " + chapter + " variant " + variant);
                Expect(HintReason.Line(board, null, target) == HintReason.Line(board, target),
                    "null rotations give the board-only reason");
            }
        Puzzle corner = new Puzzle("corner probe", "LEIEEEEEE",
            new[] { 1, 1, 1, 1, 1, 1, 1, 1, 1 }, new[] { 2, 1, 1, 1, 1, 1, 1, 1, 1 });
        Expect(HintReason.Line(corner, 0) == HintReason.EdgeLine, "a corner tile in a board corner must give the edge line");
        int cornerCases = 0;
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle board = PuzzleCatalog.Get(chapter);
            int[] corners = { 0, board.Size - 1, board.CellCount - board.Size, board.CellCount - 1 };
            foreach (int tile in corners)
            {
                if (board.Kinds[tile] != PipeKind.Corner || board.IsAnchored(tile)) continue;
                cornerCases++;
                Expect(HintReason.Line(board, tile) == HintReason.EdgeLine,
                    "base board " + chapter + " corner tile " + tile + " must give the edge line");
            }
        }
        Expect(cornerCases > 0, "no corner tile in a board corner was checked");

        Console.WriteLine("HintReason lines across 45 boards: edge " + edgeCount + ", neighbour " + neighbourCount +
            ", join " + joinCount + "; corner cases " + cornerCases + "; anchored checks " + anchoredChecks + ".");
        return assertions;
    }

    private static int OnlyEdgeFreeOrientation(Puzzle board, int tile)
    {
        int found = -1, count = 0;
        int orientations = PipeRules.OrientationCount(board.Kinds[tile]);
        for (int r = 1; r <= orientations; r++)
        {
            bool spills = false;
            for (int d = 0; d < 4; d++)
            {
                if (PipeRules.Neighbor(tile, d, board.Size) < 0 && PipeRules.HasPort(board.Kinds[tile], r, d)) spills = true;
            }
            if (!spills) { found = r; count++; }
        }
        Expect(count == 1, "expected exactly one edge-free turn at tile " + tile);
        return found;
    }

    private static int OnlyCandidate(bool[][] candidates, int tile)
    {
        int found = -1, count = 0;
        for (int r = 1; r < candidates[tile].Length; r++)
        {
            if (candidates[tile][r]) { found = r; count++; }
        }
        Expect(count == 1, "expected exactly one candidate at tile " + tile);
        return found;
    }
}
