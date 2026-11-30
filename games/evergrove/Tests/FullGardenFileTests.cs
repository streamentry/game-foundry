using System;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-2001 idea 5: a garden played for years still fits in its file.
/// Builds the fullest garden the public WorldModel API reaches: all 12 chapters with every choice made,
/// every grown and bought thing solved, 100000 days played, river replays pushed to MaxRiverReplays,
/// then exports it, checks it fits in 25% of MaxImportBytes, imports it back and re-exports it byte for byte.
/// Reached maximum: DaysPlayed (MaxDaysPlayed), RiverReplays (MaxRiverReplays), replays paid on one day
/// (MaxReplaysPaid, by a burst of replays on the last day), bought plants (MaxBought), plantings (MaxPlantings),
/// together marks (MaxTogether), parcel ids (MaxParcelIds), letters (MaxLetters), lanterns (MaxLanterns),
/// gifts (MaxGifts), decorations (MaxDecor), ledger lines (MaxLedger), larder shelves (MaxShelves),
/// the garden name (MaxGardenNameLength), and a 280-character letter (MaxLetterLength).
/// Not reached: helped (MaxHelped 50), because each grown thing holds one entry and the story has only 12 things;
/// undo history (UndoLimit 10 boards), because a finished story has no open board to undo; seeds (MaxSeeds 9999999),
/// since replays earn at most 11 seeds a day, about 1.1 million over 100000 days, well below the cap; fruit given to neighbours (100000 per villager),
/// because fruit only comes in a few per day.
/// </summary>
internal static class FullGardenFileTests
{
    private const string Stamp = "2026-11-30T00:00:00Z";
    private const int ReplaysPerDay = WorldModel.MaxRiverReplays / WorldModel.MaxDaysPlayed;
    private const int LetterLimit = 280;
    private static readonly DateTime FirstDay = new DateTime(2026, 1, 1);
    private static readonly string[] Relatives = { "Mira", "Orin", "Fen" };
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("FullGardenFileTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        WorldModel world = FinishedStory();
        SolveGrownThings(world);
        LiveEveryDay(world);
        BuildTheRest(world);
        ReceiveParcels(world);

        Expect(world.Completed && world.Choices.Length == PuzzleCatalog.Count, "the story is finished with every choice made");
        Expect(world.DaysPlayed == WorldModel.MaxDaysPlayed, "days played reach MaxDaysPlayed");
        Expect(world.RiverReplays == WorldModel.MaxRiverReplays, "river replays reach MaxRiverReplays");
        Expect(world.BoughtCount == WorldModel.MaxBought, "bought plants reach MaxBought");
        Expect(world.PlantingCount == WorldModel.MaxPlantings, "plantings reach MaxPlantings");
        Expect(world.TogetherCount == WorldModel.MaxTogether, "together marks reach MaxTogether");
        Expect(world.DecorCount == WorldModel.MaxDecor, "decorations reach MaxDecor");
        Expect(world.Gifts.Length == WorldModel.MaxGifts, "basket gifts reach MaxGifts");
        Expect(world.Lanterns.Length == WorldModel.MaxLanterns, "lanterns reach MaxLanterns");
        Expect(world.Letters.Length == WorldModel.MaxLetters, "kept letters reach MaxLetters");
        Expect(world.LarderShelves == WorldModel.MaxShelves, "larder shelves reach MaxShelves");
        Expect(world.GardenName.Length > 0, "the garden has a name");

        string text = GardenTransfer.Export(world, Stamp);
        int bytes = Encoding.UTF8.GetByteCount(text);
        Expect(bytes <= GardenTransfer.MaxImportBytes / 4, "the fullest garden file fits in 25% of MaxImportBytes");
        Expect(GardenTransfer.Export(world, Stamp) == text, "export is deterministic with a fixed timestamp");
        Expect(bytes <= EarlyWarningBytes, "the fullest garden file is " + bytes + " bytes; it measured 12865 on "
            + "2026-11-30 and has grown past the " + EarlyWarningBytes + "-byte early warning");

        bool ok = GardenTransfer.TryImport(text, out WorldModel restored, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && restored != null, "the fullest garden file imports, error " + error);
        Expect(KeySummary(restored) == KeySummary(world), "the imported garden says the same as the original");
        Expect(GardenTransfer.Export(restored, Stamp) == text, "the imported garden re-exports byte for byte");

        return assertions;
    }

    // Measured with Export(world, Stamp) on the fullest garden above: 12865 bytes (1.23% of the cap) on
    // 2026-11-30. A ceiling, not an exact pin, so ordinary save additions don't fail it; growing past
    // 32 KiB (about 2.5 times today) is worth a look long before the 25% headroom is at risk.
    private const int EarlyWarningBytes = 32 * 1024;

    // 1. Every chapter: solve the board, then make one of the three choices (all three are used).
    private static WorldModel FinishedStory()
    {
        WorldModel world = WorldModel.New(PlayMode.Living, 7);
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            SolveBoard(world);
            Expect(world.Choose((VillageChoice)(chapter % 3)), "chapter choice is accepted");
        }
        return world;
    }

    // 2. Every grown thing is solved once, which pays its first reward and fills the fruit.
    private static void SolveGrownThings(WorldModel world)
    {
        for (int i = 0; i < world.Choices.Length; i++) world.SolveTree(i, 0);
        Expect(world.PuzzlesSolved == PuzzleCatalog.Count, "every grown thing is solved");
    }

    // 3. One day per step, 100000 days in all: each day counts once, gets eight replays of the first thing,
    // and every tenth day buys every plant the seeds and nursery allow (each bought plant is solved at once,
    // so the garden always holds nothing new to solve and its replays open the river).
    private static void LiveEveryDay(WorldModel world)
    {
        int lastDay = 0;
        for (int n = 0; n < WorldModel.MaxDaysPlayed; n++)
        {
            DateTime date = FirstDay.AddDays(n);
            int today = Yyyymmdd(date);
            lastDay = today;
            world.MarkPlayed(today);
            for (int r = 0; r < ReplaysPerDay; r++) world.SolveTree(0, today);
            if (n % 10 == 0) BuyWhatWeCan(world, today);
            if (n % 7 == 0) SellAndTrade(world, today);
            if (n % 3 == 0) MakeJam(world);
        }
        // A burst of replays on the last day drives the per-day counter to MaxReplaysPaid.
        for (int r = 0; r < WorldModel.MaxReplaysPaid; r++) world.SolveTree(0, lastDay);
        Expect(world.DaysPlayed == WorldModel.MaxDaysPlayed, "every day in the run is counted");
    }

    // 4. The rest: the remaining plants and shelves, togetherness, basket gifts, plantings, placements, decor, name.
    private static void BuildTheRest(WorldModel world)
    {
        int lastDay = Yyyymmdd(FirstDay.AddDays(WorldModel.MaxDaysPlayed - 1));
        for (int attempt = 0; attempt < 50 && world.BoughtCount < WorldModel.MaxBought; attempt++)
            BuyWhatWeCan(world, lastDay);
        Expect(world.BoughtCount == WorldModel.MaxBought, "the nursery fills to MaxBought");
        Expect(world.PuzzlesSolved == PuzzleCatalog.Count + world.BoughtCount, "every bought plant is solved");

        while (world.NextShelfPrice > 0 && world.Seeds >= world.NextShelfPrice) Expect(world.BuyShelf(), "a shelf is bought");

        for (int i = 0; i < world.Choices.Length; i++) Expect(world.MarkTogether(i), "a grown thing is solved together");
        for (int k = 0; k < world.BoughtCount && world.TogetherCount < WorldModel.MaxTogether; k++)
            world.MarkTogether(WorldModel.BoughtBase + k);

        for (int i = 0; i < WorldModel.MaxGifts; i++)
            Expect(world.ReceiveNeighbourCutting(i % Nursery.Kinds), "a neighbour cutting is taken into the basket");

        for (int k = 0; k < WorldModel.MaxPlantings; k++)
            Expect(world.Plant(k % world.Choices.Length, 5000 + k), "a planting is set down");

        for (int i = 0; i < world.Choices.Length; i++)
            Expect(world.PlaceAt(i, 9000 + i), "a story thing is placed");

        GardenMap map = FullMap();
        for (int cell = 0; cell < 12 * 15 && world.DecorCount < WorldModel.MaxDecor; cell++)
            world.PlaceDecor((Decoration)(world.DecorCount % 4), cell, map);
        Expect(world.DecorCount == WorldModel.MaxDecor, "decorations fill to MaxDecor on free land");

        Expect(world.SetGardenName("Evergrove Lane Orchard"), "the garden takes a 22-character name");
    }

    // 5. Parcels from a relative's garden: help for every grown thing, a lantern from each relative, and
    // 176 letters, the first of them 280 characters long. That is 200 parcels, filling parcelIds exactly.
    private static void ReceiveParcels(WorldModel world)
    {
        WorldModel sender = WorldModel.New(PlayMode.Living, 3);
        string firstId = null;
        for (int item = 0; item < PuzzleCatalog.Count; item++)
        {
            ParcelOpenResult opened = Open(world, sender, Relatives[item % Relatives.Length], "Thank you for the help.",
                ParcelGift.Help, item, "help" + item, 0);
            if (firstId == null) firstId = opened.Contents.Id;
        }
        for (int i = 0; i < WorldModel.MaxLanterns; i++)
            Open(world, sender, Relatives[i % Relatives.Length], "A light for the path.", ParcelGift.Lantern, 0, "lantern" + i, 0);
        for (int n = 0; n < 200 - PuzzleCatalog.Count - WorldModel.MaxLanterns; n++)
        {
            string letter = n == 0 ? LongLetter() : "Dear family, day " + n + ", the garden is well.";
            Open(world, sender, Relatives[n % Relatives.Length], letter, ParcelGift.None, 0, "letter" + n, 1 + n % FamilyParcel.StampCount);
        }
        Expect(world.HasSeenParcel(firstId), "the first parcel is still remembered: parcelIds hold 200 entries");
        Expect(world.LetterStamps.Length == world.Letters.Length, "every kept letter has a stamp slot");
        Expect(world.Helped.Length == PuzzleCatalog.Count, "help is kept for every grown thing, one entry each");
    }

    private static ParcelOpenResult Open(WorldModel world, WorldModel sender, string from, string letter, ParcelGift gift,
                                         int value, string nonce, int stamp)
    {
        ParcelSendResult sent = sender.SendParcel(from, letter, gift, value, nonce, 0, 0, stamp);
        Expect(sent.Ok, "the relative sends parcel " + nonce);
        ParcelOpenResult opened = world.Open(sent.Text);
        Expect(opened.Ok, "the garden opens parcel " + nonce);
        return opened;
    }

    private static string LongLetter()
    {
        var sb = new StringBuilder();
        while (sb.Length < LetterLimit) sb.Append("Dear family, the river is calm and the garden is well. ");
        return sb.ToString(0, LetterLimit).TrimEnd();
    }

    private static void BuyWhatWeCan(WorldModel world, int day)
    {
        for (int slot = 0; slot < Nursery.Slots && world.BoughtCount < WorldModel.MaxBought; slot++)
        {
            int kind = world.NurseryStock(slot);
            if (kind < 0) continue;
            int k = world.BoughtCount;
            if (!world.Buy(kind, 1000 + k)) continue;
            world.SolveBought(k, day);
        }
        if (world.NextShelfPrice > 0 && world.Seeds >= world.NextShelfPrice) world.BuyShelf();
    }

    private static void SellAndTrade(WorldModel world, int day)
    {
        Season season = GardenSeason.For(world);
        int fruit = Math.Min(10, world.Fruit);
        if (fruit > 0) world.SellFruit(fruit, season, day);
        int jam = Math.Min(3, world.Jam);
        if (jam > 0) world.SellJam(jam, season, day);
        for (int t = 0; t < Market.TradeCount; t++) world.Trade(t, day);
    }

    private static void MakeJam(WorldModel world)
    {
        for (int k = 0; k < 4 && world.MakeJam(); k++) { }
    }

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

    // Every land cell of a 12 by 15 field; story things, plantings and bought plants are placed around it.
    private static GardenMap FullMap()
    {
        string[] rows = new string[15];
        for (int r = 0; r < rows.Length; r++) rows[r] = "............";
        return new GardenMap(12, 15, string.Concat(rows));
    }

    private static int Yyyymmdd(DateTime date)
    {
        return date.Year * 10000 + date.Month * 100 + date.Day;
    }

    // Everything a player sees about the garden: journal, ending, memory, compare line and the counts.
    private static string KeySummary(WorldModel world)
    {
        var sb = new StringBuilder();
        foreach (string line in VillageStory.Journal(world)) sb.Append(line).Append('\n');
        sb.Append(VillageStory.Ending(world)).Append('\n');
        sb.Append(VillageStory.Memory(world)).Append('\n');
        sb.Append(GardenCompare.Line("In the file", GardenCompare.Of(world))).Append('\n');
        sb.Append(world.Seeds).Append(' ').Append(world.PuzzlesSolved).Append(' ').Append(world.TogetherCount).Append(' ')
          .Append(world.RiverReplays).Append(' ').Append(world.DaysPlayed).Append(' ').Append(world.Fruit).Append(' ')
          .Append(world.Jam).Append(' ').Append(world.LarderShelves).Append(' ').Append(world.BoughtCount).Append(' ')
          .Append(world.PlantingCount).Append(' ').Append(world.DecorCount).Append(' ').Append(world.Ledger.Length);
        return sb.ToString();
    }
}
