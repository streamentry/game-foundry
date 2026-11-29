using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1601 idea 2: "A visitor says what brought it". CameFor must agree with
/// Welcomes, count what the save holds exactly as Welcomes does, and name a pairing only once the
/// garden has found it. Worlds are built through the real transitions (Choose, Rotate, Buy,
/// SolveTree, SolveBought, DiscoverPairing), the way WorldIdeasTests builds its gardens.
/// </summary>
internal static class VisitorCameForTests
{
    private static readonly string[] Words =
    {
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"
    };

    private static int checks;

    public static int Run()
    {
        checks = 0;
        var worlds = new List<(string Name, WorldModel World)>();

        WorldModel bare = Garden();
        worlds.Add(("bare", bare));
        worlds.Add(("puzzle only", WorldModel.New(PlayMode.PuzzleOnly)));
        worlds.Add(("one flower", Garden(VillageChoice.Flowers)));
        WorldModel threeFlowers = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        worlds.Add(("three flowers", threeFlowers));
        WorldModel fourFlowers = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        worlds.Add(("four flowers", fourFlowers));

        WorldModel twoTrees = Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree);
        Tend(twoTrees, 2);
        worlds.Add(("two tended trees", twoTrees));
        WorldModel threeTrees = Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree, VillageChoice.ShadeTree);
        Tend(threeTrees, 3);
        worlds.Add(("three tended trees", threeTrees));
        WorldModel untended = Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree);
        Tend(untended, 0);
        worlds.Add(("two untended trees", untended));

        WorldModel sheltered = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        Expect(sheltered.DiscoverPairing(Pairing.Sheltered) > 0, "setup: sheltered found");
        worlds.Add(("sheltered found", sheltered));

        WorldModel fourFound = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        foreach (Pairing p in new[] { Pairing.Sheltered, Pairing.ByTheWater, Pairing.FlowerBed, Pairing.Grove })
            fourFound.DiscoverPairing(p);
        worlds.Add(("four base pairings found", fourFound));

        WorldModel allFound = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        foreach (Pairing p in new[] { Pairing.Sheltered, Pairing.ByTheWater, Pairing.FlowerBed, Pairing.Grove, Pairing.Waterside })
            allFound.DiscoverPairing(p);
        worlds.Add(("waterside found too", allFound));

        WorldModel boughtFlowers = WithSeeds(1000);
        Expect(BuyFamily(boughtFlowers, VillageChoice.Flowers, 1) && BuyFamily(boughtFlowers, VillageChoice.Flowers, 2) && BuyFamily(boughtFlowers, VillageChoice.Flowers, 3), "setup: three bought flowers");
        worlds.Add(("bought flowers, no puzzle solved", boughtFlowers));

        WorldModel boughtTrees = WithSeeds(1000);
        Expect(BuyFamily(boughtTrees, VillageChoice.ShadeTree, 4) && BuyFamily(boughtTrees, VillageChoice.ShadeTree, 5), "setup: two bought trees");
        boughtTrees.SolveBought(0);
        boughtTrees.SolveBought(1);
        worlds.Add(("two bought trees solved", boughtTrees));

        int lines = 0;
        foreach (var (name, world) in worlds) lines += CheckWorld(name, world);

        // Exact lines for the counts the idea names.
        Expect(Visitors.CameFor(threeFlowers, Visitor.Bees) == "They came for the three flowers you grow.", "three flowers: bees say three");
        Expect(Visitors.CameFor(fourFlowers, Visitor.Bees) == "They came for the four flowers you grow.", "four flowers: bees say four");
        Expect(Visitors.CameFor(fourFlowers, Visitor.Butterflies) == "They came for the four flowers you grow.", "four flowers: butterflies say four");
        Expect(Visitors.CameFor(twoTrees, Visitor.Birds) == "They came for the two trees you tend.", "two tended trees: birds say two");
        Expect(Visitors.CameFor(threeTrees, Visitor.Birds) == "They came for the three trees you tend.", "three tended trees: birds say three");
        Expect(Visitors.CameFor(untended, Visitor.Birds) == null, "untended trees: no birds, no line");
        Expect(Visitors.CameFor(sheltered, Visitor.Hedgehog) == "It came for the flower you sheltered by a tree.", "sheltered: the hedgehog's line");
        Expect(Visitors.CameFor(sheltered, Visitor.Heron) == null, "sheltered only: no heron line");
        Expect(Visitors.CameFor(allFound, Visitor.Kingfisher) == "It came for your waterside flower.", "waterside found: the kingfisher's line");
        Expect(Visitors.CameFor(boughtFlowers, Visitor.Moths) == "They came when your garden began to grow.", "bought flowers, no puzzle: moths say the garden grew");
        Expect(Visitors.CameFor(bare, Visitor.Owl) == null, "bare garden: no owl line");

        Console.WriteLine("VisitorCameFor: " + worlds.Count + " worlds, " + lines + " welcomed lines checked, " + checks + " assertions");
        return checks;
    }

    /// <summary>Every visitor, in one world: the line exists exactly when welcomed, and says the true count.</summary>
    private static int CheckWorld(string name, WorldModel world)
    {
        int flowers = CountFlowers(world), trees = CountTrees(world);
        int lines = 0;
        foreach (Visitor visitor in Enum.GetValues(typeof(Visitor)))
        {
            string said = Visitors.CameFor(world, visitor);
            Expect((said != null) == Visitors.Welcomes(world, visitor), name + ": " + visitor + " has a line exactly when welcomed");
            if (said == null) continue;
            lines++;
            Expect(said.EndsWith("."), name + ": " + visitor + " ends with a full stop");
            Expect(!said.Contains("!"), name + ": " + visitor + " has no exclamation mark");
            Expect(said.Length < 70, name + ": " + visitor + " is under 70 characters");

            string expected;
            switch (visitor)
            {
                case Visitor.Bees:
                    expected = "They came for the " + Word(flowers) + " flowers you grow.";
                    break;
                case Visitor.Butterflies:
                    expected = flowers == 1 ? "They came for the flower you grow." : "They came for the " + Word(flowers) + " flowers you grow.";
                    break;
                case Visitor.Birds:
                    expected = "They came for the " + Word(trees) + " trees you tend.";
                    break;
                case Visitor.Heron:
                    Expect(world.HasPairing(Pairing.ByTheWater), name + ": the heron's line only once by-the-water is found");
                    expected = "It came for what you built by the water.";
                    break;
                case Visitor.Hedgehog:
                    Expect(world.HasPairing(Pairing.Sheltered), name + ": the hedgehog's line only once sheltered is found");
                    expected = "It came for the flower you sheltered by a tree.";
                    break;
                case Visitor.Owl:
                    Expect(world.HasPairing(Pairing.Grove), name + ": the owl's line only once the grove is found");
                    expected = "It came for your grove.";
                    break;
                case Visitor.Kingfisher:
                    Expect(world.HasPairing(Pairing.Waterside), name + ": the kingfisher's line only once waterside is found");
                    expected = "It came for your waterside flower.";
                    break;
                default: // Moths, Frogs
                    expected = world.PuzzlesSolved > 0
                        ? "They came when you brought the water back."
                        : "They came when your garden began to grow.";
                    break;
            }
            Expect(said == expected, name + ": " + visitor + " says \"" + expected + "\", got \"" + said + "\"");
        }
        return lines;
    }

    /// <summary>A welcome count made independently of Visitors, from the same save fields Welcomes reads.</summary>
    private static int CountFlowers(WorldModel world)
    {
        int n = 0;
        for (int i = 0; i < world.Choices.Length; i++)
            if (world.Choices[i] == (int)VillageChoice.Flowers) n++;
        for (int k = 0; k * 2 < world.Bought.Length; k++)
        {
            int kind = world.Bought[k * 2];
            if (kind >= 0 && kind < Nursery.Kinds && Nursery.Family(kind) == VillageChoice.Flowers) n++;
        }
        return n;
    }

    private static int CountTrees(WorldModel world)
    {
        int n = 0;
        for (int i = 0; i < world.Choices.Length; i++)
            if (world.Choices[i] == (int)VillageChoice.ShadeTree && world.TreeSolved(i)) n++;
        for (int k = 0; k * 2 < world.Bought.Length; k++)
        {
            int kind = world.Bought[k * 2];
            if (kind >= 0 && kind < Nursery.Kinds && Nursery.Family(kind) == VillageChoice.ShadeTree && world.BoughtSolved(k)) n++;
        }
        return n;
    }

    private static string Word(int n)
    {
        return n >= 1 && n <= 12 ? Words[n] : n.ToString();
    }

    /// <summary>A living garden with the given seeds, restored from a real save (as NurseryTests does).</summary>
    private static WorldModel WithSeeds(int seeds)
    {
        WorldSnapshot s = WorldModel.New(PlayMode.Living).Export();
        s.seeds = seeds;
        Expect(WorldModel.TryRestore(s, out WorldModel w), "a garden with " + seeds + " seeds restores");
        return w;
    }

    /// <summary>Buys whichever plant of <paramref name="family"/> the nursery offers now (only the offered kind can be bought).</summary>
    private static bool BuyFamily(WorldModel world, VillageChoice family, int cell)
    {
        for (int kind = 0; kind < Nursery.Kinds; kind++)
            if (Nursery.Family(kind) == family && world.Buy(kind, cell)) return true;
        return false;
    }

    /// <summary>A living garden with one choice per chapter, each made by solving that chapter's board first.</summary>
    private static WorldModel Garden(params VillageChoice[] picks)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        foreach (VillageChoice pick in picks)
        {
            var board = world.CurrentPuzzle;
            for (int i = 0; i < board.CellCount; i++)
                while (world.Rotations[i] != board.Solution[i]) world.Rotate(i);
            world.Choose(pick);
        }
        return world;
    }

    /// <summary>Tends the first <paramref name="trees"/> tree choices, and checks the count took.</summary>
    private static void Tend(WorldModel world, int trees)
    {
        int tended = 0;
        for (int i = 0; i < world.Choices.Length && tended < trees; i++)
        {
            if (world.Choices[i] != (int)VillageChoice.ShadeTree) continue;
            world.SolveTree(i);
            tended++;
        }
        Expect(CountTrees(world) == trees, "setup: " + trees + " trees tended");
    }

    private static void Expect(bool condition, string message)
    {
        checks++;
        if (!condition) throw new Exception("VisitorCameForTests failed: " + message);
    }
}
