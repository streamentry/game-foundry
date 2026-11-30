using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0401 idea 3: the four take-turns seat names must be words a seven-year-old already
/// reads. Seat 0 is "leaf" (was "sage"). Guards letters only, length, an early-reader word list, distinct
/// names, no name being a prefix of another, wrap-around, and no table line still saying "sage".
/// </summary>
internal static class SeatNameTests
{
    private const int MaxNameLength = 5;
    private const int Players = 4;

    // Everyday words a seven-year-old reads at an early-reader level.
    private static readonly string[] EarlyReaderWords =
    {
        "leaf", "sky", "rose", "honey", "sun", "sea", "moss", "fern", "plum", "pear",
        "snow", "rain", "stone", "wood", "berry",
    };

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SeatNameTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        var names = new string[TurnPalette.Count];
        for (int turn = 0; turn < TurnPalette.Count; turn++)
        {
            names[turn] = TurnPalette.Name(turn);
        }

        for (int turn = 0; turn < TurnPalette.Count; turn++)
        {
            string name = names[turn];
            Expect(IsLowercaseLetters(name), "seat " + turn + " name \"" + name + "\" is lowercase letters only");
            Expect(name.Length <= MaxNameLength,
                "seat " + turn + " name \"" + name + "\" is at most " + MaxNameLength + " letters");
            Expect(Array.IndexOf(EarlyReaderWords, name) >= 0,
                "seat " + turn + " name \"" + name + "\" is in the early-reader word list");
        }

        Expect(names[0] == "leaf", "seat 0 is leaf");

        for (int i = 0; i < names.Length; i++)
        {
            for (int j = 0; j < names.Length; j++)
            {
                if (i == j) continue;
                Expect(names[i] != names[j], "seats " + i + " and " + j + " have distinct names");
                Expect(!names[j].StartsWith(names[i], StringComparison.Ordinal),
                    "seat " + i + " name \"" + names[i] + "\" is not a prefix of \"" + names[j] + "\"");
            }
        }

        Expect(TurnPalette.Name(Players) == TurnPalette.Name(0), "Name(4) wraps to Name(0)");
        Expect(TurnPalette.Name(-1) == TurnPalette.Name(3), "Name(-1) wraps to Name(3)");

        Expect(TakeTurns.Spoken(0, 2).StartsWith("Leaf's turn", StringComparison.Ordinal),
            "Spoken(0, 2) starts with \"Leaf's turn\"");

        // No table line for one to four players still names seat 0 as sage.
        for (int players = 1; players <= Players; players++)
        {
            for (int turn = 0; turn < Players; turn++)
            {
                AssertNoSage(TakeTurns.Spoken(turn, players), "Spoken " + turn + " of " + players);
                AssertNoSage(TakeTurns.SpokenStart(turn, players), "SpokenStart " + turn + " of " + players);
                AssertNoSage(TakeTurns.SpokenBack(turn, players), "SpokenBack " + turn + " of " + players);
                AssertNoSage(TakeTurns.SpokenHint(turn, players), "SpokenHint " + turn + " of " + players);
                AssertNoSage(TakeTurns.TableCaption(players, turn), "TableCaption " + turn + " of " + players);
                AssertNoSage(TakeTurns.SpokenSolved(players, turn, players), "SpokenSolved " + turn + " of " + players);
            }
            AssertNoSage(TakeTurns.TableCaption(players), "TableCaption of " + players);
        }

        return assertions;
    }

    private static void AssertNoSage(string line, string where)
    {
        Expect(line == null || (line.IndexOf("Sage", StringComparison.Ordinal) < 0
            && line.IndexOf("sage", StringComparison.Ordinal) < 0),
            where + " does not say sage: \"" + line + "\"");
    }

    private static bool IsLowercaseLetters(string text)
    {
        if (string.IsNullOrEmpty(text)) return false;
        foreach (char c in text)
        {
            if (c < 'a' || c > 'z') return false;
        }
        return true;
    }
}
