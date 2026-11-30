using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0001, idea 2: "all of you" is said only when every seat moved on the board. Over every
/// player count, table size and next starter, the solved line names the seats that moved, never says "all"
/// or "both" for fewer than the table, and never throws.
/// </summary>
internal static class AllOfYouTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("AllOfYouTests failed: " + message);
    }

    private static string SolvedWords(int moved, int seats)
    {
        if (moved == 2 && seats == 2) return "Solved together, both of you.";
        if (moved == 3 && seats == 3) return "Solved together, all three of you.";
        if (moved == 4 && seats == 4) return "Solved together, all four of you.";
        if (moved == 2 && seats == 3) return "Solved together, two of the three of you.";
        if (moved == 2 && seats == 4) return "Solved together, two of the four of you.";
        if (moved == 3 && seats == 4) return "Solved together, three of the four of you.";
        throw new Exception("AllOfYouTests: no line for " + moved + " of " + seats);
    }

    public static int Run()
    {
        assertions = 0;
        string[] names = { "Leaf", "Honey", "Sky", "Rose" };

        for (int players = -1; players <= 6; players++)
        {
            for (int seats = -1; seats <= 6; seats++)
            {
                for (int nextTurn = -5; nextTurn <= 9; nextTurn++)
                {
                    string line = TakeTurns.SpokenSolved(players, nextTurn, seats);
                    int clampedSeats = seats > TakeTurns.MaxPlayers ? TakeTurns.MaxPlayers : seats;

                    bool saysAll = line.Contains("all") || line.Contains("both");
                    Expect(!saysAll || players >= clampedSeats,
                        "players " + players + " seats " + seats + " must not say all or both: " + line);

                    if (players <= 1)
                    {
                        Expect(line == "", "players " + players + " says nothing");
                    }
                    else if (seats <= 1)
                    {
                        Expect(line == TakeTurns.SpokenSolved(players),
                            "players " + players + " seats " + seats + " gives only the old sentence");
                    }
                    else
                    {
                        int moved = players > clampedSeats ? clampedSeats : players;
                        int who = ((nextTurn % clampedSeats) + clampedSeats) % clampedSeats;
                        string expected = SolvedWords(moved, clampedSeats) + " " + names[who] + " starts the next one.";
                        Expect(line == expected,
                            "players " + players + " seats " + seats + " next " + nextTurn + ": " + line);
                    }
                }
            }
        }

        // The named cases from the brief, exactly.
        Expect(TakeTurns.SpokenSolved(2, 1, 4) == "Solved together, two of the four of you. Honey starts the next one.",
            "two of four names Honey");
        Expect(TakeTurns.SpokenSolved(3, 0, 3) == "Solved together, all three of you. Leaf starts the next one.",
            "all three of three names Leaf");
        Expect(TakeTurns.SpokenSolved(3, 0, 4) == "Solved together, three of the four of you. Leaf starts the next one.",
            "three of four names Leaf");

        Expect(TakeTurns.SpokenSolved(2, int.MinValue, 4).Length > 0, "the smallest starter does not throw");
        Expect(TakeTurns.SpokenSolved(int.MaxValue, int.MaxValue, int.MaxValue) == TakeTurns.SpokenSolved(4, int.MaxValue, 4),
            "the largest inputs read as four of four");
        Expect(TakeTurns.SpokenSolved(int.MinValue, int.MinValue, int.MinValue) == "", "the smallest inputs say nothing");

        return assertions;
    }
}
