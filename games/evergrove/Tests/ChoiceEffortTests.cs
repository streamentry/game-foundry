using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261202-0102 idea 1: does a village choice change how much the next water board asks?
/// Unit checks pin TurnsForTile on every pipe kind. For each reactive chapter and each choice, the board
/// must have one solution, deterministic effort figures, and a positive MinTurns. The per-chapter
/// comparison counts are pinned from one measured run. Pure and deterministic; not wired into the app.
/// </summary>
internal static class ChoiceEffortTests
{
    private static int assertions;

    // Measured once on the 11 reactive chapters (catalog indices 1..11), three choices each.
    private const int ExpectedChapters = 11;
    private const int ExpectedAllSameMinChapters = 2;
    private const int ExpectedAllTieChapters = 2;
    private const int ExpectedMaxSpread = 2;
    private const int ExpectedMaxSpreadChapter = 6;
    private const int ExpectedStrictlyFewestShadeTree = 2;
    private const int ExpectedStrictlyFewestBridge = 4;
    private const int ExpectedStrictlyFewestFlowers = 3;
    private const int ExpectedTotalMinShadeTree = 180;
    private const int ExpectedTotalMinBridge = 175;
    private const int ExpectedTotalMinFlowers = 177;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChoiceEffortTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        PipeKind[] kinds = { PipeKind.End, PipeKind.Straight, PipeKind.Corner };
        foreach (PipeKind kind in kinds)
        {
            int n = PipeRules.OrientationCount(kind);
            for (int from = 1; from <= n; from++)
            {
                for (int to = 1; to <= n; to++)
                {
                    int taps = ChoiceEffort.TurnsForTile(kind, from, to);
                    bool sameOpenings = true;
                    for (int d = 0; d < 4; d++)
                        if (PipeRules.HasPort(kind, from, d) != PipeRules.HasPort(kind, to, d)) sameOpenings = false;
                    Expect(taps >= 0 && taps <= 3, kind + " " + from + "->" + to + " taps out of range");
                    Expect((taps == 0) == sameOpenings, kind + " " + from + "->" + to + " zero taps only when openings match");
                    if (from == to) Expect(taps == 0, kind + " same rotation must need no taps");
                    if (kind == PipeKind.Straight) Expect(taps <= 1, "straight " + from + "->" + to + " needs at most one tap");
                }
            }
        }
        Expect(ChoiceEffort.TurnsForTile(PipeKind.End, 1, 3) == 2, "end 1->3 is two taps");
        Expect(ChoiceEffort.TurnsForTile(PipeKind.Corner, 1, 4) == 3, "corner 1->4 is three taps");
        Expect(ChoiceEffort.TurnsForTile(PipeKind.Straight, 1, 2) == 1, "straight 1->2 is one tap");

        VillageChoice[] choices = { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers };
        int chapters = 0, allSameMin = 0, allTie = 0, maxSpread = 0, maxSpreadChapter = -1;
        int[] strictlyFewest = new int[choices.Length];
        int[] totalMin = new int[choices.Length];

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            chapters++;
            int[] mins = new int[choices.Length];
            int[] rotatable = new int[choices.Length];
            int[] forced = new int[choices.Length];
            for (int c = 0; c < choices.Length; c++)
            {
                Puzzle board = ReactiveWatercourses.ForChapter(chapter,
                    ReactiveWatercourses.VariantAfterChoice(choices[c]));
                string id = "chapter " + chapter + " " + choices[c];
                Expect(PipeRules.CountSolutions(board, 2) == 1, id + " must have exactly one solution");

                ChoiceEffort.Effort first = ChoiceEffort.Of(board);
                ChoiceEffort.Effort second = ChoiceEffort.Of(board);
                Expect(first.MinTurns == second.MinTurns && first.RotatableTiles == second.RotatableTiles &&
                       first.ForcedMoves == second.ForcedMoves, id + " effort must be deterministic");
                Expect(first.MinTurns > 0, id + " must need at least one tap");

                mins[c] = first.MinTurns;
                rotatable[c] = first.RotatableTiles;
                forced[c] = first.ForcedMoves;
                totalMin[c] += first.MinTurns;
            }

            bool allMinEqual = mins[0] == mins[1] && mins[1] == mins[2];
            if (allMinEqual) allSameMin++;
            bool allTied = allMinEqual && rotatable[0] == rotatable[1] && rotatable[1] == rotatable[2] &&
                           forced[0] == forced[1] && forced[1] == forced[2];
            if (allTied) allTie++;

            int low = Math.Min(mins[0], Math.Min(mins[1], mins[2]));
            int high = Math.Max(mins[0], Math.Max(mins[1], mins[2]));
            if (high - low > maxSpread)
            {
                maxSpread = high - low;
                maxSpreadChapter = chapter;
            }

            int lowCount = 0, lowIndex = -1;
            for (int c = 0; c < choices.Length; c++)
                if (mins[c] == low) { lowCount++; lowIndex = c; }
            if (lowCount == 1) strictlyFewest[lowIndex]++;
        }

        Expect(chapters == ExpectedChapters, "chapter count changed to " + chapters);
        Expect(allSameMin == ExpectedAllSameMinChapters, "all-same MinTurns chapters changed to " + allSameMin);
        Expect(allTie == ExpectedAllTieChapters, "all-tie chapters changed to " + allTie);
        Expect(maxSpread == ExpectedMaxSpread, "max MinTurns spread changed to " + maxSpread);
        Expect(maxSpreadChapter == ExpectedMaxSpreadChapter, "max spread chapter changed to " + maxSpreadChapter);
        Expect(strictlyFewest[0] == ExpectedStrictlyFewestShadeTree, "ShadeTree fewest count changed");
        Expect(strictlyFewest[1] == ExpectedStrictlyFewestBridge, "Bridge fewest count changed");
        Expect(strictlyFewest[2] == ExpectedStrictlyFewestFlowers, "Flowers fewest count changed");
        Expect(totalMin[0] == ExpectedTotalMinShadeTree, "ShadeTree total MinTurns changed to " + totalMin[0]);
        Expect(totalMin[1] == ExpectedTotalMinBridge, "Bridge total MinTurns changed to " + totalMin[1]);
        Expect(totalMin[2] == ExpectedTotalMinFlowers, "Flowers total MinTurns changed to " + totalMin[2]);

        Console.WriteLine("ChoiceEffort: chapters=" + chapters + " allSameMin=" + allSameMin +
            " allTie=" + allTie + " maxSpread=" + maxSpread + " (chapter " + maxSpreadChapter + ")" +
            " strictlyFewest ShadeTree=" + strictlyFewest[0] + " Bridge=" + strictlyFewest[1] +
            " Flowers=" + strictlyFewest[2] + " totalMin ShadeTree=" + totalMin[0] +
            " Bridge=" + totalMin[1] + " Flowers=" + totalMin[2]);
        return assertions;
    }
}
