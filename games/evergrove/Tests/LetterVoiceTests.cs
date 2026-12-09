using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261210-0101, idea 3: a family letter signed "Orin" is announced by Mira, never by Orin.
/// </summary>
internal static class LetterVoiceTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("LetterVoiceTests failed: " + message);
    }

    private static void Speaker()
    {
        Expect(GardenNote.LetterSpeaker("Grandma") == "Orin", "a relative's letter is announced by Orin");
        Expect(GardenNote.LetterSpeaker("Orin") == "Mira", "a letter signed Orin is announced by Mira");
        Expect(GardenNote.LetterSpeaker("orin") == "Mira", "lower-case Orin is announced by Mira");
        Expect(GardenNote.LetterSpeaker("  ORIN ") == "Mira", "spaced upper-case ORIN is announced by Mira");
        Expect(GardenNote.LetterSpeaker("Orinda") == "Orin", "Orinda is not Orin");
        Expect(GardenNote.LetterSpeaker(null) == "Orin", "a null sender falls back to Orin");
        Expect(GardenNote.LetterSpeaker("Mira") == "Orin", "a letter signed Mira is announced by Orin");
    }

    private static void EndToEnd()
    {
        WorldModel orinLetter = WorldModel.New(PlayMode.Living);
        Expect(orinLetter.KeepNote("Orin", "The beans are up."), "keep a letter signed Orin");
        GardenNote fromOrin = GardenNote.For(orinLetter, true);
        Expect(fromOrin != null && fromOrin.From == "Mira", "a letter signed Orin is announced by Mira");
        Expect(fromOrin != null && fromOrin.Body.Contains("from Orin"), "the body still names the sender Orin");

        WorldModel nanaLetter = WorldModel.New(PlayMode.Living);
        Expect(nanaLetter.KeepNote("Nana", "The beans are up."), "keep a letter signed Nana");
        GardenNote fromNana = GardenNote.For(nanaLetter, true);
        Expect(fromNana != null && fromNana.From == "Orin", "a letter signed Nana is announced by Orin");
    }

    public static int Run()
    {
        Speaker();
        EndToEnd();
        return assertions;
    }
}
