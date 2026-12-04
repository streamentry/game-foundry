using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Vision run 20261205-0101, idea 3: the almanac counts only real finds. A key is accepted only
/// when its suffix is exactly two ASCII digits inside the catalogue range, so damaged or hand-edited
/// keys ("tree-+5", "tree- 5", Arabic-Indic digits) never inflate the count.
/// </summary>
internal static class AlmanacKeyTests
{
    private static int assertions;

    private static readonly string[] Rejected =
    {
        "tree-+5", "tree- 5", "tree-5", "tree-٠٥", "flower-50", "build-100", "tree-0a",
    };

    private static readonly VillageChoice[] Families =
    {
        VillageChoice.ShadeTree, VillageChoice.Flowers, VillageChoice.Bridge,
    };

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Almanac key test failed: " + message);
    }

    public static int Run()
    {
        RejectsNonCanonicalKeys();
        AcceptsEveryCatalogueKey();
        JunkParseCountsOnlyRealFinds();
        RoundTripIsStable();
        return assertions;
    }

    private static void RejectsNonCanonicalKeys()
    {
        foreach (string key in Rejected)
            Expect(!Almanac.IsItemKey(key), "rejects the non-canonical key '" + key + "'");
    }

    private static void AcceptsEveryCatalogueKey()
    {
        foreach (VillageChoice family in Families)
            for (int i = 0; i < GardenCatalog.CountOf(family); i++)
            {
                string art = GardenCatalog.Get(family, i).Art;
                Expect(Almanac.IsItemKey(art), "accepts the catalogue key '" + art + "'");
            }
        Expect(Almanac.IsItemKey("tree-00") && Almanac.IsItemKey("tree-49") &&
            Almanac.IsItemKey("flower-00") && Almanac.IsItemKey("flower-49") &&
            Almanac.IsItemKey("build-00") && Almanac.IsItemKey("build-99"), "catalogue range edges are accepted");
    }

    private static void JunkParseCountsOnlyRealFinds()
    {
        var parts = new List<string>(Rejected);
        parts.Add("tree-03");
        parts.Add("build-42");
        parts.Add("flower-07");
        parts.Add("banana");
        Almanac junk = Almanac.Parse(string.Join(",", parts));
        Expect(junk.Count == 3, "junk parse keeps exactly the three real finds, got " + junk.Count);

        // Every real item plus every bad key: the count is the catalogue total, never more.
        var everything = new List<string>(Rejected);
        foreach (VillageChoice family in Families)
            for (int i = 0; i < GardenCatalog.CountOf(family); i++)
                everything.Add(GardenCatalog.Get(family, i).Art);
        Almanac full = Almanac.Parse(string.Join(",", everything));
        int total = GardenCatalog.CountOf(VillageChoice.ShadeTree) + GardenCatalog.CountOf(VillageChoice.Bridge) +
            GardenCatalog.CountOf(VillageChoice.Flowers);
        Expect(full.Count == total && total == GardenCatalog.Total, "full junk parse counts the catalogue total");
        Expect(full.Count == full.CountOf(VillageChoice.ShadeTree) + full.CountOf(VillageChoice.Flowers) +
            full.CountOf(VillageChoice.Bridge), "Count equals the sum of per-family counts");
    }

    private static void RoundTripIsStable()
    {
        Almanac junk = Almanac.Parse("tree-+5,tree-07,tree- 5,build-03,tree-0a,flower-49");
        string text = junk.Serialize();
        Expect(text == "build-03,flower-49,tree-07", "serialize keeps only real keys, sorted: " + text);
        Expect(Almanac.Parse(text).Serialize() == text && Almanac.Parse(text).Count == junk.Count,
            "Parse(Serialize()) is equal");
    }
}
