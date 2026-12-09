using System;
using System.Collections.Generic;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Vision run 20261209-2031, idea 5: a screen reader must never speak the name of an unfound
/// almanac item. The spoken text says "Not found yet." plus the growth hint, and a found item
/// says its capitalised name.
/// </summary>
internal static class AlmanacSpokenTests
{
    // Set to false only for a local run before the Journal wiring lands; must be true when finished.
    private const bool CheckWiring = true;

    private const string JournalPath = "Assets/Scripts/Unity/EvergroveApp.Journal.cs";

    private static int assertions;

    private static readonly VillageChoice[] Families =
    {
        VillageChoice.ShadeTree, VillageChoice.Flowers, VillageChoice.Bridge,
    };

    private static readonly string[] Wheres =
    {
        "In the nursery now", "Comes to the nursery in time", "In a garden yet to come",
    };

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("AlmanacSpokenTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        int checkedItems = 0;
        foreach (VillageChoice family in Families)
        {
            int count = GardenCatalog.CountOf(family);
            for (int i = 0; i < count; i++)
            {
                GardenItem item = GardenCatalog.Get(family, i);
                checkedItems++;
                CheckFound(item);
                foreach (string where in Wheres) CheckUnfound(item, where);
            }
        }
        Expect(checkedItems == GardenCatalog.Total, "every catalogue item was checked (" + checkedItems + ")");

        Expect(Almanac.Spoken(null, false, null) == "Not found yet.", "null where gives exactly Not found yet.");
        Expect(Almanac.Spoken(null, false, "") == "Not found yet.", "empty where gives exactly Not found yet.");
        Expect(Almanac.Spoken(GardenCatalog.Get(VillageChoice.ShadeTree, 0), false, null) == "Not found yet.",
            "null where on a real item gives exactly Not found yet.");
        Expect(Almanac.Spoken(null, true, "In the nursery now") == "", "null found item speaks nothing");

        if (CheckWiring) CheckJournalWiring();

        Console.WriteLine("AlmanacSpokenTests: " + checkedItems + " items checked, " + assertions + " assertions passed.");
        return assertions;
    }

    private static void CheckFound(GardenItem item)
    {
        string name = item.Name;
        string expected = char.ToUpperInvariant(name[0]) + name.Substring(1);
        string spoken = Almanac.Spoken(item, true, "In the nursery now");
        Expect(spoken == expected, "found item speaks its capitalised name: " + name);
    }

    private static void CheckUnfound(GardenItem item, string where)
    {
        string name = item.Name;
        string spoken = Almanac.Spoken(item, false, where);
        string tag = name + " / " + where;
        Expect(spoken.StartsWith("Not found yet.", StringComparison.Ordinal), "starts with Not found yet: " + tag);
        Expect(spoken.Contains(where.TrimEnd('.')), "contains the where text: " + tag);
        Expect(spoken.IndexOf(name, StringComparison.OrdinalIgnoreCase) < 0, "does not contain the item name: " + tag);

        HashSet<string> whereWords = WordsOf(where);
        foreach (string word in WordsOf(name))
        {
            if (word.Length <= 3 || whereWords.Contains(word)) continue;
            Expect(!WordsOf(spoken).Contains(word), "does not contain name word '" + word + "': " + tag);
        }
    }

    private static HashSet<string> WordsOf(string text)
    {
        var words = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var current = new System.Text.StringBuilder();
        foreach (char c in text)
        {
            if (char.IsLetter(c)) current.Append(c);
            else if (current.Length > 0) { words.Add(current.ToString().ToLowerInvariant()); current.Clear(); }
        }
        if (current.Length > 0) words.Add(current.ToString().ToLowerInvariant());
        return words;
    }

    private static void CheckJournalWiring()
    {
        string path = null;
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null && path == null)
            {
                foreach (string candidate in new[] { Path.Combine(dir, JournalPath), Path.Combine(dir, "games", "evergrove", JournalPath) })
                    if (path == null && File.Exists(candidate)) path = candidate;
                dir = Path.GetDirectoryName(dir);
            }
            if (path != null) break;
        }
        Expect(path != null, "found EvergroveApp.Journal.cs from the working directory or the test binary");
        string source = File.ReadAllText(path);
        Expect(source.Contains("Almanac.Spoken("), "AlmanacPage source calls Almanac.Spoken(");
    }
}
