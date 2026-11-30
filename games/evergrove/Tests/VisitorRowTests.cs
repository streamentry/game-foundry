using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1601 idea 5: "Not seen yet, in words". Visitors.Row must say an unseen
/// visitor is not yet seen, say why a seen one came, never use pressure words, and stay null-safe.
/// Worlds are built through the real transitions, as VisitorCameForTests builds them.
/// </summary>
internal static class VisitorRowTests
{
    private static readonly Regex Pressure = new Regex(
        @"\b(still|missing|collect|complete|hurry|don't|yet to)\b",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    private static int checks;

    public static int Run()
    {
        checks = 0;
        var worlds = new List<(string Name, WorldModel World)>();
        worlds.Add(("null world", null));
        worlds.Add(("puzzle only", WorldModel.New(PlayMode.PuzzleOnly)));
        worlds.Add(("bare", Garden()));
        worlds.Add(("four flowers", Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers)));

        WorldModel twoTrees = Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree);
        Tend(twoTrees, 2);
        worlds.Add(("two tended trees", twoTrees));

        WorldModel found = Garden(VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers, VillageChoice.Flowers);
        foreach (Pairing p in new[] { Pairing.Sheltered, Pairing.ByTheWater, Pairing.FlowerBed, Pairing.Grove, Pairing.Waterside })
            found.DiscoverPairing(p);
        worlds.Add(("pairings found", found));

        int rows = 0;
        foreach (var (name, world) in worlds)
        {
            foreach (Visitor visitor in Enum.GetValues(typeof(Visitor)))
            {
                string why = Visitors.Why(visitor);
                string unseen = Visitors.Row(world, visitor, false);
                string seen = Visitors.Row(world, visitor, true);
                string came = world == null ? null : Visitors.CameFor(world, visitor);
                string where = name + ": " + visitor;
                rows += 2;

                Expect(unseen.StartsWith("Not seen yet. "), where + " unseen starts with Not seen yet");
                Expect(unseen == "Not seen yet. " + why, where + " unseen is Not seen yet plus Why");
                Expect(!seen.Contains("Not seen"), where + " seen never says Not seen");
                Expect(seen.StartsWith(why), where + " seen starts with Why");
                Expect(seen == (came != null ? why + " " + came : why), where + " seen adds CameFor only when non-null");

                foreach (string row in new[] { unseen, seen })
                {
                    Expect(row.EndsWith("."), where + " row ends with a full stop: " + row);
                    Expect(!row.Contains("!"), where + " row has no exclamation mark");
                    Expect(!Pressure.IsMatch(row), where + " row has no pressure word: " + row);
                }
            }
        }

        // A null world is safe for both states and never adds a line.
        Expect(Visitors.Row(null, Visitor.Owl, true) == Visitors.Why(Visitor.Owl), "null world: seen Owl is Why alone");

        Console.WriteLine("VisitorRow: " + worlds.Count + " worlds, " + rows + " rows checked, " + checks + " assertions");
        return checks;
    }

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
        Expect(tended == trees, "setup: " + trees + " trees tended");
    }

    private static void Expect(bool condition, string message)
    {
        checks++;
        if (!condition) throw new Exception("VisitorRowTests failed: " + message);
    }
}
