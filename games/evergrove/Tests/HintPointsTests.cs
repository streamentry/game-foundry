using System;
using Evergrove.Core;

/// <summary>
/// I438: the help sheet's "Why?" points at the squares the hint actually used. KindOf and Points
/// come from the same deduction as the hint sentence, so the picture can never tell a different
/// story from the words. Pure and deterministic over every authored board and variant.
/// </summary>
internal static class HintPointsTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("HintPointsTests failed: " + message);
    }

    public static int Run()
    {
        Expect(HintReason.KindOf(null, null, 0) == HintKind.None, "null puzzle has no reason");
        Puzzle first = PuzzleCatalog.Get(0);
        Expect(HintReason.KindOf(first, null, -1) == HintKind.None, "negative tile has no reason");
        Expect(HintReason.KindOf(first, null, first.CellCount) == HintKind.None, "tile at CellCount has no reason");
        Expect(HintReason.Points(null, null, 0).Length == 0, "null puzzle points at nothing");

        int edge = 0, neighbour = 0, join = 0, none = 0;
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            int maxVariant = chapter == 0 ? 0 : 3;
            for (int variant = 0; variant <= maxVariant; variant++)
            {
                Puzzle board = ReactiveWatercourses.ForChapter(chapter, variant);
                string id = "chapter " + chapter + " variant " + variant;
                int[] rotations = (int[])board.Initial.Clone();
                bool[] wet = PipeRules.Inspect(board, rotations).Flowing;

                for (int tile = 0; tile < board.CellCount; tile++)
                {
                    if (board.IsAnchored(tile))
                    {
                        Expect(HintReason.KindOf(board, rotations, tile) == HintKind.None,
                            id + " anchored tile " + tile + " must have no reason");
                        Expect(HintReason.Points(board, rotations, tile).Length == 0,
                            id + " anchored tile " + tile + " must point at nothing");
                        continue;
                    }

                    HintKind kind = HintReason.KindOf(board, rotations, tile);
                    string line = HintReason.Line(board, rotations, tile);
                    if (kind == HintKind.None)
                    {
                        none++;
                        Expect(line == "", id + " tile " + tile + " has no sentence without a reason");
                        Expect(HintReason.Points(board, rotations, tile).Length == 0,
                            id + " tile " + tile + " points at nothing without a reason");
                        continue;
                    }

                    int[] points = HintReason.Points(board, rotations, tile);
                    Expect(points.Length >= 1, id + " tile " + tile + " points at least at itself");
                    Expect(points[0] == tile, id + " tile " + tile + " names itself first");
                    for (int i = 0; i < points.Length; i++)
                    {
                        Expect(points[i] >= 0 && points[i] < board.CellCount,
                            id + " tile " + tile + " point " + points[i] + " is on the board");
                        for (int j = i + 1; j < points.Length; j++)
                            Expect(points[i] != points[j], id + " tile " + tile + " points are distinct");
                    }
                    // Same answer twice: the sheet may rebuild without the picture drifting.
                    int[] again = HintReason.Points(board, rotations, tile);
                    Expect(again.Length == points.Length, id + " tile " + tile + " is deterministic");
                    for (int i = 0; i < points.Length; i++)
                        Expect(again[i] == points[i], id + " tile " + tile + " repeats the same order");

                    if (kind == HintKind.Edge)
                    {
                        edge++;
                        Expect(line == HintReason.EdgeLine, id + " tile " + tile + " edge sentence");
                        Expect(points.Length == 1, id + " tile " + tile + " edge satisfies itself");
                    }
                    else if (kind == HintKind.Neighbour)
                    {
                        neighbour++;
                        Expect(line == HintReason.NeighbourLine, id + " tile " + tile + " neighbour sentence");
                        int onBoard = 0;
                        for (int d = 0; d < 4; d++)
                            if (PipeRules.Neighbor(tile, d, board.Size) >= 0) onBoard++;
                        Expect(points.Length == onBoard + 1,
                            id + " tile " + tile + " neighbour reason points at every neighbour");
                    }
                    else
                    {
                        join++;
                        Expect(line == HintReason.JoinLine, id + " tile " + tile + " join sentence");
                        Expect(wet[tile] || points.Length > 1, id + " tile " + tile + " dry join names a wet neighbour");
                        for (int i = 1; i < points.Length; i++)
                        {
                            Expect(wet[points[i]], id + " tile " + tile + " join point " + points[i] + " carries water");
                            Expect(Adjacent(tile, points[i], board.Size),
                                id + " tile " + tile + " join point " + points[i] + " touches the tile");
                            if (!wet[tile])
                                for (int d = 0; d < 4; d++)
                                    Expect(PipeRules.Neighbor(tile, d, board.Size) != points[i] || wet[points[i]],
                                        id + " tile " + tile + " join neighbour is wet");
                        }
                        if (wet[tile]) Expect(points.Length == 1, id + " wet tile " + tile + " points at itself");
                    }
                }
            }
        }

        Expect(edge > 0 && neighbour > 0,
            "the catalog exercises edge and neighbour reasons (edge " + edge + ", neighbour " + neighbour +
            ", join " + join + ")");
        Expect(none == 0, "every catalog tile has an honest reason today (none: " + none + ")");

        // Join needs a board where the hinted tile is not forced; the catalog is fully forced today.
        // A board of ends leaves the first spring wet and its neighbours dry, both non-forced.
        var joinProbe = new Puzzle("join probe", "EEEEEEEEE",
            new[] { 1, 1, 1, 1, 1, 1, 1, 1, 1 }, new[] { 1, 1, 1, 1, 1, 1, 1, 1, 1 });
        Expect(HintReason.KindOf(joinProbe, joinProbe.Initial, 0) == HintKind.Join, "a wet non-forced tile joins");
        Expect(HintReason.Points(joinProbe, joinProbe.Initial, 0).Length == 1,
            "a wet tile points at itself alone");
        Expect(HintReason.KindOf(joinProbe, joinProbe.Initial, 1) == HintKind.Join,
            "a dry tile beside flowing water joins the water");
        int[] dryPoints = HintReason.Points(joinProbe, joinProbe.Initial, 1);
        Expect(dryPoints.Length == 2 && dryPoints[0] == 1 && dryPoints[1] == 0,
            "the dry tile points at itself and the wet neighbour it joins");
        Expect(HintReason.KindOf(joinProbe, joinProbe.Initial, 2) == HintKind.None,
            "a dry tile with no wet neighbour has no reason");
        return assertions;
    }

    private static bool Adjacent(int a, int b, int size)
    {
        int rowA = a / size, colA = a % size, rowB = b / size, colB = b % size;
        return Math.Abs(rowA - rowB) + Math.Abs(colA - colB) == 1;
    }
}
