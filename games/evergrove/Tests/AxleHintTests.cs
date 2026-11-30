using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261128-2101, idea 1: pins TapsLeft and HintCell on the axle board. Hints solve by the fewest
/// taps, never point at the axle's far end, and undo restores the count. Not wired into play.
/// </summary>
internal static class AxleHintTests
{
    private const int SeedCount = 60;
    private const int MinBoards = 30;
    private const int ScrambleTrials = 4;
    private const int MaxScramble = 20;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("AxleHintTests failed: " + message);
    }

    // xorshift32 with a nonzero state, advanced through a ref so every draw is deterministic.
    private static int Roll(ref uint state, int below)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return (int)(state % (uint)below);
    }

    private static bool AxleExact(int[] masks, LinkedForkBoard board)
    {
        ForkBoard fork = board.Board;
        return masks[board.A] == fork.Solution[board.A] && masks[board.B] == fork.Solution[board.B];
    }

    public static int Run()
    {
        assertions = 0;
        int boards = 0;
        for (int seed = 1; seed <= SeedCount; seed++)
        {
            LinkedForkBoard board = LinkedForks.Generate(seed);
            if (board == null) continue;
            boards++;
            CheckStart(board);
            SolvesFromStart(board);
            SolvesScrambled(board, seed);
        }
        Expect(boards >= MinBoards, "at least thirty seeds generate a board");
        Console.WriteLine("AxleHintTests: " + assertions + " assertions");
        return assertions;
    }

    // Before any tap: TapsLeft equals FewestTaps, and HintCell is -1 exactly when solved.
    private static void CheckStart(LinkedForkBoard board)
    {
        var play = new LinkedForkPlay(board);
        Expect(play.TapsLeft() == LinkedForkPlay.FewestTaps(board), "TapsLeft equals FewestTaps before any tap");
        Expect((play.HintCell() == -1) == play.Solved, "HintCell is -1 iff solved at the start");
    }

    // Following hints from the start solves in exactly FewestTaps taps.
    private static void SolvesFromStart(LinkedForkBoard board)
    {
        var play = new LinkedForkPlay(board);
        int expected = LinkedForkPlay.FewestTaps(board);
        int taps = FollowHints(play, board, expected);
        Expect(taps == expected, "hint play takes exactly FewestTaps taps");
    }

    // From reachable states (random taps, each with an undo check), hints solve in exactly TapsLeft taps.
    private static void SolvesScrambled(LinkedForkBoard board, int seed)
    {
        uint rng = 0x9E3779B9u ^ (uint)seed;
        int cells = board.Board.CellCount;
        for (int trial = 0; trial < ScrambleTrials; trial++)
        {
            var play = new LinkedForkPlay(board);
            int steps = Roll(ref rng, MaxScramble + 1);
            for (int step = 0; step < steps; step++)
            {
                int cell = Roll(ref rng, cells);
                int left = play.TapsLeft();
                play.Tap(cell);
                Expect(play.Undo(), "undo after a tap succeeds");
                Expect(play.TapsLeft() == left, "undo restores the previous TapsLeft");
                play.Tap(cell);
            }
            int measured = play.TapsLeft();
            int taps = FollowHints(play, board, measured);
            Expect(taps == measured, "hints solve a scrambled state in exactly TapsLeft taps");
        }
    }

    // Follows HintCell until it returns -1, checking every hint on the way. Returns the number of taps made.
    private static int FollowHints(LinkedForkPlay play, LinkedForkBoard board, int limit)
    {
        int taps = 0;
        int cell = play.HintCell();
        while (cell != -1)
        {
            Expect(taps < limit, "hint play stays within its tap budget");
            Expect(cell != board.B, "HintCell never returns the far axle end");
            int[] masks = play.Masks;
            if (cell == board.A)
                Expect(!AxleExact(masks, board), "HintCell returns the axle only when its shared turn count is above zero");
            else
                Expect(masks[cell] != board.Board.Solution[cell], "HintCell returns only a cell that still needs a turn");

            int before = play.TapsLeft();
            Expect(play.Tap(cell), "a hinted tap is accepted");
            Expect(play.TapsLeft() == before - 1, "a hinted tap lowers TapsLeft by exactly one");
            taps++;
            cell = play.HintCell();
        }
        Expect(play.TapsLeft() == 0, "hints stop only when nothing is left to turn");
        Expect(play.Solved, "hints stop only on a solved board");
        return taps;
    }
}
