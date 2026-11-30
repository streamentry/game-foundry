using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1201, idea 2: "An old garden tells only true lines after an update".
/// Legacy v1, v2 and v3 snapshots, in the same shape the existing migration tests restore, are migrated
/// to v4 through WorldModel.TryRestore. Each migrated world is checked with the truth rules of
/// JournalTruthTests and SpokenTruthTests: every village, thing, nursery, planting, neighbour, postcard
/// and keeper line names only items the save owns, and says "together" or "puzzle" only where the save
/// marks it. Some worlds are then advanced one to three chapters through real transitions and checked
/// again. Every stage also round-trips through Export and TryRestore and must speak identical lines.
/// A false line is printed with its world (version, round, choices) and fails the Expect; production
/// code is not changed here.
/// </summary>
internal static class MigratedTruthTests
{
    private static int assertions;
    private static int namesChecked;
    private static int togetherSaid;
    private static int puzzleSaid;
    private static int nurserySaid;
    private static int plantingSaid;
    private static readonly Dictionary<string, Regex> NamePatterns = new Dictionary<string, Regex>(StringComparer.Ordinal);

    private sealed class Line
    {
        public string Source;
        public string Text;
    }

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("MigratedTruthTests failed: " + message);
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
        namesChecked = togetherSaid = puzzleSaid = nurserySaid = plantingSaid = 0;

        List<string> catalogue = Catalogue();
        Expect(catalogue.Count > 100, "the catalogue has every item name");

        int[] perVersion = new int[4];
        int worlds = 0;
        int linesChecked = 0;
        int advanced = 0;

        for (int version = 1; version <= 3; version++)
        {
            foreach (int round in RoundsFor(version))
            {
                var rng = new Rng((uint)(version * 1009 + round * 97 + 7));
                string label = "v" + version + " round " + round;

                WorldSnapshot snapshot = LegacySnapshot(version, round, rng);
                WorldModel world;
                Expect(WorldModel.TryRestore(snapshot, out world) && world.Round == round && !world.Completed,
                    label + " legacy snapshot restores");
                Expect(world.Export().version == WorldModel.Version, label + " migrates to v4");
                perVersion[version]++;
                worlds++;

                linesChecked += CheckStage(catalogue, world, version, "migrated");
                RoundTrip(world, version, "migrated");

                if ((version + round) % 2 == 0)
                {
                    int chapters = 1 + round % 3;
                    Advance(world, rng, chapters);
                    advanced++;
                    linesChecked += CheckStage(catalogue, world, version, "advanced");
                    RoundTrip(world, version, "advanced");
                }
            }
        }

        // Non-vacuity: the migrated worlds really speak about owned things and recorded solves.
        Expect(worlds >= 12, "at least twelve migrated worlds were built");
        Expect(perVersion[1] > 0 && perVersion[2] > 0 && perVersion[3] > 0, "every legacy version is covered");
        Expect(advanced >= 6, "several migrated worlds advanced through real transitions");
        Expect(linesChecked > 300, "many lines were checked");
        Expect(namesChecked > 5000, "many unowned names were checked");
        Expect(togetherSaid > 0 && puzzleSaid > 0, "some captions say together and puzzle on recorded solves");

        Console.WriteLine("MigratedTruth: " + worlds + " worlds (v1 " + perVersion[1] + ", v2 " + perVersion[2] +
            ", v3 " + perVersion[3] + "), " + linesChecked + " lines checked, 0 false");
        return assertions;
    }

    private static int[] RoundsFor(int version)
    {
        switch (version)
        {
            case 1: return new[] { 0, 1, 2, 3, 5 };
            case 2: return new[] { 1, 2, 3, 4, 5 };
            default: return new[] { 0, 1, 2, 4, 5 };
        }
    }

    /// <summary>
    /// A legacy snapshot with round-many choices, the board of that round and variant, and on half the
    /// seeds a partly solved board. v3 keeps the ecological variant the latest choice leads to.
    /// </summary>
    private static WorldSnapshot LegacySnapshot(int version, int round, Rng rng)
    {
        var choices = new int[round];
        for (int i = 0; i < round; i++) choices[i] = rng.Below(3);

        int variant = version == 3 && round > 0
            ? ReactiveWatercourses.VariantAfterChoice((VillageChoice)choices[round - 1])
            : 0;
        Puzzle board = ReactiveWatercourses.ForChapter(round, variant);
        int[] rotations = (int[])board.Initial.Clone();
        if (rng.Below(2) == 0)
            for (int i = 0; i < rotations.Length / 2; i++)
                if (!board.IsAnchored(i)) rotations[i] = board.Solution[i];

        return new WorldSnapshot {
            version = version, mode = "living", round = round, solved = false,
            rotations = rotations, previous = Array.Empty<int>(), choices = choices,
            boardVariant = variant, garden = (version * 7 + round * 5) % 60
        };
    }

    /// <summary>Advance by real transitions: solve each board, Choose, then tree, togetherness, basket and nursery.</summary>
    private static void Advance(WorldModel world, Rng rng, int chapters)
    {
        int target = world.Round + chapters;
        while (world.Round < target)
        {
            SolveBoard(world);
            Expect(world.Choose((VillageChoice)rng.Below(3)), "an advanced chapter is accepted at round " + world.Round);
            int item = world.Choices.Length - 1;
            world.SolveTree(item, 0);
            if (rng.Below(2) == 0) world.MarkTogether(item);
            if (rng.Below(3) == 0) world.Plant(rng.Below(world.Choices.Length), 1 + rng.Below(60));
            if (rng.Below(2) == 0)
            {
                int kind = world.NurseryStock(rng.Below(Nursery.Slots));
                if (world.Buy(kind, 1 + rng.Below(60)))
                {
                    int k = world.BoughtCount - 1;
                    world.SolveBought(k, 0);
                    if (rng.Below(2) == 0) world.MarkTogether(WorldModel.BoughtBase + k);
                }
            }
            if (rng.Below(3) == 0) world.ReceiveNeighbourCutting(rng.Below(Nursery.Kinds));
        }
        Expect(world.Round == target, "advanced world reaches round " + target);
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

    private static void Buy(WorldModel world, Rng rng)
    {
        int kind = world.NurseryStock(rng.Below(Nursery.Slots));
        if (!world.Buy(kind, 1 + rng.Below(60))) return;
        int k = world.BoughtCount - 1;
        world.SolveBought(k, 0);
        if (rng.Below(2) == 0) world.MarkTogether(WorldModel.BoughtBase + k);
    }

    /// <summary>Export, restore, and require the restored world to speak exactly the same lines.</summary>
    private static void RoundTrip(WorldModel world, int version, string stage)
    {
        WorldModel restored;
        string where = Describe(world, version, stage);
        Expect(WorldModel.TryRestore(world.Export(), out restored), where + " exports and restores");
        Expect(restored.Round == world.Round && restored.Choices.Length == world.Choices.Length,
            where + " restores the same round and choices");

        List<Line> before = Speak(world, where);
        List<Line> after = Speak(restored, where);
        Expect(before.Count == after.Count, where + " restores the same number of lines");
        for (int i = 0; i < before.Count; i++)
            Expect(before[i].Text == after[i].Text,
                where + " restores a different line from " + before[i].Source + ": " + before[i].Text + " vs " + after[i].Text);
    }

    /// <summary>Checks every spoken line of one stage against the owned items and the recorded solves.</summary>
    private static int CheckStage(List<string> catalogue, WorldModel world, int version, string stage)
    {
        string where = Describe(world, version, stage);
        List<Line> lines = Speak(world, where);
        HashSet<string> owned = OwnedNames(world);

        int falseLines = 0;
        foreach (Line line in lines)
        {
            foreach (string name in catalogue)
            {
                if (owned.Contains(name) || IsPartOfOwned(name, owned)) continue;
                namesChecked++;
                if (!Mentions(line.Text, name)) continue;
                falseLines++;
                Console.WriteLine("FALSE LINE: " + where + " source=" + line.Source +
                    " unowned=\"" + name + "\": " + line.Text);
            }
        }
        Expect(falseLines == 0, where + " speaks an unowned item name (" + falseLines + " false lines, see FALSE LINE above)");
        return lines.Count;
    }

    /// <summary>Every line the village can speak for this world. Also enforces the together and puzzle rules.</summary>
    private static List<Line> Speak(WorldModel world, string where)
    {
        var lines = new List<Line>();
        Add(lines, "journal", VillageStory.Journal(world));
        Add(lines, "memory", VillageStory.Memory(world));
        Add(lines, "memory event", VillageStory.MemoryEvent(world));
        Add(lines, "ending", VillageStory.Ending(world));
        Add(lines, "consequence", VillageStory.Consequence(world));
        Add(lines, "chapter prompt", VillageStory.ChapterPrompt(world));

        // Chosen things: "together" only when solved together, "puzzle" only when its puzzle is finished.
        int[] choices = world.Choices;
        for (int i = 0; i < choices.Length; i++)
        {
            string text = ThingStory.For(world, i, ChoiceItem(world, i).Name);
            bool says = Has(text, "together");
            Expect(!says || world.SolvedTogether(i), where + " a caption says together only when solved together (choice " + i + "): " + text);
            if (says) togetherSaid++;
            says = Has(text, "puzzle");
            Expect(!says || world.TreeSolved(i), where + " a caption says puzzle only when its puzzle is finished (choice " + i + "): " + text);
            if (says) puzzleSaid++;
            Add(lines, "thing " + i, text);
        }

        // Nursery plants: "together" only after both the grown puzzle and the together mark.
        int[] bought = world.Bought;
        for (int k = 0; k * 2 < bought.Length; k++)
        {
            string text = ThingStory.ForNursery(world, k, Nursery.Item(bought[k * 2]).Name);
            bool says = Has(text, "together");
            Expect(!says || (world.SolvedTogether(WorldModel.BoughtBase + k) && world.BoughtSolved(k)),
                where + " a nursery caption says together only when solved together (bought " + k + "): " + text);
            if (says) nurserySaid++;
            Add(lines, "nursery " + k, text);
        }

        // Basket plantings name the chosen thing they came from.
        int[] planted = world.Plantings;
        for (int k = 0; k * 2 + 1 < planted.Length; k++)
        {
            string text = ThingStory.ForPlanting(world, k, ChoiceItem(world, planted[k * 2]).Name);
            if (text.Length > 0) plantingSaid++;
            Add(lines, "planting " + k, text);
        }

        for (int villager = 0; villager < WorldModel.Neighbours; villager++)
        {
            Add(lines, "neighbour " + villager, NeighbourNotice.Line(villager, world));
            Add(lines, "thanks " + villager, NeighbourNotice.ThanksFor(villager, world));
            NeighbourWish wish = NeighbourWish.For(world, villager);
            if (wish != null)
            {
                Add(lines, "wish hope " + villager, wish.Hope);
                Add(lines, "wish thanks " + villager, wish.Thanks);
            }
        }
        Add(lines, "postcard", GardenPostcard.Build(world, "Stream 1 / 12"));

        foreach (GardenItem item in OwnedItems(world))
            Add(lines, "keeper " + item.Name, Almanac.KeeperLine(item, world));
        return lines;
    }

    private static void Add(List<Line> lines, string source, string text)
    {
        if (!string.IsNullOrEmpty(text)) lines.Add(new Line { Source = source, Text = text });
    }

    private static void Add(List<Line> lines, string source, string[] texts)
    {
        foreach (string text in texts) Add(lines, source, text);
    }

    private static string Describe(WorldModel world, int version, string stage)
    {
        var parts = new List<string>();
        foreach (int choice in world.Choices) parts.Add(((VillageChoice)choice).ToString());
        return "world v" + version + " round " + world.Round + " " + stage + " choices=[" + string.Join(", ", parts) + "]";
    }

    private static List<string> Catalogue()
    {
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
        return catalogue;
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
        // A neighbour's cutting is real in this save (it sits in the basket), so it may be named.
        foreach (int kind in world.Gifts)
            items.Add(Nursery.Item(kind));
        return items;
    }

    private static HashSet<string> OwnedNames(WorldModel world)
    {
        var names = new HashSet<string>(StringComparer.Ordinal);
        foreach (GardenItem item in OwnedItems(world)) names.Add(item.Name);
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
