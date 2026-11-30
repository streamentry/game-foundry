using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0001, idea 2: the postcard names what was made, in words, right after the
/// emoji line. Pins the fixed part order, the singular and plural forms, the untouched fresh card,
/// and that the words agree with the emoji and with the number of choices.
/// </summary>
internal static class PostcardWordsTests
{
    private static int assertions;
    private const string Stream = "Stream 1 / 12";
    private const string TreeEmoji = "\U0001F333";
    private const string BridgeEmoji = "\U0001F309";
    private const string FlowerEmoji = "\U0001F33C";
    private const string Separator = " · ";

    private static void Expect(bool condition, string message)
    {
        assertions++;
        if (!condition) throw new Exception("PostcardWordsTests failed: " + message);
    }

    /// <summary>Solves the current board by turning each tile to its solution, as the real player does.</summary>
    private static void Solve(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int i = 0; i < board.CellCount; i++)
        {
            int guard = 0;
            while (world.Rotations[i] != board.Solution[i])
            {
                if (!world.Rotate(i) || ++guard > 4)
                    throw new Exception("PostcardWordsTests failed: solve failed at tile " + i);
            }
        }
    }

    /// <summary>A living garden that makes the given choices, one chapter each, through the real APIs.</summary>
    private static WorldModel Garden(params VillageChoice[] choices)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        foreach (VillageChoice choice in choices)
        {
            Solve(world);
            Expect(world.Choose(choice), "chapter accepts its choice");
        }
        return world;
    }

    /// <summary>The words line: the line after the emoji line, or "" when the card has none.</summary>
    private static string WordsLine(string card)
    {
        string[] lines = card.Split('\n');
        if (lines.Length < 3) return "";
        string line = lines[2];
        bool worded = line.Contains(" planted") || line.Contains(" built") || line.Contains(" sown");
        return worded ? line : "";
    }

    private static int CountOf(string text, string needle)
    {
        int count = 0;
        int at = text.IndexOf(needle, StringComparison.Ordinal);
        while (at >= 0)
        {
            count++;
            at = text.IndexOf(needle, at + needle.Length, StringComparison.Ordinal);
        }
        return count;
    }

    /// <summary>The leading number of the part that names <paramref name="noun"/>, or 0 when absent.</summary>
    private static int PartCount(string words, string noun)
    {
        foreach (string part in words.Split(new[] { Separator }, StringSplitOptions.None))
        {
            if (!part.Contains(noun)) continue;
            return int.Parse(part.Substring(0, part.IndexOf(' ')));
        }
        return 0;
    }

    public static int Run()
    {
        assertions = 0;

        // A fresh garden has no choices, so it keeps today's postcard with no words line.
        string fresh = GardenPostcard.Build(WorldModel.New(PlayMode.Living), Stream);
        Expect(fresh.StartsWith("Mosselora\n○"), "fresh postcard opens with the game name and the stones");
        Expect(!fresh.Contains(" planted") && !fresh.Contains(" built") && !fresh.Contains(" sown"),
            "fresh postcard has no words line");
        Expect(fresh.Split('\n').Length == 4, "fresh postcard is the game name, stones, season line, with the trailing newline");

        // Bridge then ShadeTree: emoji in choice order, then the words line.
        string bridgeTree = GardenPostcard.Build(Garden(VillageChoice.Bridge, VillageChoice.ShadeTree), Stream);
        Expect(bridgeTree.Contains(BridgeEmoji + TreeEmoji + "\n1 tree planted" + Separator + "1 thing built\n"),
            "bridge then tree reads as one tree and one thing, after the emoji line");

        // Plurals: three trees say "trees", and no other part appears.
        string trees = GardenPostcard.Build(Garden(VillageChoice.ShadeTree, VillageChoice.ShadeTree,
            VillageChoice.ShadeTree), Stream);
        Expect(trees.Contains("\n3 trees planted\n"), "three trees read in the plural");
        Expect(!trees.Contains("built") && !trees.Contains("sown"), "trees alone name no other part");

        // Flowers: singular and plural forms.
        string oneFlower = GardenPostcard.Build(Garden(VillageChoice.Flowers), Stream);
        Expect(oneFlower.Contains("\n1 flower patch sown\n"), "one flower patch reads in the singular");
        string twoFlowers = GardenPostcard.Build(Garden(VillageChoice.Flowers, VillageChoice.Flowers), Stream);
        Expect(twoFlowers.Contains("\n2 flower patches sown\n"), "two flower patches read in the plural");

        // A full twelve-choice garden: the words agree with the emoji line and with the choices.
        var twelve = new VillageChoice[12];
        for (int i = 0; i < twelve.Length; i++) twelve[i] = (VillageChoice)(i % 3);
        WorldModel full = Garden(twelve);
        string card = GardenPostcard.Build(full, Stream);
        string[] lines = card.Split('\n');
        string emojiLine = lines[1];
        string words = WordsLine(card);
        Expect(words.Length > 0, "a full garden has a words line");
        int treeCount = PartCount(words, "tree");
        int thingCount = PartCount(words, "thing");
        int flowerCount = PartCount(words, "flower");
        Expect(treeCount + thingCount + flowerCount == full.Choices.Length,
            "the three counts sum to the number of choices");
        Expect(treeCount == CountOf(emojiLine, TreeEmoji), "tree count matches the tree emoji");
        Expect(thingCount == CountOf(emojiLine, BridgeEmoji), "thing count matches the bridge emoji");
        Expect(flowerCount == CountOf(emojiLine, FlowerEmoji), "flower count matches the blossom emoji");

        // Deterministic, and no link, identifier, or digit beyond the counts and the stream line.
        Expect(GardenPostcard.Build(full, Stream) == card, "two builds of the same garden are equal");
        Expect(!card.Contains("http") && !card.Contains("@"), "postcard carries no link or identifier");
        string rest = card.Replace(Stream, "").Replace(words, "");
        bool digit = false;
        foreach (char c in rest) if (c >= '0' && c <= '9') digit = true;
        Expect(!digit, "postcard has no digits outside the counts and the stream line");

        return assertions;
    }
}
