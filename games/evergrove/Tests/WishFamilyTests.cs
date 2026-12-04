using System.Linq;
using System;
using Evergrove.Core;

/// <summary>
/// Vision 20261204-0922, idea 3: Mira's thank-you remembers the hands that helped. Five trees tended
/// alone keep the original letter; a tree solved together or helped by family changes only Mira's
/// letter, and only to state a past fact. Flowers, buildings and Orin's and Fen's letters never change.
/// </summary>
internal static class WishFamilyTests
{
    private const string Alone = "Five trees tended, and every one of them yours. I walked among them this morning and thought of my grandmother's orchard. Thank you.";
    private const string Together = "Five trees tended, some of them with family beside you. I walked among them this morning and thought of my grandmother's orchard. Thank you.";
    private const string Helped = "Five trees tended, some of them with a hand from family. I walked among them this morning and thought of my grandmother's orchard. Thank you.";
    private const string OrinThanks = "Two new stretches of river. I walked the bank all the way down today, further than I've walked in years. Thank you for that.";
    private const string FenThanks = "Six kinds of flower in one garden. I counted them twice, just for the pleasure of it. Thank you.";

    private static readonly VillageChoice[] FiveShade =
    {
        VillageChoice.ShadeTree, VillageChoice.ShadeTree, VillageChoice.ShadeTree,
        VillageChoice.ShadeTree, VillageChoice.ShadeTree,
    };

    private static readonly string[] Banned =
    {
        "waiting", "miss", "lonely", "hurry", "streak", "come back", "last chance", "you owe",
        "best", "more than", "ranking", "score", "beat ", "you lost", "won", "first place",
    };

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Wish family test failed: " + message);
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

    /// <summary>Five grown trees, each recorded as solved.</summary>
    private static WorldModel FiveTrees()
    {
        WorldModel world = Garden(FiveShade);
        for (int i = 0; i < FiveShade.Length; i++) world.SolveTree(i);
        return world;
    }

    /// <summary>A relative's help parcel for grown item <paramref name="item"/>, sent from a second garden.</summary>
    private static string HelpParcel(int item, string nonce)
    {
        WorldModel sender = Garden(FiveShade[0], FiveShade[0]);
        ParcelSendResult sent = sender.SendParcel("Anh", "Look at this one.", ParcelGift.Help, item, nonce);
        Expect(sent.Ok, "the help parcel is sent (" + sent.Error + ")");
        return sent.Text;
    }

    private static WorldModel FiveTreesWithHelp(int item, string nonce)
    {
        WorldModel world = FiveTrees();
        Expect(world.Open(HelpParcel(item, nonce)).Ok, "the help parcel opens in the recipient garden");
        return world;
    }

    private static string Mira(WorldModel world) { return NeighbourWish.For(world, 0).Thanks; }

    public static int Run()
    {
        AloneKeepsOriginalLetter();
        TogetherAddsFamilyClause();
        HelpedAddsHandFromFamily();
        BothUsesTogetherClause();
        FlowersAndBuildingsDoNotChange();
        NurseryTreeTogetherCounts();
        PuzzleModesUnchanged();
        Deterministic();
        EveryVariantReadsCleanly();
        return assertions;
    }

    private static void AloneKeepsOriginalLetter()
    {
        WorldModel world = FiveTrees();
        NeighbourWish wish = NeighbourWish.For(world, 0);
        Expect(wish.Have == 5 && wish.Need == 5 && wish.Granted, "five trees tended grant Mira's hope");
        Expect(wish.Thanks == Alone, "five trees tended alone give the original sentence exactly");
    }

    private static void TogetherAddsFamilyClause()
    {
        WorldModel world = FiveTrees();
        Expect(world.MarkTogether(1), "a solved tree can be marked together");
        Expect(Mira(world) == Together, "one tree solved together gives the beside-you variant");
        Expect(Mira(world).Contains("beside you") && !Mira(world).Contains("every one of them yours"),
            "the together variant drops the sole-authorship line");
        Expect(NeighbourWish.For(world, 1).Thanks == OrinThanks, "Orin's letter is unchanged with a together tree");
        Expect(NeighbourWish.For(world, 2).Thanks == FenThanks, "Fen's letter is unchanged with a together tree");
    }

    private static void HelpedAddsHandFromFamily()
    {
        WorldModel world = FiveTreesWithHelp(1, "wish-h1");
        Expect(world.IsHelped(1) && !world.SolvedTogether(1), "the tree is helped and not together");
        Expect(Mira(world) == Helped, "one helped tree and none together gives the hand-from-family variant");
        Expect(!Mira(world).Contains("beside you"), "the helped variant does not claim the family was beside the player");
    }

    private static void BothUsesTogetherClause()
    {
        WorldModel world = FiveTreesWithHelp(1, "wish-b1");
        Expect(world.MarkTogether(0), "a second tree can be marked together");
        Expect(world.IsHelped(1) && world.SolvedTogether(0), "both marks are present");
        Expect(Mira(world) == Together, "with both marks the beside-you variant wins");
    }

    private static void FlowersAndBuildingsDoNotChange()
    {
        WorldModel flower = Garden(FiveShade[0], FiveShade[0], FiveShade[0], FiveShade[0], FiveShade[0], VillageChoice.Flowers);
        for (int i = 0; i < 5; i++) flower.SolveTree(i);
        flower.SolveTree(5);
        Expect(flower.MarkTogether(5), "a solved flower can be marked together");
        Expect(Mira(flower) == Alone, "a together flower does not change Mira's letter");

        WorldModel bridge = Garden(FiveShade[0], FiveShade[0], FiveShade[0], FiveShade[0], FiveShade[0], VillageChoice.Bridge);
        for (int i = 0; i < 5; i++) bridge.SolveTree(i);
        bridge.SolveTree(5);
        Expect(bridge.MarkTogether(5), "a solved building can be marked together");
        Expect(Mira(bridge) == Alone, "a together building does not change Mira's letter");
    }

    private static void NurseryTreeTogetherCounts()
    {
        WorldModel grown = Garden(FiveShade[0], FiveShade[0], FiveShade[0], FiveShade[0]);
        for (int i = 0; i < 4; i++) grown.SolveTree(i);
        WorldSnapshot snap = grown.Export();
        snap.seeds = 500;
        Expect(WorldModel.TryRestore(snap, out WorldModel world), "a rich garden restores");

        int kind = -1;
        for (int k = 0; k < Nursery.Kinds && kind < 0; k++)
            if (Nursery.Family(k) == VillageChoice.ShadeTree && world.NurseryStock(Nursery.Slot(k)) == k) kind = k;
        Expect(kind >= 0, "the nursery offers a shade tree");
        Expect(world.Buy(kind, 0), "a shade tree is bought and planted");
        Expect(world.SolveBought(0) >= 0 && world.BoughtSolved(0), "the bought tree is solved");

        Expect(NeighbourWish.For(world, 0).Have == 5 && Mira(world) == Alone,
            "a solved but not together nursery tree counts but keeps the original letter");
        Expect(world.MarkTogether(WorldModel.BoughtBase + 0), "the bought tree can be marked together");
        Expect(Mira(world) == Together, "a together nursery tree gives the beside-you variant");
    }

    private static void PuzzleModesUnchanged()
    {
        WorldModel puzzleOnly = WorldModel.New(PlayMode.PuzzleOnly);
        Expect(!puzzleOnly.MarkTogether(0), "MarkTogether refuses a puzzle-only garden");
        Expect(Mira(puzzleOnly) == Alone, "a puzzle-only garden keeps the original letter");

        WorldModel matched = WorldModel.NewMatched(Enumerable.Repeat(1, WorldModel.ScheduleLength).ToArray());
        Expect(!matched.MarkTogether(0), "MarkTogether refuses a puzzle-matched garden");
        Expect(Mira(matched) == Alone, "a puzzle-matched garden keeps the original letter");
    }

    private static void Deterministic()
    {
        WorldModel world = FiveTreesWithHelp(1, "wish-d1");
        world.MarkTogether(0);
        Expect(Mira(world) == Mira(world), "the same world gives the same text");
        Expect(NeighbourWish.For(world, 0) != null && NeighbourWish.For(world, 0).Thanks == Together,
            "the text is the same on a second call");
    }

    private static void EveryVariantReadsCleanly()
    {
        string[] variants = { Alone, Together, Helped };
        foreach (string text in variants)
        {
            Expect(!text.Contains("!"), "no exclamation mark: " + text);
            Expect(text.Split('.').Length - 1 <= 3, "at most three sentences: " + text);
            Expect(LongestSentenceWords(text) <= 12, "no sentence over twelve words: " + text);
            string lower = text.ToLowerInvariant();
            foreach (string word in Banned)
                Expect(!lower.Contains(word), "no guilt or ranking word '" + word + "' in: " + text);
        }
    }

    private static int LongestSentenceWords(string text)
    {
        int longest = 0;
        foreach (string sentence in text.Split('.'))
        {
            string trimmed = sentence.Trim();
            if (trimmed.Length == 0) continue;
            int words = trimmed.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).Length;
            if (words > longest) longest = words;
        }
        return longest;
    }
}
