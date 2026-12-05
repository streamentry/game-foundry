using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Vision run 20261206-0100: the memory shelf tells the truth. Each keepsake is judged by its own
/// reading of the public model state (never by MemoryShelf) and must flip exactly when its first
/// really happens. The firsts are reached by real play calls (rotations, Choose, SolveTree,
/// DiscoverPairing, TakeSeasonYield, MarkTogether, SendParcel and Open); no snapshot is edited.
/// </summary>
internal static class MemoryShelfTruthTests
{
    private static int assertions;

    /// <summary>Shelf positions, in the order MemoryShelf lists them.</summary>
    private static class Keep
    {
        public const int Letter = 0, Fruit = 1, Plant = 2, Together = 3, Help = 4, Lantern = 5,
            River = 6, Neighbours = 7, SeasonGift = 8, AllSeven = 9, StoryEnd = 10;
        public const int Count = 11;
    }

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Memory shelf truth test failed: " + message);
    }

    public static int Run()
    {
        FreshGardenKeepsNothing();
        KeepsakesFlipWhenTheirFirstHappens();
        FirstPlantWearsTheArtOfTheFirstBoughtPlant();
        return assertions;
    }

    private static void FreshGardenKeepsNothing()
    {
        WorldModel fresh = WorldModel.New(PlayMode.Living);
        Keepsake[] shelf = MemoryShelf.For(fresh);
        Expect(shelf.Length == Keep.Count, "the shelf has eleven keepsakes");
        Expect(Array.TrueForAll(shelf, k => !k.Kept), "a brand-new living garden keeps nothing");
        Expect(Array.TrueForAll(Truth(fresh), t => !t), "the save's own reading also keeps nothing");
        var labels = new HashSet<string>();
        foreach (Keepsake k in shelf)
        {
            Expect(!string.IsNullOrEmpty(k.Label) && !string.IsNullOrEmpty(k.Art), "every keepsake has a label and art");
            Expect(labels.Add(k.Label), "the label is unique: " + k.Label);
        }
        Expect(MemoryShelf.For(WorldModel.New(PlayMode.Living)).Length == shelf.Length, "the shelf length is stable");
    }

    /// <summary>
    /// One living garden played forward. Each step asserts the keepsake's state before and after
    /// its first, then checks the whole shelf against the save's own reading.
    /// </summary>
    private static void KeepsakesFlipWhenTheirFirstHappens()
    {
        WorldModel w = WorldModel.New(PlayMode.Living);
        WorldModel friend = WorldModel.New(PlayMode.Living);

        // Good neighbours: the first pairing found.
        Expect(!Kept(w, Keep.Neighbours), "before any pairing, no neighbours keepsake");
        Expect(w.DiscoverPairing(Pairing.Sheltered) > 0, "the first pairing is found (sheltered)");
        Expect(Kept(w, Keep.Neighbours), "the first good neighbours keepsake flips");
        Verify(w, "first pairing");

        // The season's first gift: spring wants its flower bed; nothing is taken before it.
        Expect(w.TakeSeasonYield(w.PairingsFound) == SeasonYield.None && !Kept(w, Keep.SeasonGift),
            "spring waits for its flower bed");
        Expect(w.DiscoverPairing(Pairing.FlowerBed) > 0, "the flower bed is found");
        Expect(w.TakeSeasonYield(w.PairingsFound) == SeasonYield.Seedling && Kept(w, Keep.SeasonGift),
            "spring's seedling is the season's first gift");
        Verify(w, "first season gift");

        // Lantern: a neighbour leaves one; a lantern parcel carries no words.
        string lantern = Parcel(friend, "Nan", "", ParcelGift.Lantern, 0, "lantern-1");
        Expect(!Kept(w, Keep.Lantern), "no lantern before one is opened");
        Receive(w, lantern, "lantern");
        Expect(Kept(w, Keep.Lantern), "a lantern left for you flips its keepsake");
        Verify(w, "lantern");

        // Your first letter: words with no gift.
        string note = Parcel(friend, "Nan", "Keep the lantern lit.", ParcelGift.None, 0, "letter-1");
        Expect(!Kept(w, Keep.Letter), "no letter before one is opened");
        Receive(w, note, "letter");
        Expect(Kept(w, Keep.Letter), "your first letter flips its keepsake");
        Verify(w, "letter");

        // A fruit comes only from a tended shade tree. A bridge solved does not count.
        WorldModel bridgeOnly = WorldModel.New(PlayMode.Living);
        Finish(bridgeOnly, VillageChoice.Bridge);
        Expect(bridgeOnly.SolveTree(0) > 0, "the bridge puzzle is solved");
        Expect(!Kept(bridgeOnly, Keep.Fruit), "a solved bridge is not a tended fruit tree");
        Verify(bridgeOnly, "bridge is not a tree");

        Finish(w, VillageChoice.ShadeTree);
        Expect(!Kept(w, Keep.Fruit), "a chosen shade tree is not yet tended");
        Expect(w.SolveTree(0) > 0 && Kept(w, Keep.Fruit), "the first fruit, from a tended shade tree, is kept");
        Verify(w, "tended tree");

        // Played together: only a solved thing can be marked.
        Finish(w, VillageChoice.Bridge);
        Expect(!w.MarkTogether(1) && !Kept(w, Keep.Together), "an unsolved bridge cannot be played together");
        Expect(w.SolveTree(1) > 0 && w.MarkTogether(1) && Kept(w, Keep.Together),
            "a solved bridge, played together, is kept");
        Verify(w, "played together");

        // Family help: a help parcel for an item in this garden.
        Finish(w, VillageChoice.Flowers);
        Expect(w.SolveTree(2) > 0, "the flowers puzzle is solved (seeds for the nursery)");
        string help = Parcel(friend, "Anh", "", ParcelGift.Help, 2, "help-1");
        Expect(!Kept(w, Keep.Help), "no help before a help parcel is opened");
        Receive(w, help, "help");
        Expect(Kept(w, Keep.Help), "help from family flips its keepsake");
        Verify(w, "family help");

        // First nursery plant, bought from the first row's slot.
        int kind = w.NurseryStock(0);
        Expect(w.Seeds >= Nursery.Price(kind), "the first solves pay for a first plant (" + w.Seeds + " seeds)");
        Expect(!Kept(w, Keep.Plant) && MemoryShelf.For(w)[Keep.Plant].Art == "tree-00",
            "no plant bought: the keepsake wears tree-00");
        Expect(w.Buy(kind, 5) && Kept(w, Keep.Plant), "the first bought plant is kept");
        Verify(w, "first plant");
        ShelfSurvivesSaveAndRestore(w, "mid-garden");

        // Every good neighbour: the rest of the pairings, one at a time. All seven last.
        Pairing[] rest = { Pairing.ByTheWater, Pairing.Grove, Pairing.Waterside, Pairing.ShadySeat, Pairing.Orchard };
        foreach (Pairing p in rest)
        {
            if (p == Pairing.Orchard) Expect(!Kept(w, Keep.AllSeven), "six of seven found: not yet all seven");
            Expect(w.DiscoverPairing(p) > 0, "a good neighbour is found: " + p);
            Verify(w, "pairing " + p);
        }
        Expect(Kept(w, Keep.AllSeven), "all seven good neighbours flip their keepsake");

        // The story to its end, each chapter finished with real rotations.
        Expect(!Kept(w, Keep.StoryEnd), "the story is not yet told");
        while (!w.Completed) Finish(w, (VillageChoice)(w.Round % 3));
        Expect(Kept(w, Keep.StoryEnd), "the story told to its end is kept");
        Expect(!Kept(w, Keep.River), "the story alone (three first solves) opens no new river");
        Verify(w, "story end");

        // New river past the story: a fourth first solve after it.
        Expect(w.SolveTree(3) > 0 && Kept(w, Keep.River), "a fourth first solve after the story opens new river");
        Verify(w, "new river");

        Expect(Array.TrueForAll(MemoryShelf.For(w), k => k.Kept), "every keepsake is kept at the end");
        ShelfSurvivesSaveAndRestore(w, "finished garden");
    }

    /// <summary>The first plant wears the art of the first plant actually bought, and tree-00 while none is.</summary>
    private static void FirstPlantWearsTheArtOfTheFirstBoughtPlant()
    {
        WorldModel w = WorldModel.New(PlayMode.Living);
        Expect(MemoryShelf.For(w)[Keep.Plant].Art == "tree-00", "with no plant bought, the art is tree-00");
        Expect(Nursery.Item(w.NurseryStock(0)).Art != null, "the nursery offers a real item for slot 0");
        for (int chapter = 0; chapter < 8 && w.Seeds < Nursery.Price(w.NurseryStock(0)); chapter++)
        {
            Finish(w, (VillageChoice)(chapter % 3));
            Expect(w.SolveTree(chapter) > 0, "a first solve pays seeds");
        }
        int kind = w.NurseryStock(0);
        Expect(w.Seeds >= Nursery.Price(kind), "seeds " + w.Seeds + " cover the price " + Nursery.Price(kind));
        Expect(w.RowOpen(Nursery.Row(kind)), "the plant's row is open");
        Expect(w.Buy(kind, 5), "the first plant is bought");
        int[] bought = w.Bought;
        Expect(bought.Length >= 2 && bought[0] == kind, "the bought list starts with that kind");
        Expect(MemoryShelf.For(w)[Keep.Plant].Art == Nursery.Item(bought[0]).Art,
            "the keepsake wears the art of the first bought plant (" + Nursery.Item(bought[0]).Art + ")");
    }

    /// <summary>The save's own reading of each keepsake, from public model state alone.</summary>
    private static bool[] Truth(WorldModel w)
    {
        return new[]
        {
            w.Letters.Length > 0,
            TendedShadeTree(w),
            w.BoughtCount > 0,
            w.Together.Length > 0,
            w.Helped.Length > 0,
            w.Lanterns.Length > 0,
            NewRiverPastStory(w),
            w.PairingsFound != 0,
            w.YieldTaken != 0,
            AllPairingsFound(w),
            w.Completed,
        };
    }

    private static bool TendedShadeTree(WorldModel w)
    {
        int[] choices = w.Choices;
        for (int i = 0; i < choices.Length; i++)
            if (choices[i] == (int)VillageChoice.ShadeTree && w.TreeSolved(i)) return true;
        return false;
    }

    /// <summary>
    /// Past the story, every four first solves and every eight river replays open one stretch beyond
    /// the five. Cross-checked against the GardenMap count the game uses for the river.
    /// </summary>
    private static bool NewRiverPastStory(WorldModel w)
    {
        bool byPlay = w.Completed && w.PuzzlesSolved / GardenMap.SolvesPerReach + w.RiverReplays / GardenMap.ReplaysPerReach >= 1;
        bool byMap = GardenMap.ReachesFor(w.Choices.Length, w.Completed, w.PuzzlesSolved, w.RiverReplays) > GardenMap.MaxReaches;
        Expect(byPlay == byMap, "the river rule agrees with GardenMap.ReachesFor");
        return byPlay;
    }

    private static bool AllPairingsFound(WorldModel w)
    {
        foreach (Pairing p in Enum.GetValues(typeof(Pairing)))
            if ((w.PairingsFound & PairingMask.Of(p)) == 0) return false;
        return true;
    }

    /// <summary>Every keepsake must match the save's own reading at this moment.</summary>
    private static void Verify(WorldModel w, string step)
    {
        Keepsake[] shelf = MemoryShelf.For(w);
        bool[] truth = Truth(w);
        Expect(shelf.Length == Keep.Count, step + ": the shelf length is stable");
        for (int k = 0; k < Keep.Count; k++)
            Expect(shelf[k].Kept == truth[k], step + ": keepsake " + k + " (" + shelf[k].Label + ") is " + truth[k] + " in the save");
    }

    private static bool Kept(WorldModel w, int keep) { return MemoryShelf.For(w)[keep].Kept; }

    /// <summary>Solves the current board with real rotations, then keeps the village choice.</summary>
    private static void Finish(WorldModel world, VillageChoice choice)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int i = 0; i < board.CellCount; i++)
            while (world.Rotations[i] != board.Solution[i]) world.Rotate(i);
        Expect(world.Choose(choice), "chapter " + world.Round + " is finished and kept");
    }

    private static string Parcel(WorldModel sender, string from, string letter, ParcelGift gift, int value, string nonce)
    {
        ParcelSendResult r = sender.SendParcel(from, letter, gift, value, nonce);
        Expect(r.Ok, "a parcel is sent (" + r.Error + ")");
        return r.Text;
    }

    private static void Receive(WorldModel receiver, string text, string step)
    {
        ParcelOpenResult open = receiver.Open(text);
        Expect(open.Ok, step + ": the parcel opens");
    }

    /// <summary>The shelf reads the same after a save and a restore, keepsake by keepsake.</summary>
    private static void ShelfSurvivesSaveAndRestore(WorldModel w, string step)
    {
        Keepsake[] before = MemoryShelf.For(w);
        Expect(WorldModel.TryRestore(w.Export(), out WorldModel back), step + ": the garden restores from its save");
        Keepsake[] after = MemoryShelf.For(back);
        Expect(after.Length == before.Length, step + ": the restored shelf has the same length");
        for (int k = 0; k < before.Length; k++)
            Expect(after[k].Art == before[k].Art && after[k].Label == before[k].Label && after[k].Kept == before[k].Kept,
                step + ": keepsake " + k + " is identical after restore");
        Verify(back, step + " restored");
    }
}
