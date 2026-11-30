using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0001, idea 1: pins ForkBoards.WetCells and LinkedForkPlay.Wet on the axle boards. Wet cells
/// are checked against a brute-force rule, followed through hint play to a solved board, and checked after undo.
/// Not wired into play.
/// </summary>
internal static class AxleWaterTests
{
    private const int DrawCount = 12;
    private const int SeedLimit = 240;
    private const int HintGuard = 200;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("AxleWaterTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        int[] seeds = LinkedForkChapter.DrawByLevel(DrawCount, SeedLimit);
        Expect(seeds.Length == DrawCount, "DrawByLevel(12, 240) gives twelve seeds");
        foreach (int seed in seeds)
        {
            LinkedForkBoard board = LinkedForks.Generate(seed);
            Expect(board != null, "a drawn seed generates a board");
            if (board == null) continue;
            CheckStart(board);
            FollowToSolved(board);
        }
        CheckSmallBoard();
        CheckArguments();
        Console.WriteLine("AxleWaterTests: " + assertions + " assertions");
        return assertions;
    }

    // Neighbour of a cell in a direction (0 north, 1 east, 2 south, 3 west), or -1 off the grid.
    private static int Step(int edge, int cell, int direction)
    {
        int row = cell / edge, col = cell % edge;
        switch (direction)
        {
            case 0: row--; break;
            case 1: col++; break;
            case 2: row++; break;
            default: col--; break;
        }
        return row >= 0 && row < edge && col >= 0 && col < edge ? row * edge + col : -1;
    }

    private static bool HasPort(int mask, int direction)
    {
        return ((mask >> direction) & 1) != 0;
    }

    private static bool SameWet(bool[] a, bool[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++)
            if (a[i] != b[i]) return false;
        return true;
    }

    private static int CountWet(bool[] wet)
    {
        int count = 0;
        foreach (bool w in wet) if (w) count++;
        return count;
    }

    // Brute-force check of the wet set: the spring is wet; a wet cell other than the spring has a wet neighbour with a
    // facing port pair; a dry cell has no wet neighbour with a facing port pair.
    private static void CheckWetRule(int[] masks, int edge, bool[] wet)
    {
        Expect(wet.Length == masks.Length, "wet array has one entry per cell");
        Expect(wet[0], "the spring is always wet");
        for (int cell = 0; cell < masks.Length; cell++)
        {
            bool wetFacing = false;
            for (int d = 0; d < 4; d++)
            {
                int j = Step(edge, cell, d);
                if (j < 0) continue;
                if (HasPort(masks[cell], d) && HasPort(masks[j], (d + 2) % 4) && wet[j]) wetFacing = true;
            }
            if (cell != 0 && wet[cell])
                Expect(wetFacing, "a wet cell has a wet neighbour with a facing port");
            if (!wet[cell])
                Expect(!wetFacing, "a dry cell has no wet neighbour with a facing port");
        }
    }

    // Checks Wet() against the brute-force rule and against WetCells on the current masks.
    private static void CheckPlay(LinkedForkPlay play, int edge)
    {
        int[] masks = play.Masks;
        bool[] wet = play.Wet();
        CheckWetRule(masks, edge, wet);
        Expect(SameWet(wet, ForkBoards.WetCells(masks, edge)), "Wet() equals WetCells on the current masks");
    }

    // At the start, the spring is wet, the wet set follows the rule, and not every cell is wet.
    // Also checks that Wet() returns a copy: mutating the result does not change the next call.
    private static void CheckStart(LinkedForkBoard board)
    {
        var play = new LinkedForkPlay(board);
        int edge = board.Board.Size;
        CheckPlay(play, edge);
        int cells = board.Board.CellCount;
        Expect(CountWet(play.Wet()) < cells, "not every cell is wet at the start");

        bool[] first = play.Wet();
        bool[] snapshot = (bool[])first.Clone();
        for (int i = 0; i < first.Length; i++) first[i] = !first[i];
        bool[] second = play.Wet();
        Expect(!ReferenceEquals(first, second), "Wet() returns a fresh array each call");
        Expect(SameWet(second, snapshot), "mutating a Wet() result does not change the next call");
    }

    // Follows HintCell until solved, checking the wet rule after each tap. Solved means every cell is wet.
    // After one undo from solved, Wet() again matches WetCells and the rule.
    private static void FollowToSolved(LinkedForkBoard board)
    {
        var play = new LinkedForkPlay(board);
        int edge = board.Board.Size;
        int guard = 0;
        int cell = play.HintCell();
        while (cell != -1)
        {
            Expect(guard++ < HintGuard, "hint play ends within the guard");
            Expect(play.Tap(cell), "a hinted tap is accepted");
            CheckPlay(play, edge);
            cell = play.HintCell();
        }
        Expect(play.Solved, "following hints solves the board");
        bool[] solvedWet = play.Wet();
        Expect(CountWet(solvedWet) == board.Board.CellCount, "every cell is wet once solved");

        Expect(play.Undo(), "undo after solving succeeds");
        CheckPlay(play, edge);
        Expect(SameWet(play.Wet(), ForkBoards.WetCells(play.Masks, edge)), "after undo, Wet() equals WetCells(Masks, size)");
    }

    // Hand-built 2x2 grid: cell 0 opens east to cell 1, which opens west, so cells 0 and 1 are wet and 2 and 3 dry.
    // Cell 0 opening east alone, with no matching port on cell 1, leaves only the spring wet.
    private static void CheckSmallBoard()
    {
        const int east = 1 << 1;
        const int west = 1 << 3;
        bool[] matched = ForkBoards.WetCells(new[] { east, west, 0, 0 }, 2);
        Expect(matched.Length == 4, "2x2 wet array has four cells");
        Expect(matched[0] && matched[1], "spring and its facing neighbour are wet");
        Expect(!matched[2] && !matched[3], "cells with no path from the spring are dry");

        bool[] unmatched = ForkBoards.WetCells(new[] { east, 0, 0, 0 }, 2);
        Expect(unmatched[0] && !unmatched[1], "an unmatched port does not wet its neighbour");
        Expect(!unmatched[2] && !unmatched[3], "cells beyond an unmatched port stay dry");

        bool[] single = ForkBoards.WetCells(new[] { 0 }, 1);
        Expect(single.Length == 1 && single[0], "a 1x1 board wets its spring");
    }

    private static bool Throws(Action action)
    {
        try
        {
            action();
            return false;
        }
        catch (ArgumentException)
        {
            return true;
        }
    }

    private static void CheckArguments()
    {
        Expect(Throws(() => ForkBoards.WetCells(null, 2)), "WetCells throws ArgumentException for null masks");
        Expect(Throws(() => ForkBoards.WetCells(new int[3], 2)), "WetCells throws ArgumentException for the wrong length");
        Expect(Throws(() => ForkBoards.WetCells(new int[0], 0)), "WetCells throws ArgumentException for edge 0");
        Expect(Throws(() => ForkBoards.WetCells(new int[4], -1)), "WetCells throws ArgumentException for a negative edge");
        Expect(!Throws(() => ForkBoards.WetCells(new int[4], 2)), "WetCells accepts a 2x2 board of zero masks");
    }
}
