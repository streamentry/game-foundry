using System;
using System.Collections.Generic;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0001, idea 3: every line the take-turns table says or shows must read aloud for a
/// seven-year-old. Guards sentence length, word length (seat colour names excepted), digits and exclamation marks.
/// </summary>
internal static class TableReadAloudTests
{
    private const int MaxSentenceWords = 12;
    private const int MaxWordLetters = 8;
    private const int MinDistinctLines = 30;

    private static int assertions;
    private static int longestWordLetters;
    private static string longestWord = "";
    private static int longestSentenceWords;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("TableReadAloudTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        longestWordLetters = 0;
        longestWord = "";
        longestSentenceWords = 0;

        var seen = new HashSet<string>();
        CollectTableLines(seen);

        var lines = new List<string>(seen);
        lines.Sort(string.CompareOrdinal);

        var colours = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        for (int seat = 0; seat < TurnPalette.Count; seat++)
        {
            colours.Add(TurnPalette.Name(seat));
        }

        foreach (string line in lines)
        {
            CheckLine(line, colours);
        }

        Expect(lines.Count >= MinDistinctLines,
            "only " + lines.Count + " distinct lines checked, need at least " + MinDistinctLines);

        Console.WriteLine("TableReadAloud: " + lines.Count + " distinct lines, longest word \"" + longestWord
            + "\" (" + longestWordLetters + " letters), longest sentence " + longestSentenceWords + " words");
        return assertions;
    }

    private static void CollectTableLines(HashSet<string> seen)
    {
        for (int players = 0; players <= 5; players++)
        {
            Collect(seen, TakeTurns.TableCaption(players));
            Collect(seen, TakeTurns.SpokenSolved(players));

            for (int turn = -1; turn <= 5; turn++)
            {
                Collect(seen, TakeTurns.TableCaption(players, turn));
                Collect(seen, TakeTurns.Spoken(turn, players));
                Collect(seen, TakeTurns.SpokenStart(turn, players));
                Collect(seen, TakeTurns.SpokenBack(turn, players));
                Collect(seen, TakeTurns.SpokenHint(turn, players));

                for (int seats = 0; seats <= 5; seats++)
                {
                    Collect(seen, TakeTurns.SpokenSolved(players, turn, seats));
                }
            }
        }

        for (int tablePlayers = 0; tablePlayers <= 5; tablePlayers++)
        {
            Collect(seen, ChoiceWords.Heading(tablePlayers, true));
            Collect(seen, ChoiceWords.Heading(tablePlayers, false));
        }
    }

    private static void Collect(HashSet<string> seen, string line)
    {
        if (!string.IsNullOrEmpty(line)) seen.Add(line);
    }

    private static void CheckLine(string line, HashSet<string> colours)
    {
        Expect(line.IndexOf('!') < 0, "exclamation mark in line: \"" + line + "\"");

        foreach (char c in line)
        {
            Expect(!char.IsDigit(c), "digit in line: \"" + line + "\"");
        }

        string[] sentences = line.Split(new[] { '.', '?', '!' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string sentence in sentences)
        {
            List<string> words = Words(sentence);
            if (words.Count == 0) continue;

            Expect(words.Count <= MaxSentenceWords,
                words.Count + " words in one sentence (max " + MaxSentenceWords + ") in line: \"" + line + "\"");
            if (words.Count > longestSentenceWords) longestSentenceWords = words.Count;

            foreach (string raw in words)
            {
                string word = StripPossessive(raw);
                int letters = CountLetters(word);
                if (letters == 0) continue;

                if (!colours.Contains(word))
                {
                    Expect(letters <= MaxWordLetters,
                        "word \"" + word + "\" has " + letters + " letters (max " + MaxWordLetters
                        + ") in line: \"" + line + "\"");
                }

                if (letters > longestWordLetters)
                {
                    longestWordLetters = letters;
                    longestWord = word;
                }
            }
        }
    }

    // Runs of letters and apostrophes; anything else separates words.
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
