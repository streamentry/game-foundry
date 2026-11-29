using System;
using System.Text.Json;
using Evergrove.Core;

/// <summary>
/// The almanac's keeper line says "You chose it for this garden." only for items this garden's
/// own choices made (vision run 20261128-1901, idea 5). Pins that the overload equals the old
/// line everywhere else, that it never adds a negative sentence, and that it leaves the world
/// unchanged.
/// </summary>
internal static class AlmanacHereTests
{
    private static int assertions;
    private static readonly JsonSerializerOptions Options = new JsonSerializerOptions { IncludeFields = true };
    private const string Chosen = " You chose it for this garden.";
    // Stream 1 is solved on spring's first board: the choice after it is shown in spring.
    private const string WhenStream1 = " You chose it in spring, after stream 1.";

    private static void Expect(bool condition, string message)
    {
        assertions++;
        if (!condition) throw new Exception("AlmanacHereTests failed: " + message);
    }

    private static string Snapshot(WorldModel world)
    {
        return JsonSerializer.Serialize(world.Export(), Options);
    }

    private static void Solve(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int tile = 0; tile < board.CellCount; tile++)
            for (int turn = 0; turn < 4 && world.Rotations[tile] != board.Solution[tile]; turn++)
                Expect(world.Rotate(tile), "solver turns only mutable tiles");
        Expect(world.Solved, "fixture reaches a valid solution");
    }

    public static int Run()
    {
        assertions = 0;

        // Fresh world: no choices, so the new overload equals the old one for every family.
        WorldModel fresh = WorldModel.New(PlayMode.Living);
        VillageChoice[] families = { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers };
        foreach (VillageChoice family in families)
            for (int index = 0; index < 3; index++)
            {
                GardenItem item = GardenCatalog.For(fresh.Garden, index, family);
                Expect(Almanac.KeeperLine(item, fresh) == Almanac.KeeperLine(item),
                    "fresh world leaves the line of " + item.Art + " unchanged");
            }

        // Stream 1 solved and a real choice made: only the chosen family gains the sentence.
        WorldModel world = WorldModel.New(PlayMode.Living);
        Solve(world);
        Expect(world.Choose(VillageChoice.ShadeTree), "the real ShadeTree choice is accepted");
        Expect(world.Choices.Length == 1 && world.Choices[0] == (int)VillageChoice.ShadeTree,
            "one choice is recorded");

        GardenItem chosenItem = GardenCatalog.For(world.Garden, 0, VillageChoice.ShadeTree);
        string chosenLine = Almanac.KeeperLine(chosenItem, world);
        Expect(chosenLine.EndsWith(Chosen + WhenStream1), "chosen item line ends with the sentences");
        Expect(chosenLine == Almanac.KeeperLine(chosenItem) + Chosen + WhenStream1,
            "chosen item line is the old line plus exactly the sentences");

        foreach (VillageChoice other in new[] { VillageChoice.Bridge, VillageChoice.Flowers })
        {
            GardenItem notChosen = GardenCatalog.For(world.Garden, 0, other);
            Expect(notChosen.Art != chosenItem.Art, "stream 1 " + other + " item differs from the chosen one");
            string line = Almanac.KeeperLine(notChosen, world);
            Expect(!line.Contains("You chose it"), "unchosen " + other + " item gains no sentence");
            Expect(line == Almanac.KeeperLine(notChosen), "unchosen " + other + " item equals the old line");
        }

        // Null world and null item keep the old behaviour.
        GardenItem anyItem = GardenCatalog.For(world.Garden, 0, VillageChoice.Bridge);
        Expect(Almanac.KeeperLine(chosenItem, null) == Almanac.KeeperLine(chosenItem),
            "null world gives the old line");
        Expect(Almanac.KeeperLine(null, world) == "", "null item gives an empty line");
        Expect(Almanac.KeeperLine(null, null) == "", "null item and null world give an empty line");
        Expect(anyItem.Art.Length > 0, "fixture item has an art key");

        // Calling the overload never changes the world.
        string before = Snapshot(world);
        Almanac.KeeperLine(chosenItem, world);
        Almanac.KeeperLine(anyItem, world);
        Expect(Snapshot(world) == before, "the overload leaves the world snapshot byte-identical");

        // Vision run 20261128-2001, idea 5: a chosen item whose puzzle was solved together gains the
        // second sentence; the same item without the mark keeps the first sentence only.
        WorldModel together = WorldModel.New(PlayMode.Living);
        Solve(together);
        Expect(together.Choose(VillageChoice.ShadeTree), "together: the ShadeTree choice is accepted");
        together.SolveTree(0);
        string unmarked = Almanac.KeeperLine(chosenItem, together);
        Expect(unmarked == Almanac.KeeperLine(chosenItem) + Chosen + WhenStream1,
            "a chosen item without a together mark ends with the first sentence only");
        Expect(!unmarked.Contains("solved its puzzle together"), "no together sentence before the mark");

        Expect(together.MarkTogether(0), "together: the chosen thing's puzzle is marked together");
        string marked = Almanac.KeeperLine(chosenItem, together);
        Expect(marked == Almanac.KeeperLine(chosenItem) + Chosen + WhenStream1 + " You solved its puzzle together.",
            "after MarkTogether the line ends with both sentences");

        GardenItem otherFamily = GardenCatalog.For(together.Garden, 0, VillageChoice.Bridge);
        Expect(!Almanac.KeeperLine(otherFamily, together).Contains("You chose it"),
            "an unchosen item in the marked world gains no sentence");
        Expect(!Almanac.KeeperLine(otherFamily, together).Contains("solved its puzzle together"),
            "an unchosen item in the marked world gains no together sentence");

        string beforeMarked = Snapshot(together);
        Almanac.KeeperLine(chosenItem, together);
        Almanac.KeeperLine(otherFamily, together);
        Expect(Snapshot(together) == beforeMarked, "reading the marked line leaves the save byte-identical");

        WholeGardenTruth();

        Console.WriteLine("Evergrove almanac here tests: " + assertions + " assertions.");
        return assertions;
    }

    /// <summary>
    /// Vision run 20261129-2001, idea 2. Plays a whole Living garden with real transitions, records
    /// the season the game shows while each choice is on screen (solved board, just before Choose)
    /// and the stream number shown on the board just solved, then checks every item's line against
    /// those recordings. The expected seasons are a literal table, not the helper's arithmetic.
    /// </summary>
    private static void WholeGardenTruth()
    {
        WorldModel run = WorldModel.New(PlayMode.Living);
        int count = PuzzleCatalog.Count;
        var seasonChoosing = new Season[count];
        var choiceOf = new VillageChoice[count];
        var madeArt = new System.Collections.Generic.HashSet<string>(StringComparer.Ordinal);

        for (int i = 0; i < count; i++)
        {
            Solve(run);
            Expect(run.Round + 1 == i + 1, "board " + i + " is shown as stream " + (i + 1));
            choiceOf[i] = (VillageChoice)(i % 3);
            seasonChoosing[i] = GardenSeason.For(run);
            Expect(run.Choose(choiceOf[i]), "whole garden: choice " + i + " is accepted");
        }
        Expect(run.Completed, "whole garden: the story completes");

        for (int i = 0; i < count; i++)
        {
            GardenItem made = GardenCatalog.For(run.Garden, Math.Min(i, GardenCatalog.ChaptersPerGarden - 1), choiceOf[i]);
            Expect(madeArt.Add(made.Art), "choice " + i + " makes a distinct item");
            string line = Almanac.KeeperLine(made, run);
            string expectedLine = Almanac.KeeperLine(made) + Chosen;

            // Streams 1-3 spring, 4-6 summer, 7-9 autumn, 10-12 winter (choice index i is stream i + 1).
            string season = i <= 2 ? "spring" : i <= 5 ? "summer" : i <= 8 ? "autumn" : "winter";
            Expect(seasonChoosing[i].ToString().ToLowerInvariant() == season,
                "season shown while making choice " + (i + 1) + " is " + season);
            string sentence = " You chose it in " + season + ", after stream " + (i + 1) + ".";
            Expect(line == expectedLine + sentence, "choice " + (i + 1) + " line carries its recorded sentence");
            if (i < 4 || i == count - 1) Console.WriteLine("  choice " + (i + 1) + " (" + choiceOf[i] + "):" + sentence);
        }

        // Items this garden never made keep the old line exactly.
        int unchosen = 0;
        foreach (VillageChoice family in new[] { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers })
            for (int chapter = 0; chapter < GardenCatalog.ChaptersPerGarden; chapter++)
            {
                GardenItem other = GardenCatalog.For(run.Garden, chapter, family);
                if (madeArt.Contains(other.Art)) continue;
                unchosen++;
                Expect(Almanac.KeeperLine(other, run) == Almanac.KeeperLine(other),
                    "unchosen " + other.Art + " keeps the old line");
            }
        Expect(unchosen > 0, "whole garden: some items were never made and were checked");
    }
}
