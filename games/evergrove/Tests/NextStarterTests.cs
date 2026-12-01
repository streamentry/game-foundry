using System;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Pins the solved-together line that names who starts the next board (vision run 20261128-2101, idea 3):
/// alone or one seat says only the solved sentence, the starter wraps round the table, nothing throws,
/// and TreePlay.Turns.cs passes the next starter and the table's size into the line.
/// </summary>
internal static class NextStarterTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("NextStarterTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        Expect(TakeTurns.SpokenSolved(2, 1, 2) == "Solved together, both of you. Honey starts the next one.",
            "the example line reads as written");
        Expect(TakeTurns.SpokenSolved(1, 0, 4) == "", "alone says nothing, even with a table size");
        Expect(TakeTurns.SpokenSolved(0, 0, 3) == "", "zero players says nothing");
        Expect(TakeTurns.SpokenSolved(3, 1, 1) == TakeTurns.SpokenSolved(3),
            "one seat gives only the old solved sentence");
        Expect(TakeTurns.SpokenSolved(4, 2, 0) == TakeTurns.SpokenSolved(4), "zero seats gives only the old sentence");

        string[] names = { "Leaf", "Honey", "Sky", "Rose" };
        for (int players = 2; players <= 4; players++)
        {
            for (int seats = 2; seats <= 4; seats++)
            {
                for (int nextTurn = -5; nextTurn <= 9; nextTurn++)
                {
                    string line = TakeTurns.SpokenSolved(players, nextTurn, seats);
                    // Vision run 20261129-0001, idea 2: fewer movers than seats never says "all".
                    string prefix = (players >= seats ? TakeTurns.SpokenSolved(seats) : FewerSolved(players, seats)) + " ";
                    Expect(line.StartsWith(prefix, StringComparison.Ordinal), "line starts with the solved sentence");
                    Expect(line.EndsWith(" starts the next one.", StringComparison.Ordinal), "line ends with the starter sentence");
                    int count = seats;
                    int who = ((nextTurn % count) + count) % count;
                    string expected = prefix + names[who] + " starts the next one.";
                    Expect(line == expected,
                        "players " + players + " seats " + seats + " next " + nextTurn + " names " + names[who]);
                }
            }
        }

        Expect(TakeTurns.SpokenSolved(2, int.MinValue, 4).Length > 0, "the smallest next turn does not throw");
        Expect(TakeTurns.SpokenSolved(2, int.MaxValue, 4).EndsWith(" starts the next one.", StringComparison.Ordinal),
            "the largest next turn does not throw");
        Expect(TakeTurns.SpokenSolved(2, 1, int.MaxValue) == TakeTurns.SpokenSolved(2, 1, 4),
            "a huge table reads as four seats");

        // Source pin: the solved caption passes the next starter and the table's size.
        string turns = Script("Unity/TreePlay.Turns.cs");
        Expect(turns.Contains("TakeTurns.SpokenSolved(Players, OpeningTurn(), tablePlayers)"),
            "TableSolved names the next starter with the table's size");

        return assertions;
    }

    private static string FewerSolved(int moved, int seats)
    {
        if (moved == 2 && seats == 3) return "Solved together, two of the three of you.";
        if (moved == 2 && seats == 4) return "Solved together, two of the four of you.";
        if (moved == 3 && seats == 4) return "Solved together, three of the four of you.";
        throw new Exception("NextStarterTests: no fewer-than-all line for " + moved + " of " + seats);
    }

    private static string Script(string relative)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            for (var dir = new DirectoryInfo(start); dir != null; dir = dir.Parent)
            {
                string path = Path.Combine(dir.FullName, "games", "evergrove", "Assets", "Scripts", relative);
                if (File.Exists(path)) return File.ReadAllText(path);
            }
        }
        throw new Exception("NextStarterTests: " + relative + " not found from " + Directory.GetCurrentDirectory());
    }
}
