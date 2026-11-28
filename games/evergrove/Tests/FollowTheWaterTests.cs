using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0401, idea 1: pins FollowTheWater, a least-thoughtful water-following player, on the drawn
/// chapter boards. Checks determinism, that every result is a stall or at least the fewest taps, that solved runs
/// really solve, that a solved board costs zero taps, that a one-turn-off board costs one tap, and the observed outcome per level.
/// Design measurement, not wired into play.
/// </summary>
internal static class FollowTheWaterTests
{
    private const int DrawCount = 12;
    private const int SeedLimit = 240;

    // Observed outcome for DrawByLevel(12, 240) at budget 2x fewest taps: every board stalls (-1).
    private static readonly int[] PinnedBudget2 = { -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1 };
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("FollowTheWaterTests failed: " + message);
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
        CheckDeterministic(boards, outcome2, 2);
        CheckDeterministic(boards, outcome4, 4);
        CheckResults(boards, 2, outcome2);
        CheckResults(boards, 4, outcome4);
        CheckSolvedBoard(boards[0]);
        CheckOneTurnBoard(boards);
        CheckChapterOutcome(seeds, outcome2);
        PrintBudget(seeds, boards, outcome2, 2);
        PrintBudget(seeds, boards, outcome4, 4);

        Console.WriteLine("FollowTheWaterTests: " + assertions + " assertions");
        return assertions;
    }

    private static int[] Outcome(LinkedForkBoard[] boards, int budgetFactor)
    {
        var result = new int[boards.Length];
        for (int i = 0; i < boards.Length; i++)
            result[i] = FollowTheWater.Taps(boards[i], budgetFactor * LinkedForkPlay.FewestTaps(boards[i]));
        return result;
    }

    // Two calls agree for every board.
    private static void CheckDeterministic(LinkedForkBoard[] boards, int[] outcome, int budgetFactor)
    {
        for (int i = 0; i < boards.Length; i++)
        {
            int again = FollowTheWater.Taps(boards[i], budgetFactor * LinkedForkPlay.FewestTaps(boards[i]));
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
            LinkedForkPlay play = FollowTheWater.Simulate(boards[i], budgetFactor * fewest);
            Expect(play != null, "a non-negative result replays on board " + i);
            if (play == null) continue;
            Expect(play.Solved, "the replayed water-following play is solved on board " + i);
            Expect(play.Taps == result, "the replayed tap count matches the result on board " + i);
        }
    }

    // A board already in its solution state costs zero taps.
    private static void CheckSolvedBoard(LinkedForkBoard source)
    {
        var solved = new ForkBoard(source.Board.Solution, source.Board.Solution);
        var board = new LinkedForkBoard(solved, source.A, source.B);
        Expect(FollowTheWater.Taps(board, 0) == 0, "a solved board takes zero taps");
    }

    // Solved except one leaf (not an axle end, not the spring) turned a quarter turn off: the water reaches
    // the leaf from its parent, so one tap solves it.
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
                LinkedForkPlay play = FollowTheWater.Simulate(board, 2);
                Expect(play != null && play.Solved, "the one-tap replay is solved");
                return;
            }
        }
        Expect(false, "a drawn board has a turnable leaf for the one-turn check");
    }

    // ChapterOutcome matches the per-board outcome, and the pinned budget 2 outcome has not drifted.
    private static void CheckChapterOutcome(int[] seeds, int[] outcome2)
    {
        int[] chapter = FollowTheWater.ChapterOutcome(DrawCount, SeedLimit, 2);
        Expect(chapter.Length == seeds.Length, "ChapterOutcome covers the drawn chapter");
        for (int i = 0; i < chapter.Length; i++)
        {
            Expect(chapter[i] == outcome2[i], "ChapterOutcome matches Taps on drawn board " + i);
            Expect(chapter[i] == PinnedBudget2[i], "budget 2 outcome for level " + (i + 1) + " is pinned");
        }
    }

    private static void PrintBudget(int[] seeds, LinkedForkBoard[] boards, int[] outcome, int budgetFactor)
    {
        Console.WriteLine("FollowTheWater budget " + budgetFactor + "x fewest:");
        for (int i = 0; i < seeds.Length; i++)
        {
            Console.WriteLine("  level " + (i + 1) + " seed " + seeds[i] + " fewest " +
                LinkedForkPlay.FewestTaps(boards[i]) + " result " + outcome[i]);
        }
        Console.WriteLine("  solved levels 1-4: " + SolvedIn(outcome, 0, 4) +
            ", 5-8: " + SolvedIn(outcome, 4, 8) + ", 9-12: " + SolvedIn(outcome, 8, 12));
    }

    private static int SolvedIn(int[] outcome, int from, int to)
    {
        int count = 0;
        for (int i = from; i < to && i < outcome.Length; i++)
            if (outcome[i] >= 0) count++;
        return count;
    }
}
