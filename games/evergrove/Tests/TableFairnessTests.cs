using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-2001 idea 3: everyone at the table gets a first move. On a fixed table each seat
/// starts floor or ceil of boards divided by players, in round-the-table order. Across seeded table resizes
/// (TakeTurns.KeepRotation, applied the way TreePlay.RememberTable applies it), every stretch at a fixed size
/// of two or more keeps each seat's starts within one. Whether a new stretch's first starter is the seat that
/// would have been next is counted and pinned, not assumed. Pure and deterministic.
/// </summary>
internal static class TableFairnessTests
{
    private static int assertions;

    private const int MaxSeeds = 200;
    private const int BoardsPerSession = 60;
    private const int PinnedResizes = 2113;
    private const int PinnedHeld = 1425;
    private const int PinnedNotHeld = 0;
    private const int PinnedSeatGone = 121;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("TableFairnessTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        FixedTableSharesTheStarts();
        AloneAlwaysStartsWithTheFirstPlayer();
        ResizedTablesStayFair();
        return assertions;
    }

    private static void FixedTableSharesTheStarts()
    {
        for (int players = 2; players <= 4; players++)
        {
            for (int boards = 1; boards <= 40; boards++)
            {
                int[] starts = new int[players];
                for (int b = 0; b < boards; b++)
                {
                    int seat = TakeTurns.StartingTurn(b, players);
                    Expect(seat == b % players, "board " + b + " of " + players + " players must start round the table");
                    starts[seat]++;
                }

                int floor = boards / players;
                int ceil = (boards + players - 1) / players;
                for (int seat = 0; seat < players; seat++)
                {
                    Expect(starts[seat] == floor || starts[seat] == ceil,
                        "seat " + seat + " of " + players + " starts " + starts[seat] + " of " + boards
                        + " boards, outside floor " + floor + " and ceil " + ceil);
                }
            }
        }
    }

    private static void AloneAlwaysStartsWithTheFirstPlayer()
    {
        for (int boards = 0; boards <= 40; boards++)
            Expect(TakeTurns.StartingTurn(boards, 1) == 0, "alone, board " + boards + " must start with seat 0");
    }

    private static void ResizedTablesStayFair()
    {
        int resizes = 0;
        int held = 0;
        int notHeld = 0;
        int seatGone = 0;

        for (int seed = 1; seed <= MaxSeeds; seed++)
        {
            var rng = new System.Random(seed);
            int players = rng.Next(1, 5);
            int boardsTogether = 0;
            int[] segment = new int[TakeTurns.MaxPlayers];
            int segmentBoards = 0;
            bool checkFirstStarter = false;
            int expectedNext = 0;

            for (int board = 0; board < BoardsPerSession; board++)
            {
                if (board > 0 && rng.Next(6) == 0)
                {
                    int next = TakeTurns.StartingTurn(boardsTogether, players);
                    int newPlayers = rng.Next(1, 5);
                    boardsTogether = TakeTurns.KeepRotation(boardsTogether, players, newPlayers);
                    resizes++;

                    players = newPlayers;
                    Array.Clear(segment, 0, segment.Length);
                    segmentBoards = 0;
                    expectedNext = next;
                    checkFirstStarter = players >= 2 && next < players;
                    if (players >= 2 && next >= players) seatGone++;
                }

                int start = TakeTurns.StartingTurn(boardsTogether, players);
                if (players <= 1)
                {
                    Expect(start == 0, "seed " + seed + " board " + board + ": alone must start with seat 0");
                    continue;
                }

                if (checkFirstStarter)
                {
                    if (start == expectedNext) held++;
                    else notHeld++;
                    checkFirstStarter = false;
                }

                Expect(start >= 0 && start < players, "seed " + seed + " board " + board + ": starter out of range");
                segment[start]++;
                segmentBoards++;
                boardsTogether++;

                if (segmentBoards >= players)
                {
                    int min = int.MaxValue;
                    int max = int.MinValue;
                    for (int seat = 0; seat < players; seat++)
                    {
                        min = Math.Min(min, segment[seat]);
                        max = Math.Max(max, segment[seat]);
                    }

                    Expect(max - min <= 1, "seed " + seed + " board " + board + ": seat starts differ by "
                        + (max - min) + " within one stretch of " + players + " players");
                }
            }
        }

        bool pinned = resizes == PinnedResizes && held == PinnedHeld && notHeld == PinnedNotHeld && seatGone == PinnedSeatGone;
        Expect(pinned, "measured resizes " + resizes + ", first starter held " + held + ", not held " + notHeld
            + ", seat gone " + seatGone + " (pinned " + PinnedResizes + "/" + PinnedHeld + "/" + PinnedNotHeld + "/" + PinnedSeatGone + ")");
    }
}
