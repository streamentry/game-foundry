using System;
using Evergrove.Core;

/// <summary>Vision run 20261206-0100, idea 5: an unfound first says which first it is.</summary>
internal static class ShelfSpokenTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ShelfSpokenTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        Expect(MemoryShelf.Spoken(new Keepsake { Label = "Your first letter", Kept = true }) == "Your first letter",
            "a kept first reads as its label");
        Expect(MemoryShelf.Spoken(new Keepsake { Label = "Your first letter", Kept = false }) == "Not yet: your first letter.",
            "an unfound first names itself");
        Expect(MemoryShelf.Spoken(null) == "Not yet.", "null is safe");
        Expect(MemoryShelf.Spoken(new Keepsake { Label = null }) == "Not yet.", "null label is safe");
        Expect(MemoryShelf.Spoken(new Keepsake { Label = "" }) == "Not yet.", "empty label is safe");
        Expect(MemoryShelf.Spoken(new Keepsake { Label = "A lantern.", Kept = false }) == "Not yet: a lantern.",
            "one closing full stop");

        Keepsake[] shelf = MemoryShelf.For(WorldModel.New(PlayMode.Living));
        var seen = new System.Collections.Generic.HashSet<string>();
        string[] pressure = { "hurry", "miss", "don't", "only", "last chance" };
        foreach (Keepsake k in shelf)
        {
            string line = MemoryShelf.Spoken(k);
            Expect(!k.Kept && line.StartsWith("Not yet: "), "a fresh garden's slots are all unfound");
            Expect(seen.Add(line), "unique line: " + line);
            Expect(line.Length < 70, "short enough: " + line);
            Expect(line.IndexOf('!') < 0, "no exclamation mark: " + line);
            foreach (string word in pressure)
                Expect(line.IndexOf(word, StringComparison.OrdinalIgnoreCase) < 0, "no pressure word '" + word + "': " + line);
        }
        return assertions;
    }
}
