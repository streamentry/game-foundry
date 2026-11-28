using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261128-1901, idea 3: the take-turns token's long-press caption names exactly what
/// the next tap does, for every table size, and out-of-range counts clamp.
/// </summary>
internal static class TableCaptionTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("TableCaptionTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        // The four exact captions.
        Expect(TakeTurns.TableCaption(1) == "Playing alone. Tap to take turns with someone.", "alone");
        Expect(TakeTurns.TableCaption(2) == "Two at the table. Tap for three.", "two");
        Expect(TakeTurns.TableCaption(3) == "Three at the table. Tap for four.", "three");
        Expect(TakeTurns.TableCaption(4) == "Four at the table. Tap to play alone.", "four");

        // Clamping: below one reads as alone, above four as four.
        Expect(TakeTurns.TableCaption(0) == TakeTurns.TableCaption(1), "zero clamps to alone");
        Expect(TakeTurns.TableCaption(-3) == TakeTurns.TableCaption(1), "a negative count clamps to alone");
        Expect(TakeTurns.TableCaption(9) == TakeTurns.TableCaption(4), "nine clamps to four");

        // Each caption's promise matches the next tap: alone -> someone, 2 -> three, 3 -> four, 4 -> alone.
        for (int players = 1; players <= TakeTurns.MaxPlayers; players++)
        {
            int next = TakeTurns.NextPlayers(players);
            string word = next == 1 ? "alone" : next == 2 ? "someone" : next == 3 ? "three" : "four";
            Expect(TakeTurns.TableCaption(players).Contains(word),
                "the caption for " + players + " names the next table (" + word + ")");
        }

        // Vision run 20261129-0001, idea 3: the caption also says whose turn it is.
        Expect(TakeTurns.TableCaption(2, 1) == "Two at the table, Honey's turn. Tap for three.", "two, Honey");
        Expect(TakeTurns.TableCaption(2, 0) == "Two at the table, Sage's turn. Tap for three.", "two, Sage");
        Expect(TakeTurns.TableCaption(3, 0) == "Three at the table, Sage's turn. Tap for four.", "three, Sage");
        Expect(TakeTurns.TableCaption(3, 2) == "Three at the table, Sky's turn. Tap for four.", "three, last seat");
        Expect(TakeTurns.TableCaption(4, 0) == "Four at the table, Sage's turn. Tap to play alone.", "four, Sage");
        Expect(TakeTurns.TableCaption(4, 3) == "Four at the table, Rose's turn. Tap to play alone.", "four, last seat");

        // Alone ignores the turn.
        Expect(TakeTurns.TableCaption(1, 0) == TakeTurns.TableCaption(1), "alone ignores turn zero");
        Expect(TakeTurns.TableCaption(1, 3) == TakeTurns.TableCaption(1), "alone ignores a later turn");
        Expect(TakeTurns.TableCaption(0, 2) == TakeTurns.TableCaption(1), "zero players is alone whatever the turn");

        // Negative and huge turns wrap into range and never throw.
        Expect(TakeTurns.TableCaption(2, -1) == TakeTurns.TableCaption(2, 1), "minus one wraps to the last of two");
        Expect(TakeTurns.TableCaption(4, -1) == TakeTurns.TableCaption(4, 3), "minus one wraps to the last of four");
        Expect(TakeTurns.TableCaption(4, -4) == TakeTurns.TableCaption(4, 0), "minus four wraps to the first of four");
        Expect(TakeTurns.TableCaption(4, int.MinValue) == TakeTurns.TableCaption(4, 0), "the smallest turn does not throw");
        Expect(TakeTurns.TableCaption(3, int.MinValue) == TakeTurns.TableCaption(3, 1), "the smallest turn wraps for three");
        Expect(TakeTurns.TableCaption(4, int.MaxValue) == TakeTurns.TableCaption(4, 3), "the largest turn wraps for four");
        Expect(TakeTurns.TableCaption(3, int.MaxValue) == TakeTurns.TableCaption(3, 1), "the largest turn wraps for three");

        // Counts above four read as four.
        Expect(TakeTurns.TableCaption(9, 2) == TakeTurns.TableCaption(4, 2), "nine reads as four");
        Expect(TakeTurns.TableCaption(5, 1) == TakeTurns.TableCaption(4, 1), "five reads as four");

        // For every table of two to four and every seat, the caption names the colour Spoken names.
        for (int players = 2; players <= TakeTurns.MaxPlayers; players++)
        {
            for (int turn = 0; turn <= 3; turn++)
            {
                string caption = TakeTurns.TableCaption(players, turn);
                string spoken = TakeTurns.Spoken(turn, players);
                string colour = spoken.Substring(0, spoken.IndexOf('\''));
                Expect(caption.Contains(colour + "'s turn"),
                    "caption for " + players + " at turn " + turn + " names " + colour);
            }
        }

        return assertions;
    }
}
