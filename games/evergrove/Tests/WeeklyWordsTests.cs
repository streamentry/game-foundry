using System;
using System.Collections.Generic;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0801, ideas 2 to 5: the weekly sheet and kind buttons tell the truth and read aloud.
/// No weekly string says "deeper". The chosen-level words appear only at the deepest level. Every card name
/// names its kind and is distinct. Every string passes the take-turns read-aloud rules (no digits, no
/// exclamation marks, at most 12 words a sentence, at most 8 letters a word).
/// </summary>
internal static class WeeklyWordsTests
{
    private const int MaxSentenceWords = 12;
    private const int MaxWordLetters = 8;

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("WeeklyWordsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        CheckNoDeeper(WeeklyBoard.MenuLabel);
        CheckNoDeeper(WeeklyBoard.SheetTitle);
        CheckNoDeeper(WeeklyBoard.SheetHeader);
        CheckReadAloud(WeeklyBoard.MenuLabel);
        CheckReadAloud(WeeklyBoard.SheetTitle);
        CheckReadAloud(WeeklyBoard.SheetHeader);

        var cardNames = new HashSet<string>();
        int kinds = 0;
        foreach (PuzzleKind kind in Enum.GetValues(typeof(PuzzleKind)))
        {
            if (!WeeklyBoard.HasWeekly(kind)) continue;
            kinds++;
            string name = WeeklyBoard.KindName(kind);

            string card = WeeklyBoard.CardName(kind);
            Expect(cardNames.Add(card), "card name \"" + card + "\" is distinct");
            Expect(card.StartsWith("This week's ", StringComparison.Ordinal), "card \"" + card + "\" starts This week's");
            Expect(card.IndexOf(name, StringComparison.Ordinal) >= 0, "card \"" + card + "\" names " + name);
            CheckNoDeeper(card);
            CheckReadAloud(card);

            for (int level = 0; level <= DifficultyChoice.Levels; level++)
            {
                string caption = WeeklyBoard.KindCaption(kind, level);
                bool chosen = level == DifficultyChoice.Levels;
                CheckNoDeeper(caption);
                CheckReadAloud(caption);
                Expect(caption.Contains("level you chose") == chosen,
                    "caption \"" + caption + "\" mentions the chosen level only at the deepest level");
                if (level == 0)
                    Expect(caption == name, "caption at level 0 is the bare name " + name);

                string spoken = WeeklyBoard.SpokenCaption(kind, level);
                CheckNoDeeper(spoken);
                CheckReadAloud(spoken);
                Expect(spoken.StartsWith(name, StringComparison.Ordinal), "spoken caption starts with " + name);
                Expect(spoken.Contains("deepest level"), "spoken caption says deepest level: \"" + spoken + "\"");
                Expect(spoken.Contains("level you chose") == chosen,
                    "spoken caption \"" + spoken + "\" mentions the chosen level only at the deepest level");
            }
        }
        Expect(kinds == 6, "six kinds offer weekly boards");
        return assertions;
    }

    private static void CheckNoDeeper(string text)
    {
        Expect(text.IndexOf("deeper", StringComparison.OrdinalIgnoreCase) < 0,
            "\"deeper\" in visible weekly text: \"" + text + "\"");
    }

    // The take-turns read-aloud rules, copied rather than shared with TableReadAloudTests.
    private static void CheckReadAloud(string line)
    {
        Expect(line.IndexOf('!') < 0, "exclamation mark in line: \"" + line + "\"");
        foreach (char c in line)
            Expect(!char.IsDigit(c), "digit in line: \"" + line + "\"");

        string[] sentences = line.Split(new[] { '.', '?', '!' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (string sentence in sentences)
        {
            List<string> words = Words(sentence);
            if (words.Count == 0) continue;
            Expect(words.Count <= MaxSentenceWords,
                words.Count + " words in one sentence (max " + MaxSentenceWords + ") in line: \"" + line + "\"");

            foreach (string raw in words)
            {
                string word = StripPossessive(raw);
                int letters = 0;
                foreach (char c in word) if (char.IsLetter(c)) letters++;
                if (letters == 0) continue;
                Expect(letters <= MaxWordLetters,
                    "word \"" + word + "\" has " + letters + " letters (max " + MaxWordLetters + ") in line: \"" + line + "\"");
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
            return word.Substring(0, word.Length - 2);
        return word;
    }
}
