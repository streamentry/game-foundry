using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Vision run 20261202-0102, idea 2: the postcard says which pipe the latest choice holds. Pins the
/// one sentence, its stream number (the stream now open), the catalogue item and verb, the guard that
/// keeps it in step with LandmarkCause.Specific, its position after the season line, and that no line
/// appears where the cause is not proven (fresh, puzzle-only, matched, reconsidered, completed).
/// </summary>
internal static class PostcardCauseTests
{
    private static int assertions;
    private const string Stream = "Stream 1 / 12";
    private const string Lead = "A pipe in stream ";
    private const string SeasonMarker = "in the garden";

    private static void Expect(bool condition, string message)
    {
        assertions++;
        if (!condition) throw new Exception("PostcardCauseTests failed: " + message);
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
                    throw new Exception("PostcardCauseTests failed: solve failed at tile " + i);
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
    /// The first k choices of a named pattern. "trees" is all shade trees, "cycle" walks tree, bridge,
    /// flowers, and "seeded" is a fixed seeded sequence. Each prefix is stable, so k only extends it.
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

    private static List<string> LinesStartingWith(string card, string prefix)
    {
        var found = new List<string>();
        foreach (string line in card.Split('\n'))
            if (line.StartsWith(prefix, StringComparison.Ordinal)) found.Add(line);
        return found;
    }

    private static int IndexOfLine(string card, Func<string, bool> test)
    {
        string[] lines = card.Split('\n');
        for (int i = 0; i < lines.Length; i++)
            if (test(lines[i])) return i;
        return -1;
    }

    private static string Phrase(VillageChoice choice)
    {
        switch (choice)
        {
            case VillageChoice.ShadeTree: return "rooted in place by the ";
            case VillageChoice.Bridge: return "held in place by the ";
            default: return "kept in place by the ";
        }
    }

    private static bool HasDigit(string text)
    {
        foreach (char c in text) if (c >= '0' && c <= '9') return true;
        return false;
    }

    public static int Run()
    {
        assertions = 0;

        // (a) A fresh living garden has no choices, so no cause line.
        WorldModel fresh = WorldModel.New(PlayMode.Living);
        Expect(LandmarkCause.PostcardLine(fresh) == "", "fresh garden has an empty cause line");
        Expect(GardenPostcard.Build(fresh, Stream).IndexOf(Lead, StringComparison.Ordinal) < 0,
            "fresh postcard has no cause line");

        // (b) One to eleven choices for each pattern: exactly one sentence, naming the stream now open,
        // the last choice's catalogue item and verb, and matching LandmarkCause.Specific.
        string[] kinds = { "trees", "cycle", "seeded" };
        foreach (string kind in kinds)
        {
            for (int k = 1; k <= 11; k++)
            {
                VillageChoice[] pattern = Pattern(kind, k);
                WorldModel world = Garden(pattern);
                string card = GardenPostcard.Build(world, Stream);
                List<string> causes = LinesStartingWith(card, Lead);
                Expect(causes.Count == 1, kind + " after " + k + " choices has exactly one cause line");

                int stream = world.Round + 1;
                Expect(stream == k + 1, kind + " after " + k + " choices names stream " + (k + 1));

                VillageChoice last = pattern[k - 1];
                string item = GardenCatalog.For(world.Garden, k - 1, last).Name;
                string expected = Lead + stream + " is " + Phrase(last) + item + ".";
                Expect(causes[0] == expected, kind + " after " + k + " choices reads \"" + expected + "\"");
                Expect(causes[0].Contains(item), kind + " after " + k + " names the catalogue item");
                Expect(causes[0].Contains(Phrase(last)), kind + " after " + k + " uses the right verb");
                Expect(LandmarkCause.PostcardLine(world) == causes[0], kind + " after " + k + " PostcardLine equals the card line");

                string specific = LandmarkCause.Specific(world);
                Expect((specific.Length > 0) == (LandmarkCause.PostcardLine(world).Length > 0),
                    kind + " after " + k + ": PostcardLine is non-empty iff Specific is");
                Expect(specific == LandmarkCause.Line(last, PuzzleCatalog.Get(k - 1).Name, item),
                    kind + " after " + k + ": Specific names the same item");

                string tail = causes[0].Substring((Lead + stream + " is").Length);
                Expect(!HasDigit(tail), kind + " after " + k + " has no digit beyond the stream number");
            }
        }

        // (c) Puzzle-only and matched gardens solved through three boards: no cause line.
        WorldModel puzzle = WorldModel.New(PlayMode.PuzzleOnly);
        int[] schedule = new int[WorldModel.ScheduleLength];
        Array.Fill(schedule, 1);
        WorldModel matched = WorldModel.NewMatched(schedule);
        for (int b = 0; b < 3; b++)
        {
            Solve(puzzle);
            Expect(puzzle.NextPuzzle(), "puzzle-only board " + b + " advances");
            Solve(matched);
            Expect(matched.NextPuzzle(), "matched board " + b + " advances");
        }
        Expect(LandmarkCause.PostcardLine(puzzle) == "", "puzzle-only garden has no cause line");
        Expect(GardenPostcard.Build(puzzle, Stream).IndexOf(Lead, StringComparison.Ordinal) < 0,
            "puzzle-only postcard has no cause line");
        Expect(LandmarkCause.PostcardLine(matched) == "", "matched garden has no cause line");
        Expect(GardenPostcard.Build(matched, Stream).IndexOf(Lead, StringComparison.Ordinal) < 0,
            "matched postcard has no cause line");

        // (d) After ReconsiderLatestChoice, the reopened board carries the variant of the choice before it,
        // so the remaining last choice still holds that stream. The line stays, as LandmarkCause.Specific
        // proves it. Bridge, Flowers, ShadeTree: the reopened board is the flowers' variant.
        WorldModel reconsidered = Garden(VillageChoice.Bridge, VillageChoice.Flowers, VillageChoice.ShadeTree);
        Expect(LandmarkCause.PostcardLine(reconsidered).Length > 0, "a garden with three choices has a cause line");
        Expect(reconsidered.ReconsiderLatestChoice(), "the latest choice can be reconsidered");
        string reopened = LandmarkCause.PostcardLine(reconsidered);
        Expect(reopened == Lead + "3 is kept in place by the " + GardenCatalog.For(reconsidered.Garden, 1, VillageChoice.Flowers).Name + ".",
            "after reconsidering, the reopened stream still names the flowers");
        Expect((LandmarkCause.Specific(reconsidered).Length > 0) == (reopened.Length > 0),
            "after reconsidering, the card agrees with Specific");
        Expect(GardenPostcard.Build(reconsidered, Stream).Contains(reopened + "\n"),
            "after reconsidering, the card carries the same line");

        // Reconsidering the first and only choice leaves no choices, so no line at all.
        WorldModel first = Garden(VillageChoice.ShadeTree);
        Expect(first.ReconsiderLatestChoice(), "the first choice can be reconsidered");
        Expect(LandmarkCause.PostcardLine(first) == "", "a garden with no choices left has no cause line");
        Expect(GardenPostcard.Build(first, Stream).IndexOf(Lead, StringComparison.Ordinal) < 0,
            "a garden with no choices left has no cause line on the card");

        // Re-choosing after a reconsider names the new choice on the stream now open (board 2 was just solved).
        Solve(reconsidered);
        Expect(reconsidered.Choose(VillageChoice.Bridge), "the chapter accepts a new choice");
        string bridgeItem = GardenCatalog.For(reconsidered.Garden, 2, VillageChoice.Bridge).Name;
        Expect(LandmarkCause.PostcardLine(reconsidered) == Lead + "4 is held in place by the " + bridgeItem + ".",
            "re-choosing on the reopened board names stream 4 (the stream now open) and the bridge item");

        // (e) A completed garden (all twelve chapters) has no cause line.
        var twelve = new VillageChoice[12];
        for (int i = 0; i < twelve.Length; i++) twelve[i] = (VillageChoice)(i % 3);
        WorldModel finished = Garden(twelve);
        Expect(finished.Completed, "twelve choices complete the garden");
        Expect(LandmarkCause.PostcardLine(finished) == "", "completed garden has no cause line");
        Expect(GardenPostcard.Build(finished, Stream).IndexOf(Lead, StringComparison.Ordinal) < 0,
            "completed postcard has no cause line");


        // (f) Deterministic: two builds of the same garden are equal.
        WorldModel five = Garden(Pattern("cycle", 5));
        Expect(GardenPostcard.Build(five, Stream) == GardenPostcard.Build(five, Stream),
            "two builds of the same garden are equal");

        // (g) Position: the cause line comes right after the season line.
        string fiveCard = GardenPostcard.Build(five, Stream);
        int seasonAt = IndexOfLine(fiveCard, line => line.Contains(SeasonMarker));
        int causeAt = IndexOfLine(fiveCard, line => line.StartsWith(Lead, StringComparison.Ordinal));
        Expect(seasonAt >= 0 && causeAt == seasonAt + 1, "the cause line follows the season line");

        // (h) No exclamation mark, and the only digits in the cause line are the stream number.
        Expect(!fiveCard.Contains("!"), "postcard has no exclamation mark");
        Expect(fiveCard.IndexOf('!') < 0 && !LandmarkCause.PostcardLine(five).Contains("!"),
            "cause line has no exclamation mark");

        return assertions;
    }
}
