using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// The cottage table captions: counts 1 to 99 are words ("Twelve fruit in your basket", "Twenty-three jars of
/// jam in your pantry"), counts from 100 are digits, and the true count is always stated.
/// </summary>
internal static class TableWordsTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("TableWordsTests failed: " + message);
    }

    private static readonly Dictionary<string, int> WordValues = new Dictionary<string, int>
    {
        { "one", 1 }, { "two", 2 }, { "three", 3 }, { "four", 4 }, { "five", 5 }, { "six", 6 },
        { "seven", 7 }, { "eight", 8 }, { "nine", 9 }, { "ten", 10 }, { "eleven", 11 }, { "twelve", 12 },
        { "thirteen", 13 }, { "fourteen", 14 }, { "fifteen", 15 }, { "sixteen", 16 }, { "seventeen", 17 },
        { "eighteen", 18 }, { "nineteen", 19 }, { "twenty", 20 }, { "thirty", 30 }, { "forty", 40 },
        { "fifty", 50 }, { "sixty", 60 }, { "seventy", 70 }, { "eighty", 80 }, { "ninety", 90 },
    };

    /// <summary>Reads the leading number words of a caption back to an int; -1 if they are not canonical.</summary>
    private static int ParseLeadingWords(string caption)
    {
        int cut = caption.IndexOf(' ');
        if (cut <= 0) return -1;
        string phrase = caption.Substring(0, cut).ToLowerInvariant();
        string[] parts = phrase.Split('-');
        if (parts.Length == 1)
            return WordValues.TryGetValue(parts[0], out int single) ? single : -1;
        if (parts.Length != 2) return -1;
        if (!WordValues.TryGetValue(parts[0], out int tens) || tens < 20 || tens % 10 != 0) return -1;
        if (!WordValues.TryGetValue(parts[1], out int ones) || ones < 1 || ones > 9) return -1;
        return tens + ones;
    }

    private static WorldModel WithFood(int fruit, int jam)
    {
        WorldSnapshot s = WorldModel.New(PlayMode.Living).Export();
        s.fruit = fruit;
        s.jam = jam;
        s.larderShelves = WorldModel.MaxShelves; // room for 23 jars and 100 fruit; the base caps are 10 and 99
        Expect(WorldModel.TryRestore(s, out WorldModel world), "restore with " + fruit + " fruit and " + jam + " jam");
        return world;
    }

    private static void EveryCount()
    {
        foreach (FamilyTableKind kind in new[] { FamilyTableKind.Fruit, FamilyTableKind.Jam })
        {
            for (int n = 1; n <= 150; n++)
            {
                string caption = FamilyTable.Words(kind, n);
                string label = kind + " " + n + ": " + caption;
                if (n <= 99)
                {
                    Expect(caption.Length > 0 && char.IsUpper(caption[0]), "starts with a capital letter: " + label);
                    Expect(caption.IndexOfAny("0123456789".ToCharArray()) < 0, "no digit below 100: " + label);
                    Expect(ParseLeadingWords(caption) == n, "the words read back to " + n + ": " + label);
                }
                else
                {
                    Expect(caption.StartsWith(n.ToString() + " "), "digits from 100: " + label);
                }

                if (kind == FamilyTableKind.Fruit)
                    Expect(caption.EndsWith(" fruit in your basket"), "fruit text: " + label);
                else
                {
                    Expect(caption.Contains(" of jam in your pantry"), "jam text: " + label);
                    if (n == 1)
                        Expect(caption.Contains(" jar of jam"), "one jar is singular: " + label);
                    else
                        Expect(caption.Contains(" jars of jam"), "jars is plural: " + label);
                }
                Expect(!caption.Contains(" jar of jam") || n == 1, "jar singular only for one: " + label);
            }
        }

        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 1) == "One fruit in your basket", "one fruit exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 12) == "Twelve fruit in your basket", "twelve exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 23) == "Twenty-three fruit in your basket", "twenty-three exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Jam, 1) == "One jar of jam in your pantry", "one jar exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Jam, 23) == "Twenty-three jars of jam in your pantry", "twenty-three jars exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 99) == "Ninety-nine fruit in your basket", "ninety-nine exact caption");
        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 100) == "100 fruit in your basket", "100 keeps digits");
        Expect(FamilyTable.Words(FamilyTableKind.Fruit, 120) == "120 fruit in your basket", "120 keeps digits");
    }

    private static void ThroughItems()
    {
        IReadOnlyList<FamilyTableItem> one = FamilyTable.Items(WithFood(1, 1));
        Expect(one.Count == 2 && one[0].Words == "One fruit in your basket", "one fruit through Items: " + one[0].Words);
        Expect(one[1].Words == "One jar of jam in your pantry", "one jar through Items: " + one[1].Words);

        IReadOnlyList<FamilyTableItem> twelve = FamilyTable.Items(WithFood(12, 23));
        Expect(twelve[0].Words == "Twelve fruit in your basket", "twelve through Items: " + twelve[0].Words);
        Expect(twelve[0].Total == 12 && twelve[0].Shown == 9, "twelve still shows 9 of 12");
        Expect(twelve[1].Words == "Twenty-three jars of jam in your pantry", "twenty-three jars through Items: " + twelve[1].Words);
        Expect(twelve[1].Total == 23 && twelve[1].Shown == 6, "23 jars still shows 6 of 23");

        IReadOnlyList<FamilyTableItem> ninetyNine = FamilyTable.Items(WithFood(99, 1));
        Expect(ninetyNine[0].Words == "Ninety-nine fruit in your basket", "99 through Items: " + ninetyNine[0].Words);
        Expect(ninetyNine[0].Total == 99, "the true 99 is kept");

        IReadOnlyList<FamilyTableItem> hundred = FamilyTable.Items(WithFood(100, 1));
        Expect(hundred[0].Words == "100 fruit in your basket", "100 through Items: " + hundred[0].Words);
        Expect(hundred[0].Total == 100 && hundred[0].Shown == FamilyTable.MaxFruitShown, "100 is counted in full");
    }

    public static int Run()
    {
        EveryCount();
        ThroughItems();
        return assertions;
    }
}
