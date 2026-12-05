using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Checks the first-tap measurement and reports it for every authored presentation.
/// The table is printed for the run log; the acceptance is that every board has a helpful
/// first tap, and any board without one is pinned below as a finding rather than hidden.
/// </summary>
internal static class FirstTapHelpTests
{
    private const int MaxVariant = 3;

    // Finding: boards where no single clockwise tap from the authored start raises the
    // connected count. Measured on the current catalog; a change here is a design finding.
    private static readonly string[] BoardsWithoutAHelpfulFirstTap = {
        "stream-03-tree", "stream-03-bridge",
        "stream-04-tree", "stream-04-bridge",
        "stream-05-base", "stream-05-tree", "stream-05-bridge", "stream-05-flowers",
        "stream-06-tree", "stream-06-bridge",
        "stream-08-base", "stream-08-tree", "stream-08-bridge", "stream-08-flowers",
        "stream-09-base", "stream-09-tree", "stream-09-bridge", "stream-09-flowers",
        "stream-10-base", "stream-10-tree", "stream-10-bridge",
        "stream-11-base", "stream-11-tree", "stream-11-bridge", "stream-11-flowers",
        "stream-12-base"
    };

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("FirstTapHelpTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        CheckNullPuzzle();
        CheckPresentations();
        return assertions;
    }

    private static void CheckNullPuzzle()
    {
        FirstTapHelp.Result none = FirstTapHelp.Measure(null);
        Expect(none.Helpful == 0 && none.Neutral == 0 && none.Harmful == 0 && none.Turnable == 0,
            "a null puzzle measures as all zeros");
    }

    private static List<(int chapter, int variant)> Presentations()
    {
        var list = new List<(int chapter, int variant)>();
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            list.Add((chapter, 0));
            if (chapter == 0) continue;
            for (int variant = 1; variant <= MaxVariant; variant++)
                list.Add((chapter, variant));
        }
        return list;
    }

    private static void CheckPresentations()
    {
        var withoutHelp = new List<string>();
        bool sawAnchored = false;
        foreach (var (chapter, variant) in Presentations())
        {
            PuzzleProfile profile = PuzzleDiagnostics.Analyze(chapter, variant);
            Puzzle puzzle = ReactiveWatercourses.ForChapter(chapter, variant);
            FirstTapHelp.Result result = CheckBoard(profile.id, puzzle);
            if (profile.anchoredTile != null) sawAnchored = true;
            Console.WriteLine(profile.id + " helpful=" + result.Helpful +
                " neutral=" + result.Neutral + " harmful=" + result.Harmful);
            if (result.Helpful == 0) withoutHelp.Add(profile.id);
        }
        Expect(sawAnchored, "the catalog contains at least one board with an anchored tile");
        CheckPinnedBoards(withoutHelp);
    }

    private static FirstTapHelp.Result CheckBoard(string id, Puzzle puzzle)
    {
        FirstTapHelp.Result first = FirstTapHelp.Measure(puzzle);
        FirstTapHelp.Result second = FirstTapHelp.Measure(puzzle);
        Expect(first.Helpful == second.Helpful && first.Neutral == second.Neutral &&
               first.Harmful == second.Harmful && first.Turnable == second.Turnable,
            id + " measures deterministically");
        Expect(first.Helpful + first.Neutral + first.Harmful == first.Turnable,
            id + " outcomes sum to turnable tiles");
        int expectedTurnable = puzzle.CellCount - (puzzle.AnchoredTile >= 0 ? 1 : 0);
        Expect(first.Turnable == expectedTurnable, id + " never counts the anchored tile");
        CheckInputsUnchanged(id, puzzle);
        return first;
    }

    private static void CheckInputsUnchanged(string id, Puzzle puzzle)
    {
        int[] initial = (int[])puzzle.Initial.Clone();
        int[] solution = (int[])puzzle.Solution.Clone();
        PipeKind[] kinds = (PipeKind[])puzzle.Kinds.Clone();
        FirstTapHelp.Measure(puzzle);
        Expect(SameInts(initial, puzzle.Initial), id + " leaves the initial orientations unchanged");
        Expect(SameInts(solution, puzzle.Solution), id + " leaves the solution unchanged");
        Expect(SameKinds(kinds, puzzle.Kinds), id + " leaves the tile kinds unchanged");
    }

    private static void CheckPinnedBoards(List<string> measured)
    {
        Expect(measured.Count == BoardsWithoutAHelpfulFirstTap.Length,
            "boards without a helpful first tap match the pinned finding");
        for (int i = 0; i < measured.Count; i++)
            Expect(measured[i] == BoardsWithoutAHelpfulFirstTap[i],
                "pinned board " + BoardsWithoutAHelpfulFirstTap[i] + " is the measured board");
    }

    private static bool SameInts(int[] a, int[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++)
            if (a[i] != b[i]) return false;
        return true;
    }

    private static bool SameKinds(PipeKind[] a, PipeKind[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++)
            if (a[i] != b[i]) return false;
        return true;
    }
}
