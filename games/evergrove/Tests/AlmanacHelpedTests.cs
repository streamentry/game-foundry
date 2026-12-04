using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Vision run 20261205-0101, idea 2: the almanac keeper line remembers who helped with a grown
/// item's puzzle ("Nana helped with its puzzle."). Pins the helped sentence, its order after the
/// together sentence, silence for items not chosen in this garden, and that reading never mutates
/// the world.
/// </summary>
internal static class AlmanacHelpedTests
{
    private static int assertions;
    private const string Helper = "Nana";
    private const string HelpedSentence = " Nana helped with its puzzle.";
    private const string Chosen = " You chose it for this garden.";
    private const string Together = " You solved its puzzle together.";

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Almanac helped test failed: " + message);
    }

    /// <summary>A living garden with one chapter per choice, each board solved by rotating its tiles.</summary>
    private static WorldModel Garden(params VillageChoice[] choices)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        foreach (VillageChoice choice in choices)
        {
            Puzzle board = world.CurrentPuzzle;
            for (int i = 0; i < board.CellCount; i++)
                while (world.Rotations[i] != board.Solution[i]) world.Rotate(i);
            Expect(world.Choose(choice), "a solved chapter takes " + choice);
        }
        return world;
    }

    /// <summary>A relative's help parcel for thing <paramref name="item"/>, sent from a second garden.</summary>
    private static string HelpParcel(int item, string nonce)
    {
        WorldModel sender = Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree);
        ParcelSendResult sent = sender.SendParcel(Helper, "Look at this one.", ParcelGift.Help, item, nonce);
        Expect(sent.Ok, "the help parcel is sent (" + sent.Error + ")");
        return sent.Text;
    }

    /// <summary>Garden of shade tree, flowers, bridge; every grown thing solved; help for choice 1 (flowers).</summary>
    private static WorldModel HelpedGarden(string nonce)
    {
        WorldModel world = Garden(VillageChoice.ShadeTree, VillageChoice.Flowers, VillageChoice.Bridge);
        for (int i = 0; i < 3; i++) world.SolveTree(i);
        Expect(world.Open(HelpParcel(1, nonce)).Ok, "the help parcel opens in the recipient garden");
        return world;
    }

    private static GardenItem ChoiceItem(WorldModel world, int i)
    {
        return GardenCatalog.For(world.Garden, Math.Min(i, GardenCatalog.ChaptersPerGarden - 1), (VillageChoice)world.Choices[i]);
    }

    /// <summary>The first catalogue item this garden did not make from its own choices.</summary>
    private static GardenItem NotChosen(WorldModel world)
    {
        var made = new HashSet<string>(StringComparer.Ordinal);
        for (int i = 0; i < world.Choices.Length; i++) made.Add(ChoiceItem(world, i).Art);
        foreach (VillageChoice family in new[] { VillageChoice.ShadeTree, VillageChoice.Flowers, VillageChoice.Bridge })
            for (int k = 0; k < GardenCatalog.CountOf(family); k++)
            {
                GardenItem item = GardenCatalog.Get(family, k);
                if (!made.Contains(item.Art)) return item;
            }
        throw new Exception("Almanac helped test failed: every catalogue item was chosen");
    }

    private static string Fingerprint(WorldModel world)
    {
        return string.Join(",", world.Choices) + "|" + string.Join(",", world.Helped) + "|" +
            string.Join(",", world.HelpedFrom) + "|" + string.Join(",", world.Together);
    }

    public static int Run()
    {
        HelpedItemEndsWithName();
        UnhelpedItemIsUnchanged();
        HelpedAndTogetherOrder();
        NotChosenItemGetsOnlyKeeperLine();
        ReadingNeverMutates();
        return assertions;
    }

    private static void HelpedItemEndsWithName()
    {
        WorldModel world = HelpedGarden("almanac-help-a");
        GardenItem flower = ChoiceItem(world, 1);
        string line = Almanac.KeeperLine(flower, world);
        Expect(line.EndsWith(HelpedSentence), "a helped item ends with the helper sentence: " + line);
        Expect(line == Almanac.KeeperLine(flower) + Chosen + ChosenSentence(world, 1) + HelpedSentence,
            "helped line is keeper + chosen + when + helper, in that order");
    }

    private static void UnhelpedItemIsUnchanged()
    {
        WorldModel world = HelpedGarden("almanac-help-b");
        GardenItem tree = ChoiceItem(world, 0);
        string line = Almanac.KeeperLine(tree, world);
        Expect(!line.Contains("helped"), "an unhelped item has no helped sentence: " + line);
        Expect(line == Almanac.KeeperLine(tree) + Chosen + ChosenSentence(world, 0),
            "an unhelped item line equals the line before the helped sentence existed");
    }

    private static void HelpedAndTogetherOrder()
    {
        WorldModel world = HelpedGarden("almanac-help-c");
        Expect(world.MarkTogether(1), "the helped flower can be marked together");
        GardenItem flower = ChoiceItem(world, 1);
        string line = Almanac.KeeperLine(flower, world);
        string expected = Almanac.KeeperLine(flower) + Chosen + ChosenSentence(world, 1) + Together + HelpedSentence;
        Expect(line == expected, "together sentence comes before the helped sentence: " + line);
        Expect(line.IndexOf("You solved its puzzle together.", StringComparison.Ordinal) <
            line.IndexOf("helped with its puzzle.", StringComparison.Ordinal), "together precedes helped in the text");
    }

    private static void NotChosenItemGetsOnlyKeeperLine()
    {
        WorldModel world = HelpedGarden("almanac-help-d");
        GardenItem other = NotChosen(world);
        Expect(Almanac.KeeperLine(other, world) == Almanac.KeeperLine(other),
            "an item not chosen in this garden gets only the keeper line");
    }

    private static void ReadingNeverMutates()
    {
        WorldModel world = HelpedGarden("almanac-help-e");
        world.MarkTogether(1);
        string before = Fingerprint(world);
        for (int i = 0; i < 3; i++) Almanac.KeeperLine(ChoiceItem(world, i), world);
        Almanac.KeeperLine(NotChosen(world), world);
        Expect(Fingerprint(world) == before, "KeeperLine leaves Helped, HelpedFrom, Choices and Together unchanged");
    }

    /// <summary>The season sentence the keeper line adds for choice <paramref name="i"/> (empty when none).</summary>
    private static string ChosenSentence(WorldModel world, int i)
    {
        return Almanac.ChosenWhen(world, i);
    }
}
