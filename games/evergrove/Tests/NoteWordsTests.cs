using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261205-0101 ideas 4 and 5: a garden note fits a lock screen (two lines, 110 characters)
/// and reads in good English (a/an for count names, "A cutting of ..." for mass and plural names).
/// </summary>
internal static class NoteWordsTests
{
    private const int LockScreenBudget = 110;
    // Longest note body over every nursery kind and a 24-letter sender: the letter, measured 2026-12-05 (idea 4).
    private const int LongestBodyLength = 90;

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("Note words test failed: " + message);
    }

    private static readonly string[] Pressure = { "hurry", "miss", "waiting", "don't forget" };

    private static bool VowelStart(string word)
    {
        return word.Length > 0 && "aeiouAEIOU".IndexOf(word[0]) >= 0;
    }

    private static void CheckBody(string body, string label)
    {
        Expect(body.Length <= LockScreenBudget, label + ": fits a lock screen (" + body.Length + "): " + body);
        Expect(body.IndexOf('!') < 0, label + ": no exclamation: " + body);
        string lower = body.ToLowerInvariant();
        foreach (string word in Pressure)
            Expect(!lower.Contains(word), label + ": no pressure (" + word + "): " + body);
        string[] words = body.Split(' ');
        Expect(!(words[0] == "A" && words.Length > 1 && VowelStart(words[1])),
            label + ": never \"A\" before a vowel: " + body);
    }

    private static WorldModel GiftedWorld(int kind)
    {
        WorldSnapshot snapshot = WorldModel.New(PlayMode.Living).Export();
        snapshot.gifts = new[] { kind };
        Expect(WorldModel.TryRestore(snapshot, out WorldModel world), "restore with a cutting of kind " + kind);
        return world;
    }

    public static int Run()
    {
        int longest = 0;

        // Idea 5 and idea 4, for every nursery kind: the cutting note in the basket.
        for (int kind = 0; kind < Nursery.Kinds; kind++)
        {
            string name = Nursery.Item(kind).Name;
            GardenNote note = GardenNote.For(GiftedWorld(kind), false);
            Expect(note != null && note.Target == NoteTarget.Basket, "kind " + kind + " gives a basket note");
            CheckBody(note.Body, "cutting " + kind + " " + name);
            Expect(note.Body.Contains(name), "the name still appears verbatim: " + name);
            if (ItemWords.Mass(name) || ItemWords.Plural(name))
                Expect(!note.Body.StartsWith("A " + name + " cutting", StringComparison.Ordinal),
                    "no \"A \" + mass or plural name + cutting for " + name);
            longest = Math.Max(longest, note.Body.Length);
        }

        // Idea 4: a letter from a sender with exactly FamilyParcel.MaxNameLength letters.
        string sender = "Abcdefghijklmnopqrstuvwx";
        Expect(sender.Length == FamilyParcel.MaxNameLength && FamilyParcel.ValidName(sender),
            "sender is exactly the maximum name length");
        WorldSnapshot letterSnapshot = WorldModel.New(PlayMode.Living).Export();
        letterSnapshot.letters = new[] { "The pears are in." };
        letterSnapshot.letterFrom = new[] { sender };
        Expect(WorldModel.TryRestore(letterSnapshot, out WorldModel letterWorld), "restore with a 24-letter sender");
        GardenNote letter = GardenNote.For(letterWorld, true);
        Expect(letter != null && letter.Target == NoteTarget.Letterbox && letter.Body.Contains(sender),
            "letter from the 24-letter sender");
        CheckBody(letter.Body, "letter");
        longest = Math.Max(longest, letter.Body.Length);

        // Idea 4: measured longest body, pinned.
        Expect(longest == LongestBodyLength, "longest body is " + longest + ", pinned at " + LongestBodyLength);

        // Idea 5: explicit cases.
        Expect(GardenNote.CuttingBody("apple tree") == "An apple tree cutting is in your basket, ready for a good spot.",
            "a count name starting with a vowel gets \"An\"");
        Expect(GardenNote.CuttingBody("oak") == "An oak cutting is in your basket, ready for a good spot.",
            "a short vowel-initial count name gets \"An\"");
        Expect(GardenNote.CuttingBody("rowan") == "A rowan cutting is in your basket, ready for a good spot.",
            "a consonant count name gets \"A\"");
        Expect(GardenNote.CuttingBody("lavender") == "A cutting of lavender is in your basket, ready for a good spot.",
            "a mass name gets \"A cutting of\"");
        Expect(GardenNote.CuttingBody("irises") == "A cutting of irises is in your basket, ready for a good spot.",
            "a plural name gets \"A cutting of\"");
        Expect(GardenNote.CuttingBody("Scots pine") == "A Scots pine cutting is in your basket, ready for a good spot.",
            "a capitalised name keeps its capital");

        return assertions;
    }
}
