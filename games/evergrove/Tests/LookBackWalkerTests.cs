using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0801, idea 1: pins LookBackWalker, a water-following player that looks back when the water
/// stalls, on the drawn chapter boards. Checks determinism, that every result is a stall or at least the fewest taps,
/// that solved runs really solve, that a solved board costs zero taps, that ChapterOutcome matches the per-board
/// results, and the observed outcome per level. Design measurement, not wired into play.
/// </summary>
internal static class LookBackWalkerTests
{
    private const int DrawCount = 12;
    private const int SeedLimit = 240;

    // Observed outcome for DrawByLevel(12, 240) at budget 2x and 4x fewest taps: every board stalls (-1).
    private static readonly int[] PinnedBudget2 = { -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1 };
    private static readonly int[] PinnedBudget4 = { -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1 };
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("LookBackWalkerTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        int[] seeds = LinkedForkChapter.DrawByLevel(DrawCount, SeedLimit);
        Expect(seeds.Length == DrawCount, "DrawByLevel(12, 240) gives twelve seeds");

        var boards = new LinkedForkBoard[seeds.Length];
        for (int i = 0; i < seeds.Length; i++)
        {
            boards[i] = LinkedForks.Generate(seeds[i]);
            Expect(boards[i] != null, "a drawn seed generates a board");
        }

        int[] outcome2 = Outcome(boards, 2);
        int[] outcome4 = Outcome(boards, 4);
        PrintBudget(seeds, boards, outcome2, 2);
        PrintBudget(seeds, boards, outcome4, 4);
        PrintGentleFirm(outcome4);

        CheckDeterministic(boards, outcome2, 2);
        CheckDeterministic(boards, outcome4, 4);
        CheckResults(boards, 2, outcome2);
        CheckResults(boards, 4, outcome4);
        CheckSolvedBoard(boards[0]);
        CheckChapterOutcome(seeds, outcome2, outcome4);
        CheckOneTurnBoard(boards);
        CheckStepBBoard(boards);

        Console.WriteLine("LookBackWalkerTests: " + assertions + " assertions");
        return assertions;
    }

    private static int[] Outcome(LinkedForkBoard[] boards, int budgetFactor)
    {
        var result = new int[boards.Length];
        for (int i = 0; i < boards.Length; i++)
            result[i] = LookBackWalker.Taps(boards[i], budgetFactor * LinkedForkPlay.FewestTaps(boards[i]));
        return result;
    }

    // Two calls agree for every board.
    private static void CheckDeterministic(LinkedForkBoard[] boards, int[] outcome, int budgetFactor)
    {
        for (int i = 0; i < boards.Length; i++)
        {
            int again = LookBackWalker.Taps(boards[i], budgetFactor * LinkedForkPlay.FewestTaps(boards[i]));
            Expect(again == outcome[i], "Taps is deterministic on drawn board " + i);
        }
    }

    // Every result is a stall (-1) or at least the fewest taps; a non-negative result replays to a solved state.
    private static void CheckResults(LinkedForkBoard[] boards, int budgetFactor, int[] outcome)
    {
        for (int i = 0; i < boards.Length; i++)
        {
            int fewest = LinkedForkPlay.FewestTaps(boards[i]);
            int result = outcome[i];
            Expect(result == -1 || result >= fewest, "result is -1 or at least FewestTaps on board " + i);
            if (result < 0) continue;
            Expect(result <= budgetFactor * fewest, "a solved result stays within the budget on board " + i);
            LinkedForkPlay play = LookBackWalker.Simulate(boards[i], budgetFactor * fewest);
            Expect(play != null, "a non-negative result replays on board " + i);
            if (play == null) continue;
            Expect(play.Solved, "the replayed look-back play is solved on board " + i);
            Expect(play.Taps == result, "the replayed tap count matches the result on board " + i);
        }
    }

    // A board already in its solution state costs zero taps.
    private static void CheckSolvedBoard(LinkedForkBoard source)
    {
        var solved = new ForkBoard(source.Board.Solution, source.Board.Solution);
        var board = new LinkedForkBoard(solved, source.A, source.B);
        Expect(LookBackWalker.Taps(board, 0) == 0, "a solved board takes zero taps");
    }

    // Solved except one leaf (not an axle end) turned a quarter turn off: one tap solves it, and the look-back walker
    // follows the water to it exactly as FollowTheWater does.
    private static void CheckOneTurnBoard(LinkedForkBoard[] boards)
    {
        foreach (LinkedForkBoard source in boards)
        {
            ForkBoard fork = source.Board;
            for (int leaf = 1; leaf < fork.CellCount; leaf++)
            {
                if (leaf == source.A || leaf == source.B) continue;
                if (ForkBoards.PortCount(fork.Solution[leaf]) != 1) continue;
                int[] initial = (int[])fork.Solution.Clone();
                initial[leaf] = ForkBoards.Rotate(fork.Solution[leaf], 3);
                var board = new LinkedForkBoard(new ForkBoard(fork.Solution, initial), source.A, source.B);
                Expect(LinkedForkPlay.FewestTaps(board) == 1, "one turned leaf needs one tap");
                Expect(FollowTheWater.Taps(board, 2) == 1, "the water follows to the turned leaf in one tap");
                Expect(LookBackWalker.Taps(board, 2) == 1, "the look-back walker solves the turned leaf in one tap");
                LinkedForkPlay play = LookBackWalker.Simulate(board, 2);
                Expect(play != null && play.Solved, "the one-tap look-back replay is solved");
                Console.WriteLine("LookBackWalker one-turn board: seed-derived leaf " + leaf + ", taps 1");
                return;
            }
        }
        Expect(false, "a drawn board has a turnable leaf for the one-turn check");
    }

    // A board where the water stalls (step A alone) but the look-back walker solves it: a mis-turned cell
    // (or pair of cells) that FollowTheWater cannot reach. Found by a fixed search, so it is deterministic.
    private static void CheckStepBBoard(LinkedForkBoard[] boards)
    {
        LinkedForkBoard found = null;
        string description = null;
        foreach (LinkedForkBoard source in boards)
        {
            found = FindStepBBoard(source, out description);
            if (found != null) break;
        }
        if (found == null)
        {
            Console.WriteLine("LookBackWalker step-B board: none found in the drawn chapter (check skipped)");
            return;
        }
        int fewest = LinkedForkPlay.FewestTaps(found);
        int budget = 4 * fewest;
        Expect(FollowTheWater.Taps(found, budget) == -1, "the water alone stalls on the step-B board");
        int taps = LookBackWalker.Taps(found, budget);
        Expect(taps >= fewest && taps <= budget, "the look-back walker solves the step-B board within budget");
        LinkedForkPlay play = LookBackWalker.Simulate(found, budget);
        Expect(play != null && play.Solved, "the step-B replay is solved");
        Console.WriteLine("LookBackWalker step-B board: " + description + ", fewest " + fewest + ", walker taps " + taps);
    }

    // Single then double mis-turns over one drawn board, in cell order; the first where the water stalls and the
    // look-back walker solves within 4x fewest taps. Null when none is found.
    private static LinkedForkBoard FindStepBBoard(LinkedForkBoard source, out string description)
    {
        ForkBoard fork = source.Board;
        description = null;
        for (int c = 0; c < fork.CellCount; c++)
        {
            if (c == source.A || c == source.B) continue;
            for (int t = 1; t <= 3; t++)
            {
                int[] initial = (int[])fork.Solution.Clone();
                initial[c] = ForkBoards.Rotate(fork.Solution[c], t);
                if (initial[c] == fork.Solution[c]) continue;
                var board = new LinkedForkBoard(new ForkBoard(fork.Solution, initial), source.A, source.B);
                if (IsStepBBoard(board))
                {
                    description = "cell " + c + " turned " + t;
                    return board;
                }
            }
        }
        for (int c = 0; c < fork.CellCount; c++)
        {
            if (c == source.A || c == source.B) continue;
            for (int d = c + 1; d < fork.CellCount; d++)
            {
                if (d == source.A || d == source.B) continue;
                for (int t = 1; t <= 3; t++)
                {
                    for (int u = 1; u <= 3; u++)
                    {
                        int[] initial = (int[])fork.Solution.Clone();
                        initial[c] = ForkBoards.Rotate(fork.Solution[c], t);
                        initial[d] = ForkBoards.Rotate(fork.Solution[d], u);
                        var board = new LinkedForkBoard(new ForkBoard(fork.Solution, initial), source.A, source.B);
                        if (IsStepBBoard(board))
                        {
                            description = "cells " + c + " turned " + t + " and " + d + " turned " + u;
                            return board;
                        }
                    }
                }
            }
        }
        return null;
    }

    private static bool IsStepBBoard(LinkedForkBoard board)
    {
        int budget = 4 * LinkedForkPlay.FewestTaps(board);
        if (FollowTheWater.Taps(board, budget) != -1) return false;
        LinkedForkPlay play = LookBackWalker.Simulate(board, budget);
        return play != null && play.Solved;
    }

    // ChapterOutcome matches the per-board outcome at both budgets, and the pinned outcomes have not drifted.
    private static void CheckChapterOutcome(int[] seeds, int[] outcome2, int[] outcome4)
    {
        int[] chapter2 = LookBackWalker.ChapterOutcome(DrawCount, SeedLimit, 2);
        int[] chapter4 = LookBackWalker.ChapterOutcome(DrawCount, SeedLimit, 4);
        Expect(chapter2.Length == seeds.Length && chapter4.Length == seeds.Length, "ChapterOutcome covers the drawn chapter");
        for (int i = 0; i < seeds.Length; i++)
        {
            Expect(chapter2[i] == outcome2[i], "ChapterOutcome at 2x matches Taps on drawn board " + i);
            Expect(chapter4[i] == outcome4[i], "ChapterOutcome at 4x matches Taps on drawn board " + i);
            Expect(chapter2[i] == PinnedBudget2[i], "budget 2 outcome for level " + (i + 1) + " is pinned");
            Expect(chapter4[i] == PinnedBudget4[i], "budget 4 outcome for level " + (i + 1) + " is pinned");
        }
    }

    private static void PrintBudget(int[] seeds, LinkedForkBoard[] boards, int[] outcome, int budgetFactor)
    {
        Console.WriteLine("LookBackWalker budget " + budgetFactor + "x fewest:");
        for (int i = 0; i < seeds.Length; i++)
        {
            Console.WriteLine("  level " + (i + 1) + " seed " + seeds[i] + " fewest " +
                LinkedForkPlay.FewestTaps(boards[i]) + " result " + outcome[i]);
        }
        Console.WriteLine("  solved levels 1-4: " + SolvedIn(outcome, 0, 4) +
            ", 5-8: " + SolvedIn(outcome, 4, 8) + ", 9-12: " + SolvedIn(outcome, 8, 12));
    }

    private static void PrintGentleFirm(int[] outcome4)
    {
        Console.WriteLine("LookBackWalker at 4x: gentle (levels 1-6) solved " + SolvedIn(outcome4, 0, 6) +
            " of 6, firm (levels 7-12) solved " + SolvedIn(outcome4, 6, 12) + " of 6");
    }

    private static int SolvedIn(int[] outcome, int from, int to)
    {
        int count = 0;
        for (int i = from; i < to && i < outcome.Length; i++)
            if (outcome[i] >= 0) count++;
        return count;
    }
}
