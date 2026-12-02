using System;
using System.Collections.Generic;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261202-0102, idea 3: the choice moment (the village choice headings, the long-press captions and
/// the landmark sentences that name a choice or a garden item) must read aloud for a seven-year-old. Same rules as
/// TableReadAloudTests: no digits, no exclamation marks, at most 12 words a sentence, at most 8 letters a word.
/// Exempt from the letter limit only: words of the English choice name, words of the catalogue item being inserted,
/// and the family nouns "footbridge" and "wildflowers". Board names are never passed (blank board).
/// </summary>
internal static class ChoiceReadAloudTests
{
    private const int MaxSentenceWords = 12;
    private const int MaxWordLetters = 8;
    private const int MinStringsChecked = 200;

    // Read-aloud violations in the choice moment, measured 0 on 2026-12-02. If new copy breaks a rule, fix the
    // copy; raise this count only as a recorded finding for the founder, never to quiet the guard.
    private const int KnownFailureCount = 0;

    private static int assertions;
    private static int checkedStrings;
    private static int longestSentenceWords;
    private static int longestWordLetters;
    private static string longestWord = "";
    private static readonly List<string> failures = new List<string>();

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChoiceReadAloudTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        checkedStrings = 0;
        longestSentenceWords = 0;
        longestWordLetters = 0;
        longestWord = "";
        failures.Clear();

        // The choice names come from the localised catalogue; the rules are checked in English only.
        string previous = GameLocalization.Current;
        bool switched = GameLocalization.SetCurrent(GameLocalization.Fallback);
        Expect(switched, "could not switch GameLocalization to English for the choice read-aloud check");
        try
        {
            CheckHeadings();
            CheckCaptions();
            CheckPlainLines();
            CheckItemLines();
        }
        finally
        {
            GameLocalization.SetCurrent(previous);
        }

        foreach (string failure in failures)
        {
            Console.WriteLine("ChoiceReadAloud FAILURE: " + failure);
        }
        Console.WriteLine("ChoiceReadAloud: " + checkedStrings + " strings checked, " + failures.Count
            + " failures, longest sentence " + longestSentenceWords + " words, longest non-exempt word \""
            + longestWord + "\" (" + longestWordLetters + " letters)");

        Expect(checkedStrings >= MinStringsChecked,
            "only " + checkedStrings + " strings checked, need at least " + MinStringsChecked);
        Expect(failures.Count == KnownFailureCount,
            "read-aloud failure count is " + failures.Count + ", pinned at " + KnownFailureCount
            + "; see the ChoiceReadAloud FAILURE lines above");
        return assertions;
    }

    private static void CheckHeadings()
    {
        for (int players = 2; players <= 4; players++)
        {
            string heading = ChoiceWords.Heading(players, true);
            Expect(heading != null, "Heading is null for " + players + " players");
            Check(heading, new HashSet<string>(), "heading");
        }
    }

    private static void CheckCaptions()
    {
        foreach (VillageChoice choice in AllChoices())
        {
            string name = LocalizedVillage.Choice(choice);
            HashSet<string> exempt = WordSet(name);
            foreach (bool previewing in new[] { true, false })
            {
                string caption = ChoiceWords.Caption(name, previewing, true);
                Check(caption, exempt, "caption " + choice + " previewing=" + previewing);
            }
        }
    }

    private static void CheckPlainLines()
    {
        foreach (VillageChoice choice in AllChoices())
        {
            string name = LocalizedVillage.Choice(choice);
            HashSet<string> exempt = WordSet(name);
            AddFamilyNoun(choice, exempt);
            Check(LandmarkCause.Line(choice, ""), exempt, "plain landmark " + choice);
        }
    }

    private static void CheckItemLines()
    {
        foreach (VillageChoice family in AllChoices())
        {
            string name = LocalizedVillage.Choice(family);
            int count = GardenCatalog.CountOf(family);
            for (int i = 0; i < count; i++)
            {
                GardenItem item = GardenCatalog.Get(family, i);
                HashSet<string> exempt = WordSet(name);
                AddWords(exempt, item.Name);
                AddFamilyNoun(family, exempt);
                Check(LandmarkCause.Line(family, "", item.Name), exempt,
                    "item landmark " + family + " \"" + item.Name + "\"");
            }
        }
    }

    private static VillageChoice[] AllChoices()
    {
        return new[] { VillageChoice.ShadeTree, VillageChoice.Bridge, VillageChoice.Flowers };
    }

    private static void AddFamilyNoun(VillageChoice choice, HashSet<string> exempt)
    {
        if (choice == VillageChoice.Bridge) exempt.Add("footbridge");
        if (choice == VillageChoice.Flowers) exempt.Add("wildflowers");
    }

    private static HashSet<string> WordSet(string text)
    {
        var set = new HashSet<string>();
        AddWords(set, text);
        return set;
    }

    private static void AddWords(HashSet<string> set, string text)
    {
        if (string.IsNullOrEmpty(text)) return;
        foreach (string word in Words(text)) set.Add(StripPossessive(word).ToLowerInvariant());
    }

    private static void Check(string line, HashSet<string> exempt, string source)
    {
        checkedStrings++;
        if (string.IsNullOrEmpty(line))
        {
            failures.Add(source + ": empty string");
            return;
        }

        if (line.IndexOf('!') >= 0) failures.Add(source + ": exclamation mark in \"" + line + "\"");
        foreach (char c in line)
        {
            if (char.IsDigit(c))
            {
                failures.Add(source + ": digit in \"" + line + "\"");
                break;
            }
        }

        string[] sentences = line.Split(new[] { '.', '?', '!' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string sentence in sentences)
        {
            List<string> words = Words(sentence);
            if (words.Count == 0) continue;

            if (words.Count > longestSentenceWords) longestSentenceWords = words.Count;
            if (words.Count > MaxSentenceWords)
            {
                failures.Add(source + ": " + words.Count + " words in one sentence (max " + MaxSentenceWords
                    + ") in \"" + line + "\"");
            }

            foreach (string raw in words)
            {
                string word = StripPossessive(raw);
                int letters = CountLetters(word);
                if (letters == 0) continue;
                if (exempt.Contains(word.ToLowerInvariant())) continue;

                if (letters > MaxWordLetters)
                {
                    failures.Add(source + ": word \"" + word + "\" has " + letters + " letters (max "
                        + MaxWordLetters + ") in \"" + line + "\"");
                }

                if (letters > longestWordLetters)
                {
                    longestWordLetters = letters;
                    longestWord = word;
                }
            }
        }
    }

    // Runs of letters and apostrophes; anything else separates words (same as TableReadAloudTests).
    private static List<string> Words(string sentence)
    {
        var words = new List<string>();
        var current = new StringBuilder();
        foreach (char c in sentence)
        {
            if (char.IsLetter(c) || c == '\'')
            {
                current.Append(c);
            }
            else if (current.Length > 0)
            {
                words.Add(current.ToString());
                current.Length = 0;
            }
        }
        if (current.Length > 0) words.Add(current.ToString());
        return words;
    }

    private static string StripPossessive(string word)
    {
        if (word.Length > 2 && word.EndsWith("'s", StringComparison.OrdinalIgnoreCase))
        {
            return word.Substring(0, word.Length - 2);
        }
        return word;
    }

    private static int CountLetters(string word)
    {
        int letters = 0;
        foreach (char c in word)
        {
            if (char.IsLetter(c)) letters++;
        }
        return letters;
    }
}
