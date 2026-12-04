using System;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Vision run 20261204-0922, idea 5: every seed in a sowing bed is shown or said. Pins the SowWords captions
/// (forms, singular "1 seed", sentence and word limits, no "!"), the MostInOneBed measure the captions rely on,
/// and the SowBoard.cs source that wires the captions through LongPressCaption.AttachLive.
/// </summary>
internal static class SowWordsTests
{
    // SowBoard.MaxShown: the painted seed dots per bed. MostInOneBed(2) must stay within it, or a numeral is needed.
    private const int MaxShown = 8;

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SowWordsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        // Bed: the forms in the spec.
        Expect(SowWords.Bed(3, 0, false) == "Bed 3: empty.", "empty bed, was " + SowWords.Bed(3, 0, false));
        Expect(SowWords.Bed(3, 2, false) == "Bed 3: 2 seeds. Ready at 3.", "two seeds, was " + SowWords.Bed(3, 2, false));
        Expect(SowWords.Bed(3, 3, true) == "Bed 3: 3 seeds. Ready to sow.", "ready bed, was " + SowWords.Bed(3, 3, true));
        Expect(SowWords.Bed(3, 3, false) == "Bed 3: 3 seeds. Ready at 3.",
            "full bed on a locked board says Ready at 3, was " + SowWords.Bed(3, 3, false));
        Expect(SowWords.Bed(2, 1, false) == "Bed 2: 1 seed. Ready at 2.", "singular seed, was " + SowWords.Bed(2, 1, false));

        // Basket: the spec's example, and the singular total.
        Expect(SowWords.Basket(0, 12) == "Basket: 0 of 12 seeds home.", "empty basket, was " + SowWords.Basket(0, 12));
        Expect(SowWords.Basket(4, 12) == "Basket: 4 of 12 seeds home.", "four of twelve, was " + SowWords.Basket(4, 12));
        Expect(SowWords.Basket(0, 1) == "Basket: 0 of 1 seed home.", "singular total, was " + SowWords.Basket(0, 1));
        Expect(SowWords.Basket(1, 1) == "Basket: 1 of 1 seed home.", "singular done, was " + SowWords.Basket(1, 1));

        // Bad input is refused, not spoken.
        Expect(Throws(() => SowWords.Bed(0, 0, false)), "Bed refuses distance 0");
        Expect(Throws(() => SowWords.Bed(3, -1, false)), "Bed refuses negative seeds");
        Expect(Throws(() => SowWords.Basket(0, 0)), "Basket refuses total 0");
        Expect(Throws(() => SowWords.Basket(13, 12)), "Basket refuses home above total");

        // Every string: at most 2 sentences, each at most 6 words, no "!", for every size the boards can show.
        int checkedStrings = 0;
        for (int d = 1; d <= 8; d++)
            for (int s = 0; s <= 9; s++)
                foreach (bool ready in new[] { false, true })
                {
                    string text = SowWords.Bed(d, s, ready);
                    CheckSentences(text);
                    checkedStrings++;
                }
        for (int total = 1; total <= 26; total++)
            for (int home = 0; home <= total; home++)
            {
                CheckSentences(SowWords.Basket(home, total));
                checkedStrings++;
            }
        Expect(checkedStrings > 0, "sentence limits were checked");

        // MostInOneBed: deterministic, pinned, and the hint path really clears each start.
        int[] pinned = { 4, 6, 8 };
        for (int tier = 0; tier < 3; tier++)
        {
            int most = SowingGame.MostInOneBed(tier);
            Expect(most == SowingGame.MostInOneBed(tier), "MostInOneBed(" + tier + ") is deterministic");
            Expect(most == pinned[tier], "MostInOneBed(" + tier + ") is " + pinned[tier] + ", was " + most);
            int beds = SowingGame.ForTotal(SowingGame.MaxSeeds(tier)).Beds;
            Expect(most <= beds, "MostInOneBed(" + tier + ") is at most the bed count " + beds + " of the largest deal");
        }
        Expect(SowingGame.MostInOneBed(2) <= MaxShown,
            "tier 2 never holds more than MaxShown seeds in a bed, so no overflow numeral is needed");

        for (int total = SowingGame.MinSeeds(2); total <= SowingGame.MaxSeeds(2); total++)
        {
            SowingGame game = SowingGame.ForTotal(total);
            int next;
            while ((next = game.Hint()) >= 0) game.Sow(next);
            Expect(game.Solved, "the hint path clears a " + total + "-seed start");
        }

        // Source pins: SowBoard.cs speaks every bed and the basket through the live long-press caption.
        string sow = File.ReadAllText(SourcePath("Assets/Scripts/Unity/SowBoard.cs"));
        Expect(sow.Contains("LongPressCaption.AttachLive(beds[b].gameObject"), "SowBoard.cs attaches the bed caption live");
        Expect(sow.Contains("SowWords.Bed(bed, game.Seeds(bed), !locked && game.IsRipe(bed))"),
            "SowBoard.cs bed caption calls SowWords.Bed with the live count");
        Expect(sow.Contains("SowWords.Basket(game.InBasket, game.Total)"), "SowBoard.cs basket caption calls SowWords.Basket");
        Expect(sow.Contains("private const int MaxShown = 8;"), "SowBoard.cs still paints at most 8 seed dots per bed");

        Console.WriteLine("SowWordsTests MostInOneBed tier 0 " + SowingGame.MostInOneBed(0) + ", tier 1 "
            + SowingGame.MostInOneBed(1) + ", tier 2 " + SowingGame.MostInOneBed(2) + " (MaxShown " + MaxShown + ")");

        return assertions;
    }

    private static bool Throws(Action action)
    {
        try
        {
            action();
            return false;
        }
        catch (ArgumentOutOfRangeException)
        {
            return true;
        }
    }

    // Splits on sentence ends and checks the spec's limits on the words of each sentence.
    private static void CheckSentences(string text)
    {
        Expect(!text.Contains("!"), "no exclamation mark in \"" + text + "\"");
        Expect(text.EndsWith("."), "\"" + text + "\" ends with a full stop");
        string body = text.Substring(0, text.Length - 1);
        string[] sentences = body.Split(new[] { ". " }, StringSplitOptions.None);
        Expect(sentences.Length <= 2, "at most 2 sentences in \"" + text + "\"");
        foreach (string sentence in sentences)
        {
            string[] words = sentence.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
            Expect(words.Length <= 6, "at most 6 words in \"" + sentence + "\", was " + words.Length);
        }
    }

    private static string SourcePath(string relative)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                foreach (string candidate in new[]
                {
                    Path.Combine(dir, "games/evergrove", relative),
                    Path.Combine(dir, relative),
                })
                {
                    if (File.Exists(candidate)) return candidate;
                }
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new FileNotFoundException("Could not find " + relative + " from " + Directory.GetCurrentDirectory());
    }
}
