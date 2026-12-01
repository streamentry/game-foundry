using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261202-0102, idea 5: a restored garden sends the same postcard. Each garden is saved
/// with GardenTransfer.Export and read back with TryImport; the postcard, the cause line and the
/// LandmarkCause.For sentence must match the original. Pins how many sampled gardens carry a cause line.
/// </summary>
internal static class PostcardRestoreTests
{
    private static int assertions;
    private const string Stamp = "2026-12-02T00:00:00Z";
    private const string Stream = "Stream x / 12";
    private const string Lead = "A pipe in stream ";
    // Living gardens with 1..11 choices (the fresh garden with 0 choices has no cause line).
    // Three patterns times eleven prefixes (33), plus the reconsidered garden whose reopened board
    // still matches its last remaining choice (see PostcardCauseTests (d)).
    private const int ExpectedCauseGardens = 34;

    private static void Expect(bool condition, string message)
    {
        assertions++;
        if (!condition) throw new Exception("PostcardRestoreTests failed: " + message);
    }

    /// <summary>Solves the current board by turning each tile to its solution, as the real player does.</summary>
    private static void Solve(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int i = 0; i < board.CellCount; i++)
        {
            int guard = 0;
            while (world.Rotations[i] != board.Solution[i])
            {
                if (!world.Rotate(i) || ++guard > 4)
                    throw new Exception("PostcardRestoreTests failed: solve failed at tile " + i);
            }
        }
    }

    /// <summary>A living garden that makes the given choices, one chapter each, through the real APIs.</summary>
    private static WorldModel Garden(params VillageChoice[] choices)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        foreach (VillageChoice choice in choices)
        {
            Solve(world);
            Expect(world.Choose(choice), "chapter accepts its choice");
        }
        return world;
    }

    /// <summary>
    /// The first k choices of a named pattern: "trees" is all shade trees, "cycle" walks tree, bridge,
    /// flowers, and "seeded" is a fixed seeded sequence whose prefixes are stable.
    /// </summary>
    private static VillageChoice[] Pattern(string kind, int k)
    {
        var result = new VillageChoice[k];
        var rnd = new Random(20261202);
        for (int i = 0; i < k; i++)
        {
            if (kind == "trees") result[i] = VillageChoice.ShadeTree;
            else if (kind == "cycle") result[i] = (VillageChoice)(i % 3);
            else result[i] = (VillageChoice)rnd.Next(3);
        }
        return result;
    }

    /// <summary>Saves and restores the garden, then checks that every postcard fact matches the original.</summary>
    private static bool RoundTrip(WorldModel original, string label)
    {
        string text = GardenTransfer.Export(original, Stamp);
        WorldModel restored;
        GardenImportError error;
        bool ok = GardenTransfer.TryImport(text, out restored, out error);
        Expect(ok && error == GardenImportError.None && restored != null, label + " imports cleanly");

        Expect(GardenPostcard.Build(original, Stream) == GardenPostcard.Build(restored, Stream),
            label + " restored postcard matches the original");
        Expect(LandmarkCause.For(original) == LandmarkCause.For(restored),
            label + " restored LandmarkCause.For matches the original");
        Expect(LandmarkCause.PostcardLine(original) == LandmarkCause.PostcardLine(restored),
            label + " restored cause line matches the original");
        return LandmarkCause.PostcardLine(restored).Length > 0;
    }

    public static int Run()
    {
        assertions = 0;

        int withCause = 0;
        int sampled = 0;
        string[] kinds = { "trees", "cycle", "seeded" };
        foreach (string kind in kinds)
        {
            for (int k = 0; k <= 11; k++)
            {
                WorldModel world = Garden(Pattern(kind, k));
                sampled++;
                if (RoundTrip(world, kind + " after " + k + " choices")) withCause++;
            }
        }

        // One completed garden (all chapters): no cause line, and it restores the same.
        var twelve = new VillageChoice[12];
        for (int i = 0; i < twelve.Length; i++) twelve[i] = (VillageChoice)(i % 3);
        WorldModel finished = Garden(twelve);
        Expect(finished.Completed, "twelve choices complete the garden");
        sampled++;
        if (RoundTrip(finished, "completed garden")) withCause++;

        // One garden just after ReconsiderLatestChoice: the reopened board still matches its last
        // choice, so the line stays, and it restores the same.
        WorldModel reconsidered = Garden(VillageChoice.Bridge, VillageChoice.Flowers, VillageChoice.ShadeTree);
        Expect(reconsidered.ReconsiderLatestChoice(), "the latest choice can be reconsidered");
        sampled++;
        if (RoundTrip(reconsidered, "reconsidered garden")) withCause++;

        // One puzzle-only garden after three boards: no cause line, and it restores the same.
        WorldModel puzzle = WorldModel.New(PlayMode.PuzzleOnly);
        for (int b = 0; b < 3; b++)
        {
            Solve(puzzle);
            Expect(puzzle.NextPuzzle(), "puzzle-only board " + b + " advances");
        }
        sampled++;
        if (RoundTrip(puzzle, "puzzle-only garden")) withCause++;

        Expect(sampled == 39, "the sample holds 39 gardens");
        Expect(withCause == ExpectedCauseGardens,
            "exactly " + ExpectedCauseGardens + " sampled gardens carry a cause line, found " + withCause);

        return assertions;
    }
}
