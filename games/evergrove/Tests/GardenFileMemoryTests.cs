using System;
using System.Collections.Generic;
using System.Globalization;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0801: the garden says the same after its file comes back. For deterministic
/// worlds driven only through public WorldModel transitions, every text and derived producer the
/// game shows (journal, memory, ending, consequence, prompt, thing stories, neighbour lines and
/// thanks, postcard, almanac keeper lines, memory shelf, neighbour wishes, river reach, compare
/// summary) must be identical before export and after import, and a re-export must be byte-identical.
/// </summary>
internal static class GardenFileMemoryTests
{
    private const string Stamp = "2026-11-29T00:00:00Z";
    private const string StreamLine = "Stream 1 / 12";
    private const int Worlds = 48;
    private const int ExtraWorlds = 3;
    private const int MinStrings = 200;
    private static readonly int[] Stages = { 0, 1, 3, 6, 12 };

    private static int assertions;
    private static int strings;
    private static int worldsChecked;
    private static int staged;
    private static int withTogether;
    private static int withPurchases;
    private static int withReplayReach;
    private static int keptKeepsakes;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("GardenFileMemoryTests failed: " + message);
    }

    // Deterministic xorshift32; no System.Random, no clock.
    private sealed class Rng
    {
        private uint state;

        public Rng(uint seed) { state = seed == 0 ? 0x2545F491u : seed; }

        public uint Next()
        {
            state ^= state << 13;
            state ^= state >> 17;
            state ^= state << 5;
            return state;
        }

        public int Below(int n) { return (int)(Next() % (uint)n); }
    }

    public static int Run()
    {
        assertions = 0;
        strings = 0;
        worldsChecked = 0;
        staged = 0;
        withTogether = 0;
        withPurchases = 0;
        withReplayReach = 0;
        keptKeepsakes = 0;

        for (int seed = 1; seed <= Worlds; seed++)
        {
            int chapters = Stages[seed % Stages.Length];
            var rng = new Rng((uint)seed * 0xC2B2AE35u);
            WorldModel world = BuildWorld(seed, chapters, rng);
            staged++;
            RoundTrip("seed " + seed + " after " + chapters + " chapters", world);
        }

        foreach (int replays in new[] { 3, 10 })
            RoundTrip("finished garden with " + replays + " river replays", FinishedWithReplays(replays));

        RoundTrip("finished garden with tree solves, purchases and replays", FinishedWithPurchases());

        Expect(worldsChecked == Worlds + ExtraWorlds, "every world was checked, got " + worldsChecked);
        Expect(staged == Worlds, "every staged world was built");
        // Non-vacuity: the worlds really cover the cases the guard is about.
        Expect(withTogether > 0, "some worlds carry together marks");
        Expect(withPurchases > 0, "some worlds carry nursery purchases");
        Expect(withReplayReach >= 2, "some finished gardens open river stretches through replays");
        Expect(keptKeepsakes > 0, "some memory shelf keepsakes are kept");
        Expect(strings >= MinStrings, "at least " + MinStrings + " strings were compared, got " + strings);

        Console.WriteLine("GardenFileMemoryTests: " + assertions + " assertions, " + worldsChecked +
            " worlds, " + strings + " strings");
        return assertions;
    }

    /// <summary>Exports a world, imports it, and compares every producer and the re-export.</summary>
    private static void RoundTrip(string name, WorldModel original)
    {
        worldsChecked++;
        string text = GardenTransfer.Export(original, Stamp);
        bool ok = GardenTransfer.TryImport(text, out WorldModel restored, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && restored != null,
            "world " + name + " imports after export, error " + error);

        CompareGarden(name, original, restored);

        string reexport = GardenTransfer.Export(restored, Stamp);
        strings++;
        Expect(text == reexport, "world " + name + ", re-export is byte-identical: original " + Show(text) +
            " but re-export " + Show(reexport));
    }

    private static void CompareGarden(string name, WorldModel a, WorldModel b)
    {
        // Facts the save holds.
        Same(name, "Choices.Length", I(a.Choices.Length), I(b.Choices.Length));
        Same(name, "Completed", F(a.Completed), F(b.Completed));
        Same(name, "PuzzlesSolved", I(a.PuzzlesSolved), I(b.PuzzlesSolved));
        Same(name, "RiverReplays", I(a.RiverReplays), I(b.RiverReplays));
        Same(name, "Seeds", I(a.Seeds), I(b.Seeds));
        Same(name, "BoughtCount", I(a.BoughtCount), I(b.BoughtCount));
        Same(name, "TogetherCount", I(a.TogetherCount), I(b.TogetherCount));
        Same(name, "PlantingCount", I(a.PlantingCount), I(b.PlantingCount));
        Same(name, "NothingNewToSolve", F(a.NothingNewToSolve), F(b.NothingNewToSolve));

        // Village journal and story lines (as JournalTruthTests).
        CompareLines(name, "VillageStory.Journal", VillageStory.Journal(a), VillageStory.Journal(b));
        Same(name, "VillageStory.Memory", VillageStory.Memory(a), VillageStory.Memory(b));
        Same(name, "VillageStory.MemoryEvent", VillageStory.MemoryEvent(a), VillageStory.MemoryEvent(b));
        Same(name, "VillageStory.Ending", VillageStory.Ending(a), VillageStory.Ending(b));
        Same(name, "VillageStory.Consequence", VillageStory.Consequence(a), VillageStory.Consequence(b));
        Same(name, "VillageStory.ChapterPrompt", VillageStory.ChapterPrompt(a), VillageStory.ChapterPrompt(b));

        // Thing stories: chosen things, nursery plants and basket plantings.
        int[] choicesA = a.Choices;
        for (int i = 0; i < choicesA.Length && i < b.Choices.Length; i++)
        {
            GardenItem itemA = ChoiceItem(a, i);
            GardenItem itemB = ChoiceItem(b, i);
            Same(name, "choice " + i + " item", itemA.Name, itemB.Name);
            Same(name, "ThingStory.For choice " + i, ThingStory.For(a, i, itemA.Name), ThingStory.For(b, i, itemB.Name));
            Same(name, "TreeSolved " + i, F(a.TreeSolved(i)), F(b.TreeSolved(i)));
            Same(name, "SolvedTogether " + i, F(a.SolvedTogether(i)), F(b.SolvedTogether(i)));
        }

        int[] boughtA = a.Bought;
        int[] boughtB = b.Bought;
        for (int k = 0; k < a.BoughtCount && k < b.BoughtCount; k++)
        {
            Same(name, "ThingStory.ForNursery " + k,
                ThingStory.ForNursery(a, k, Nursery.Item(boughtA[k * 2]).Name),
                ThingStory.ForNursery(b, k, Nursery.Item(boughtB[k * 2]).Name));
            Same(name, "BoughtSolved " + k, F(a.BoughtSolved(k)), F(b.BoughtSolved(k)));
            Same(name, "SolvedTogether bought " + k,
                F(a.SolvedTogether(WorldModel.BoughtBase + k)), F(b.SolvedTogether(WorldModel.BoughtBase + k)));
        }

        int[] plantA = a.Plantings;
        int[] plantB = b.Plantings;
        for (int k = 0; k * 2 + 1 < plantA.Length && k * 2 + 1 < plantB.Length; k++)
        {
            Same(name, "ThingStory.ForPlanting " + k,
                ThingStory.ForPlanting(a, k, ChoiceItem(a, plantA[k * 2]).Name),
                ThingStory.ForPlanting(b, k, ChoiceItem(b, plantB[k * 2]).Name));
        }

        // Neighbours: notices, thanks and wishes.
        for (int v = 0; v < WorldModel.Neighbours; v++)
        {
            Same(name, "NeighbourNotice.Line " + v, NeighbourNotice.Line(v, a), NeighbourNotice.Line(v, b));
            Same(name, "NeighbourNotice.ThanksFor " + v, NeighbourNotice.ThanksFor(v, a), NeighbourNotice.ThanksFor(v, b));
            CompareWish(name, a, b, v);
        }

        // Postcard and river reach.
        Same(name, "GardenPostcard.Build", GardenPostcard.Build(a, StreamLine), GardenPostcard.Build(b, StreamLine));
        int reachA = GardenMap.ReachesFor(a.Choices.Length, a.Completed, a.PuzzlesSolved, a.RiverReplays);
        int reachB = GardenMap.ReachesFor(b.Choices.Length, b.Completed, b.PuzzlesSolved, b.RiverReplays);
        Same(name, "GardenMap.ReachesFor", I(reachA), I(reachB));
        if (reachA > GardenMap.MaxReaches) withReplayReach++;
        int haveA, needA, haveB, needB;
        bool towardA = a.TowardNextStretch(out haveA, out needA);
        bool towardB = b.TowardNextStretch(out haveB, out needB);
        Same(name, "TowardNextStretch", F(towardA) + " " + I(haveA) + "/" + I(needA), F(towardB) + " " + I(haveB) + "/" + I(needB));

        // Compare summary (restore card).
        GardenCompare.Summary sumA = GardenCompare.Of(a);
        GardenCompare.Summary sumB = GardenCompare.Of(b);
        Same(name, "GardenCompare.Name", sumA.Name, sumB.Name);
        Same(name, "GardenCompare.Streams", I(sumA.Streams), I(sumB.Streams));
        Same(name, "GardenCompare.Things", I(sumA.Things), I(sumB.Things));
        Same(name, "GardenCompare.Days", I(sumA.Days), I(sumB.Days));
        Same(name, "GardenCompare.Line", GardenCompare.Line("In the file", sumA), GardenCompare.Line("In the file", sumB));

        // Almanac keeper lines for every owned item.
        List<GardenItem> ownedA = OwnedItems(a);
        List<GardenItem> ownedB = OwnedItems(b);
        Same(name, "owned item count", I(ownedA.Count), I(ownedB.Count));
        for (int i = 0; i < ownedA.Count && i < ownedB.Count; i++)
        {
            Same(name, "owned item " + i + " name", ownedA[i].Name, ownedB[i].Name);
            Same(name, "Almanac.KeeperLine " + i, Almanac.KeeperLine(ownedA[i]), Almanac.KeeperLine(ownedB[i]));
            Same(name, "Almanac.KeeperLine(world) " + i,
                Almanac.KeeperLine(ownedA[i], a), Almanac.KeeperLine(ownedB[i], b));
        }

        // Memory shelf: same count, and per keepsake the same Art, Label and Kept.
        Keepsake[] shelfA = MemoryShelf.For(a);
        Keepsake[] shelfB = MemoryShelf.For(b);
        Same(name, "MemoryShelf count", I(shelfA.Length), I(shelfB.Length));
        for (int i = 0; i < shelfA.Length && i < shelfB.Length; i++)
        {
            Same(name, "shelf " + i + " Art", shelfA[i].Art, shelfB[i].Art);
            Same(name, "shelf " + i + " Label", shelfA[i].Label, shelfB[i].Label);
            Same(name, "shelf " + i + " Kept", F(shelfA[i].Kept), F(shelfB[i].Kept));
            if (shelfA[i].Kept) keptKeepsakes++;
        }

        if (a.TogetherCount > 0) withTogether++;
        if (a.BoughtCount > 0) withPurchases++;
    }

    private static void CompareWish(string name, WorldModel a, WorldModel b, int villager)
    {
        NeighbourWish wa = NeighbourWish.For(a, villager);
        NeighbourWish wb = NeighbourWish.For(b, villager);
        Same(name, "NeighbourWish present " + villager, F(wa != null), F(wb != null));
        if (wa == null || wb == null) return;
        Same(name, "NeighbourWish " + villager + " From", wa.From, wb.From);
        Same(name, "NeighbourWish " + villager + " Hope", wa.Hope, wb.Hope);
        Same(name, "NeighbourWish " + villager + " Thanks", wa.Thanks, wb.Thanks);
        Same(name, "NeighbourWish " + villager + " Have", I(wa.Have), I(wb.Have));
        Same(name, "NeighbourWish " + villager + " Need", I(wa.Need), I(wb.Need));
        Same(name, "NeighbourWish " + villager + " Granted", F(wa.Granted), F(wb.Granted));
    }

    private static void CompareLines(string name, string producer, string[] a, string[] b)
    {
        Same(name, producer + " count", I(a.Length), I(b.Length));
        for (int i = 0; i < a.Length && i < b.Length; i++)
            Same(name, producer + " line " + i, a[i], b[i]);
    }

    /// <summary>Counts one string comparison; a mismatch names the world, the producer and both values.</summary>
    private static void Same(string name, string producer, string original, string restored)
    {
        strings++;
        Expect(string.Equals(original, restored, StringComparison.Ordinal),
            "world " + name + ", " + producer + " differs after import: original " + Show(original) +
            " but restored " + Show(restored));
    }

    private static string Show(string s) { return s == null ? "(null)" : "\"" + s + "\""; }
    private static string I(int n) { return n.ToString(CultureInfo.InvariantCulture); }
    private static string F(bool b) { return b ? "true" : "false"; }

    /// <summary>
    /// Stage chosen by seed: fresh, after 1, 3, 6 or 12 chapters. Choices vary by a seeded pattern, a
    /// reconsidered choice, nursery purchases, neighbour cuttings, together marks and basket plantings.
    /// </summary>
    private static WorldModel BuildWorld(int seed, int chapters, Rng rng)
    {
        int garden = seed * 11 % 60;
        WorldModel world = WorldModel.New(PlayMode.Living, garden);
        bool reconsider = seed % 3 == 0;

        for (int chapter = 0; chapter < chapters; chapter++)
        {
            SolveBoard(world);
            Expect(world.Choose((VillageChoice)rng.Below(3)), "chapter " + chapter + " choice is accepted in world " + seed);
            if (reconsider && chapter == chapters / 2)
            {
                Expect(world.ReconsiderLatestChoice(), "the latest choice can be reconsidered in world " + seed);
                Expect(world.Solved, "the reconsidered board is solved again in world " + seed);
                Expect(world.Choose((VillageChoice)rng.Below(3)), "a corrected choice is accepted in world " + seed);
            }
            int item = world.Choices.Length - 1;
            world.SolveTree(item, 0);
            if (seed % 2 == 1 && rng.Below(2) == 0) world.MarkTogether(item);
        }

        if (seed % 2 == 0)
        {
            for (int attempt = 0; attempt < 6; attempt++)
            {
                int kind = world.NurseryStock(rng.Below(Nursery.Slots));
                int cell = 1 + rng.Below(60);
                if (!world.Buy(kind, cell)) continue;
                int k = world.BoughtCount - 1;
                world.SolveBought(k, 0);
                if (rng.Below(2) == 0) world.MarkTogether(WorldModel.BoughtBase + k);
            }
        }

        if (seed % 3 == 1 && world.Choices.Length > 0)
        {
            for (int attempt = 0; attempt < 6; attempt++)
                world.Plant(rng.Below(world.Choices.Length), 1 + rng.Below(60));
        }

        if (seed % 4 == 0)
        {
            world.ReceiveNeighbourCutting(rng.Below(Nursery.Kinds));
            world.ReceiveNeighbourCutting(rng.Below(Nursery.Kinds));
        }
        return world;
    }

    // A living garden whose story is finished: every choice made, no puzzle solved yet.
    private static WorldModel Finished()
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            SolveBoard(world);
            Expect(world.Choose((VillageChoice)(chapter % 3)), "finished story choice " + chapter + " is accepted");
        }
        Expect(world.Completed && world.Choices.Length == PuzzleCatalog.Count, "the story finishes with every choice made");
        return world;
    }

    // The finished garden with every story thing solved, then `replays` replays of the first tree.
    private static WorldModel FinishedWithReplays(int replays)
    {
        WorldModel world = Finished();
        for (int i = 0; i < world.Choices.Length; i++) world.SolveTree(i);
        for (int n = 0; n < replays; n++) world.SolveTree(0);
        Expect(world.RiverReplays == replays, "the garden holds " + replays + " river replays");
        return world;
    }

    // The finished garden with tree solves, six nursery purchases (some solved together) and replays.
    private static WorldModel FinishedWithPurchases()
    {
        WorldModel world = Finished();
        for (int i = 0; i < world.Choices.Length; i++) world.SolveTree(i);
        for (int attempt = 0; attempt < 6; attempt++)
        {
            int kind = world.NurseryStock(attempt % Nursery.Slots);
            if (!world.Buy(kind, 1 + attempt * 9)) continue;
            int k = world.BoughtCount - 1;
            world.SolveBought(k, 0);
            if (attempt % 2 == 0) world.MarkTogether(WorldModel.BoughtBase + k);
        }
        Expect(world.BoughtCount > 0, "some nursery plants are bought in the finished garden");
        for (int n = 0; n < 3; n++) world.SolveTree(0);
        return world;
    }

    /// <summary>Solves each rotation of the current board to the reference solution.</summary>
    private static void SolveBoard(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int index = 0; index < board.CellCount; index++)
        {
            int attempts = 0;
            while (world.Rotations[index] != board.Solution[index])
            {
                Expect(!board.IsAnchored(index) && world.Rotate(index), "only a mutable tile rotates");
                attempts++;
                Expect(attempts <= PipeRules.OrientationCount(board.Kinds[index]), "rotation is bounded");
            }
        }
        Expect(world.Solved, "the reference solution is accepted");
    }

    /// <summary>The item the app shows for chosen thing i (as Almanac and EvergroveApp.ItemAt do).</summary>
    private static GardenItem ChoiceItem(WorldModel world, int i)
    {
        return GardenCatalog.For(world.Garden, Math.Min(i, GardenCatalog.ChaptersPerGarden - 1), (VillageChoice)world.Choices[i]);
    }

    /// <summary>The items the save really holds: grown choices, bought plants and neighbours' cuttings.</summary>
    private static List<GardenItem> OwnedItems(WorldModel world)
    {
        var items = new List<GardenItem>();
        int[] choices = world.Choices;
        for (int i = 0; i < choices.Length; i++)
            items.Add(ChoiceItem(world, i));
        int[] bought = world.Bought;
        for (int k = 0; k * 2 < bought.Length; k++)
            items.Add(Nursery.Item(bought[k * 2]));
        foreach (int kind in world.Gifts)
            items.Add(Nursery.Item(kind));
        return items;
    }
}
