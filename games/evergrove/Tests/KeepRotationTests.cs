using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0401, idea 3: joining the table keeps the rotation. When the table changes size,
/// the next starter stays the next person round the table if their seat still exists (TakeTurns.KeepRotation),
/// and the rotation then continues from there.
/// </summary>
internal static class KeepRotationTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("KeepRotationTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        JoiningKeepsTheNextStarter();
        LeavingKeepsTheSeatWhenItStillExists();
        AloneOrOutOfRangeIsZero();
        ExhaustiveMatchesTheRule();
        RotationContinuesAfterAJoin();
        FairAcrossAJoin();
        return assertions;
    }

    private static void JoiningKeepsTheNextStarter()
    {
        Expect(TakeTurns.StartingTurn(TakeTurns.KeepRotation(3, 2, 3), 3) == 1,
            "two players after three boards: a third joins and seat 1 starts next");
    }

    private static void LeavingKeepsTheSeatWhenItStillExists()
    {
        Expect(TakeTurns.StartingTurn(TakeTurns.KeepRotation(2, 3, 2), 2) == 0,
            "three to two with seat 2 next: the rotation restarts at seat 0");
    }

    private static void AloneOrOutOfRangeIsZero()
    {
        for (int old = 1; old <= TakeTurns.MaxPlayers; old++)
            for (int b = 0; b <= 8; b++)
                Expect(TakeTurns.KeepRotation(b, old, 1) == 0, "any table going alone keeps no rotation");

        int[] targets = { 0, 5, -1, int.MinValue, int.MaxValue };
        foreach (int target in targets)
            for (int b = 0; b <= 8; b++)
                Expect(TakeTurns.KeepRotation(b, 2, target) == 0,
                    "target size " + target + " keeps no rotation");
    }

    private static void ExhaustiveMatchesTheRule()
    {
        for (int old = 1; old <= 4; old++)
            for (int next = 1; next <= 4; next++)
                for (int b = 0; b <= 24; b++)
                {
                    int s = TakeTurns.StartingTurn(b, old);
                    int expected = (next > 1 && s < next) ? s : 0;
                    int kept = TakeTurns.KeepRotation(b, old, next);
                    Expect(kept == expected, "old " + old + ", new " + next + ", boards " + b + " keeps " + expected);
                    Expect(TakeTurns.StartingTurn(kept, next) == expected,
                        "old " + old + ", new " + next + ", boards " + b + " starts at " + expected);
                }

        int[] boards = { int.MinValue, -1, int.MaxValue };
        foreach (int b in boards)
            for (int old = -1; old <= 5; old++)
                for (int next = -1; next <= 5; next++)
                {
                    int kept = TakeTurns.KeepRotation(b, old, next);
                    Expect(kept >= 0 && kept < TakeTurns.MaxPlayers, "extreme inputs stay in range");
                }
    }

    private static void RotationContinuesAfterAJoin()
    {
        for (int old = 1; old <= 3; old++)
            for (int b = 0; b <= 12; b++)
            {
                int next = old + 1;
                int r = TakeTurns.KeepRotation(b, old, next);
                for (int k = 0; k < 2 * next; k++)
                {
                    int seat = TakeTurns.StartingTurn(r + k, next);
                    int after = TakeTurns.StartingTurn(r + k + 1, next);
                    Expect(after == (seat + 1) % next, "after a join, boards go round the table in order");
                }
                Expect(TakeTurns.StartingTurn(r, next) == r, "the first board after a join starts at the kept seat");
            }
    }

    private static void FairAcrossAJoin()
    {
        // Two people play three boards (starters 0, 1, 0); a third joins; three more boards follow.
        int boardsTogether = 0;
        var starters = new System.Collections.Generic.List<int>();
        for (int i = 0; i < 3; i++)
        {
            starters.Add(TakeTurns.StartingTurn(boardsTogether, 2));
            boardsTogether++;
        }

        boardsTogether = TakeTurns.KeepRotation(boardsTogether, 2, 3);
        for (int i = 0; i < 3; i++)
        {
            starters.Add(TakeTurns.StartingTurn(boardsTogether, 3));
            boardsTogether++;
        }

        for (int i = 1; i < starters.Count; i++)
            Expect(starters[i] != starters[i - 1], "no seat starts two boards in a row (board " + (i + 1) + ")");

        bool[] started = new bool[3];
        foreach (int s in starters) started[s] = true;
        for (int seat = 0; seat < 3; seat++)
            Expect(started[seat], "seat " + seat + " starts at least one board");
    }
}
