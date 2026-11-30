using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// The journal and the caption lines name only things the save really holds. Built from the same
/// 48 deterministic worlds as SpokenTruthTests (a different seed mix, so the worlds differ a little),
/// driven only through public WorldModel transitions. Every village journal, memory, ending and
/// caption line, plus ThingStory captions for each chosen thing, nursery plant and basket planting,
/// must avoid every catalogue name the player does not own. Captions say "together" and
/// "puzzle" only for recorded solves.
/// </summary>
internal static class JournalTruthTests
{
    private static int assertions;

    private const int Worlds = 48;
    private static readonly int[] Stages = { 0, 1, 3, 6, 12 };
    private static readonly Dictionary<string, Regex> NamePatterns = new Dictionary<string, Regex>(StringComparer.Ordinal);

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("JournalTruthTests failed: " + message);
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

        int linesChecked = 0;
        int namesChecked = 0;
        int togetherCaptions = 0;
        int puzzleCaptions = 0;
        int plantingCaptions = 0;
        int nurseryCaptions = 0;

        for (int seed = 1; seed <= Worlds; seed++)
        {
            int chapters = Stages[seed % Stages.Length];
            var rng = new Rng((uint)seed * 0x85EBCA6Bu);
            WorldModel world = BuildWorld(seed, chapters, rng);

            var ownedNames = OwnedNames(world);
            var lines = new List<string>();
            lines.AddRange(VillageStory.Journal(world));
            lines.Add(VillageStory.Memory(world));
            lines.Add(VillageStory.MemoryEvent(world));
            lines.Add(VillageStory.Ending(world));
            lines.Add(VillageStory.Consequence(world));
            lines.Add(VillageStory.ChapterPrompt(world));

            // Chosen things: the caption names the item the app shows for that choice.
            int[] choices = world.Choices;
            for (int i = 0; i < choices.Length; i++)
            {
                string line = ThingStory.For(world, i, ChoiceItem(world, i).Name);
                string where = " (choice " + i + " in world " + seed + ")";
                bool says = Has(line, "together");
                Expect(!says || world.SolvedTogether(i), "a caption says together only when solved together" + where + ": " + line);
                if (says) togetherCaptions++;
                says = Has(line, "puzzle");
                Expect(!says || world.TreeSolved(i), "a caption says puzzle only when its puzzle is finished" + where + ": " + line);
                if (says) puzzleCaptions++;
                lines.Add(line);
            }

            // Nursery plants: "together" only after both the grown puzzle and the together mark.
            int[] bought = world.Bought;
            for (int k = 0; k < world.BoughtCount; k++)
            {
                string line = ThingStory.ForNursery(world, k, Nursery.Item(bought[k * 2]).Name);
                string where = " (bought " + k + " in world " + seed + ")";
                bool says = Has(line, "together");
                Expect(!says || (world.SolvedTogether(WorldModel.BoughtBase + k) && world.BoughtSolved(k)),
                    "a nursery caption says together only when solved together" + where + ": " + line);
                if (says) nurseryCaptions++;
                lines.Add(line);
            }

            // Basket plantings: the source name is the chosen thing the planting came from.
            int[] planted = world.Plantings;
            for (int k = 0; k * 2 + 1 < planted.Length; k++)
            {
                string line = ThingStory.ForPlanting(world, k, ChoiceItem(world, planted[k * 2]).Name);
                if (line.Length > 0) plantingCaptions++;
                lines.Add(line);
            }

            // No line may name an unowned catalogue item (names inside an owned name are skipped).
            foreach (string line in lines)
            {
                linesChecked++;
                foreach (string name in catalogue)
                {
                    if (ownedNames.Contains(name) || IsPartOfOwned(name, ownedNames)) continue;
                    namesChecked++;
                    string named = Mentions(line, name) ? name : null;
                    Expect(named == null, "unowned '" + named + "' is named in world " + seed + ": " + line);
                }
            }
        }

        Console.WriteLine("JournalTruthTests: " + Worlds + " worlds, " + linesChecked + " lines, " +
            namesChecked + " name checks, " + assertions + " assertions");

        // Non-vacuity: the lines really say things about owned items and recorded solves.
        Expect(linesChecked > 500, "many lines were checked");
        Expect(namesChecked > 10000, "many unowned names were checked");
        Expect(togetherCaptions > 0, "some chosen things say they were solved together");
        Expect(puzzleCaptions > 0, "some chosen things say their puzzle was finished");
        Expect(nurseryCaptions > 0, "some nursery plants are captioned");
        Expect(plantingCaptions > 0, "some basket plantings are captioned");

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

        // Basket plantings of chosen things, on some seeds, through the public Plant transition.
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

    /// <summary>Names of the items the save really holds: grown choices, bought plants and neighbours' cuttings.</summary>
    private static HashSet<string> OwnedNames(WorldModel world)
    {
        var names = new HashSet<string>(StringComparer.Ordinal);
        int[] choices = world.Choices;
        for (int i = 0; i < choices.Length; i++)
            names.Add(ChoiceItem(world, i).Name);
        int[] bought = world.Bought;
        for (int k = 0; k * 2 < bought.Length; k++)
            names.Add(Nursery.Item(bought[k * 2]).Name);
        // A neighbour's cutting is real in this save (it sits in the basket), so it may be named.
        foreach (int kind in world.Gifts)
            names.Add(Nursery.Item(kind).Name);
        return names;
    }

    private static bool IsPartOfOwned(string name, HashSet<string> ownedNames)
    {
        foreach (string owned in ownedNames)
            if (owned != name && owned.IndexOf(name, StringComparison.Ordinal) >= 0) return true;
        return false;
    }

    private static bool Has(string text, string word)
    {
        return text.IndexOf(word, StringComparison.Ordinal) >= 0;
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
