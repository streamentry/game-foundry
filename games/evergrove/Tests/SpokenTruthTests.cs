using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Neighbours name only things in this garden. Built from deterministic worlds driven only through
/// public WorldModel transitions (solve boards, Choose, ReconsiderLatestChoice, SolveTree, Buy,
/// SolveBought, MarkTogether, ReceiveNeighbourCutting). For every world, every line the village can
/// speak (NeighbourNotice.Line and ThanksFor for each neighbour, GardenPostcard.Build, and
/// Almanac.KeeperLine for each owned item) must avoid every catalogue name the player does not own.
/// </summary>
internal static class SpokenTruthTests
{
    private static int assertions;

    private const int Worlds = 48;
    private static readonly int[] Stages = { 0, 1, 3, 6, 12 };
    private static readonly Dictionary<string, Regex> NamePatterns = new Dictionary<string, Regex>(StringComparer.Ordinal);

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SpokenTruthTests failed: " + message);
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

        var catalogue = new List<string>();
        var seen = new HashSet<string>(StringComparer.Ordinal);
        foreach (VillageChoice family in new[] { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers })
        {
            int count = GardenCatalog.CountOf(family);
            for (int i = 0; i < count; i++)
                if (seen.Add(GardenCatalog.Get(family, i).Name)) catalogue.Add(GardenCatalog.Get(family, i).Name);
        }
        for (int kind = 0; kind < Nursery.Kinds; kind++)
            if (seen.Add(Nursery.Item(kind).Name)) catalogue.Add(Nursery.Item(kind).Name);
        catalogue.Sort(StringComparer.Ordinal);
        Expect(catalogue.Count > 100, "the catalogue has every item name");

        int checkedNames = 0;
        int skippedNames = 0;
        int ownedItems = 0;
        int boughtTotal = 0;
        int giftTotal = 0;
        int togetherTotal = 0;

        for (int seed = 1; seed <= Worlds; seed++)
        {
            int chapters = Stages[seed % Stages.Length];
            var rng = new Rng((uint)seed * 0x9E3779B9u);
            WorldModel world = BuildWorld(seed, chapters, rng);

            List<GardenItem> owned = OwnedItems(world);
            var ownedNames = new HashSet<string>(StringComparer.Ordinal);
            foreach (GardenItem item in owned) ownedNames.Add(item.Name);
            ownedItems += owned.Count;
            boughtTotal += world.BoughtCount;
            giftTotal += world.Gifts.Length;
            togetherTotal += world.TogetherCount;

            string spoken = SpokenText(world, owned);
            Expect(spoken.Length > 0, "the village speaks in world " + seed);

            // Positive control: a keeper's line about an owned item names that item, so the matcher
            // would catch a false mention of it too.
            foreach (GardenItem item in owned)
                Expect(Mentions(Almanac.KeeperLine(item, world), item.Name),
                    "keeper line names its own item " + item.Name + " in world " + seed);

            foreach (string name in catalogue)
            {
                if (ownedNames.Contains(name)) continue;
                // Skip: a name that is part of an owned name ("tree" inside "oak tree") cannot be told
                // apart in text, because the owned name legitimately contains it.
                if (IsPartOfOwned(name, ownedNames)) { skippedNames++; continue; }
                checkedNames++;
                Expect(!Mentions(spoken, name), "unowned '" + name + "' is spoken in world " + seed + ":\n" + spoken);
            }
        }

        // Non-vacuity: the worlds really own things, bought, gifted, solved together and chosen.
        Expect(ownedItems > 100, "the worlds own many items");
        Expect(boughtTotal > 0, "some worlds buy from the nursery");
        Expect(giftTotal > 0, "some worlds take a neighbour's cutting");
        Expect(togetherTotal > 0, "some worlds solve things together");
        Expect(checkedNames > 1000, "many unowned names were checked");

        Console.WriteLine("SpokenTruthTests: " + assertions + " assertions");
        return assertions;
    }

    /// <summary>
    /// Stage chosen by seed: fresh, after 1, 3, 6 or 12 chapters. Choices vary by a seeded pattern, a
    /// reconsidered choice, nursery purchases, neighbour cuttings and together marks come in on some seeds.
    /// </summary>
    private static WorldModel BuildWorld(int seed, int chapters, Rng rng)
    {
        int garden = seed * 7 % 60;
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
            // Solving the grown thing's puzzle earns seeds for the nursery; some are solved together.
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

        if (seed % 4 == 0)
        {
            world.ReceiveNeighbourCutting(rng.Below(Nursery.Kinds));
            world.ReceiveNeighbourCutting(rng.Below(Nursery.Kinds));
        }
        return world;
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

    /// <summary>The items the save really holds: grown choices, bought plants and neighbours' cuttings.</summary>
    private static List<GardenItem> OwnedItems(WorldModel world)
    {
        var items = new List<GardenItem>();
        int[] choices = world.Choices;
        for (int i = 0; i < choices.Length; i++)
            items.Add(GardenCatalog.For(world.Garden, Math.Min(i, GardenCatalog.ChaptersPerGarden - 1), (VillageChoice)choices[i]));
        int[] bought = world.Bought;
        for (int k = 0; k * 2 < bought.Length; k++)
            items.Add(Nursery.Item(bought[k * 2]));
        // A neighbour's cutting is real in this save (it sits in the basket), so it may be named.
        foreach (int kind in world.Gifts)
            items.Add(Nursery.Item(kind));
        return items;
    }

    /// <summary>Every line the village can speak for this world, joined.</summary>
    private static string SpokenText(WorldModel world, List<GardenItem> owned)
    {
        var lines = new List<string>();
        for (int villager = 0; villager < WorldModel.Neighbours; villager++)
        {
            string line = NeighbourNotice.Line(villager, world);
            if (!string.IsNullOrEmpty(line)) lines.Add(line);
            string thanks = NeighbourNotice.ThanksFor(villager, world);
            if (!string.IsNullOrEmpty(thanks)) lines.Add(thanks);
        }
        lines.Add(GardenPostcard.Build(world, "Stream 1 / 12"));
        foreach (GardenItem item in owned)
            lines.Add(Almanac.KeeperLine(item, world));
        return string.Join("\n", lines);
    }

    private static bool IsPartOfOwned(string name, HashSet<string> ownedNames)
    {
        foreach (string owned in ownedNames)
            if (owned != name && owned.IndexOf(name, StringComparison.Ordinal) >= 0) return true;
        return false;
    }

    /// <summary>True when the name appears as a whole word, ignoring case.</summary>
    private static bool Mentions(string text, string name)
    {
        Regex pattern;
        if (!NamePatterns.TryGetValue(name, out pattern))
        {
            pattern = new Regex(@"(?<![A-Za-z])" + Regex.Escape(name) + @"(?![A-Za-z])",
                RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
            NamePatterns[name] = pattern;
        }
        return pattern.IsMatch(text);
    }
}
