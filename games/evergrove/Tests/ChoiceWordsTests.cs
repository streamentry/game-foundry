using System;
using System.Collections.Generic;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0401, idea 5: pins ChoiceWords.Caption, the long-press words for a village choice card.
/// Checks the previewed-card sentence, the plain name, the English-only rule, trimming, sentence endings,
/// blank input, and that the real choice names still lead the English caption. Also audits that the Unity
/// card calls ChoiceWords.Caption. Not a rendering test.
/// </summary>
internal static class ChoiceWordsTests
{
    private const string ShownBelow = "Shown below.";
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChoiceWordsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        Expect(ChoiceWords.Caption("Shade trees", true, true) == "Shade trees. Shown below.",
            "previewing English card adds the shown-below sentence");
        Expect(ChoiceWords.Caption("Shade trees", false, true) == "Shade trees",
            "a card that is not previewed keeps the plain name");
        Expect(ChoiceWords.Caption("Shade trees", true, false) == "Shade trees",
            "previewing in another language keeps the name unchanged");
        Expect(ChoiceWords.Caption("Shade trees", false, false) == "Shade trees",
            "not previewing and not English keeps the name unchanged");
        Expect(ChoiceWords.Caption("  Footbridge  ", false, true) == "Footbridge",
            "the name is trimmed when not previewing");
        Expect(ChoiceWords.Caption("  Footbridge  ", true, true) == "Footbridge. Shown below.",
            "the name is trimmed before the sentence is added");
        Expect(ChoiceWords.Caption("Flowers!", true, true) == "Flowers! Shown below.",
            "a name ending in ! gets no extra full stop");
        Expect(ChoiceWords.Caption("Flowers?", true, true) == "Flowers? Shown below.",
            "a name ending in ? gets no extra full stop");
        Expect(ChoiceWords.Caption("Footbridge.", true, true) == "Footbridge. Shown below.",
            "a name ending in . gets no extra full stop");
        Expect(!ChoiceWords.Caption("Footbridge.", true, true).Contains(".."),
            "a name ending in . never produces a double full stop");

        string[] blanks = { null, "", "   " };
        foreach (string blank in blanks)
            foreach (bool previewing in new[] { false, true })
                foreach (bool english in new[] { false, true })
                    Expect(ChoiceWords.Caption(blank, previewing, english) == "",
                        "blank name gives an empty caption in every flag combination");

        foreach (string name in new[] { "Shade trees", "Footbridge", "Flowers" })
            foreach (bool previewing in new[] { false, true })
                foreach (bool english in new[] { false, true })
                {
                    string caption = ChoiceWords.Caption(name, previewing, english);
                    int count = CountOccurrences(caption, ShownBelow);
                    Expect(count <= 1, "shown-below sentence appears at most once");
                    Expect(count == (previewing && english ? 1 : 0),
                        "shown-below sentence appears only for a previewed English card");
                }

        string previous = GameLocalization.Current;
        try
        {
            Expect(GameLocalization.SetCurrent("en"), "English locale must be selectable for the caption check");
            foreach (VillageChoice choice in (VillageChoice[])Enum.GetValues(typeof(VillageChoice)))
            {
                string name = LocalizedVillage.Choice(choice);
                Expect(!string.IsNullOrWhiteSpace(name), "every village choice has a name");
                string caption = ChoiceWords.Caption(name, true, true);
                Expect(caption.StartsWith(name.Trim(), StringComparison.Ordinal),
                    "previewed English caption starts with the choice name");
                Expect(caption.EndsWith(ShownBelow, StringComparison.Ordinal),
                    "previewed English caption ends with the shown-below sentence");
            }
        }
        finally
        {
            if (previous != null) GameLocalization.SetCurrent(previous);
        }

        string app = UnityAppSource.ReadAll();
        Expect(app.Contains("ChoiceWords.Caption("), "the choice card wires ChoiceWords.Caption into its long-press words");

        RunHeadingChecks();

        return assertions;
    }

    /// <summary>Vision run 20261129-2001, idea 3: the table heading over the village choices.</summary>
    private static void RunHeadingChecks()
    {
        foreach (int players in new[] { 0, 1, -1 })
            Expect(ChoiceWords.Heading(players, true) == null,
                "a table of " + players + " (or fewer) keeps the localised heading");

        foreach (int players in new[] { 2, 3, 4 })
        {
            Expect(ChoiceWords.Heading(players, true) == "Choose together",
                "a table of " + players + " in English reads Choose together");
            Expect(ChoiceWords.Heading(players, false) == null,
                "a table of " + players + " in another language keeps the localised heading");
        }

        string heading = ChoiceWords.Heading(2, true);
        Expect(heading != null, "heading exists for a table of two in English");
        Expect(heading.Split(' ').Length == 2, "heading is two words");
        char last = heading[heading.Length - 1];
        Expect(!char.IsPunctuation(last), "heading has no trailing punctuation");

        string source = ReadUnityFile("EvergroveApp.Puzzle.cs");
        Expect(source.Contains("ChoiceWords.Heading(TreePlay.TableSize"),
            "the Choose title label takes its heading from ChoiceWords.Heading(TreePlay.TableSize");
        Expect(source.Contains("?? GameLocalization.Text(\"choose\")"),
            "the Choose title label still falls back to GameLocalization.Text(\"choose\")");
        Expect(source.Contains("\"Choose title\""),
            "the Choose title node name is unchanged");
    }

    private static string ReadUnityFile(string fileName)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            for (var dir = new DirectoryInfo(start); dir != null; dir = dir.Parent)
            {
                string path = Path.Combine(dir.FullName, "games", "evergrove", "Assets", "Scripts", "Unity", fileName);
                if (File.Exists(path)) return File.ReadAllText(path);
            }
        }
        throw new Exception("ChoiceWordsTests failed: could not find " + fileName);
    }

    private static int CountOccurrences(string text, string part)
    {
        int count = 0;
        int index = 0;
        while ((index = text.IndexOf(part, index, StringComparison.Ordinal)) >= 0)
        {
            count++;
            index += part.Length;
        }
        return count;
    }
}
