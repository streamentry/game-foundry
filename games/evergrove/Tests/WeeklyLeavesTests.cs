using System;
using System.Diagnostics;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0801, idea 1: the weekly logic board measures the deepest leaves. For gardens 1..3
/// and ISO weeks 1..52 of 2026, the weekly deal of Sudoku, Sums and Doorstep must sit at WeeklyBoard.Tier
/// and measure DifficultyChoice.Levels leaves. Water, Plots and StreamPath keep their SeedFor seed and
/// the weekly tier. Deals are deterministic. Prints how many raw weekly seeds measured under 3 leaves
/// before the search, so the owner can see whether the search changes anything.
/// </summary>
internal static class WeeklyLeavesTests
{
    private static readonly int[] Gardens = { 1, 2, 3 };
    private static readonly PuzzleKind[] LogicKinds = { PuzzleKind.Sudoku, PuzzleKind.Sums, PuzzleKind.Doorstep };
    private static readonly PuzzleKind[] SizeKinds = { PuzzleKind.Water, PuzzleKind.Plots, PuzzleKind.StreamPath };
    private const int Year = 2026;
    private const int Weeks = 52;

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("WeeklyLeavesTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        var clock = Stopwatch.StartNew();

        Expect(DifficultyChoice.Levels == 3, "the deepest level is leaves 3");
        foreach (PuzzleKind kind in LogicKinds) CheckLogicKind(kind);
        foreach (PuzzleKind kind in SizeKinds) CheckSizeKind(kind);

        clock.Stop();
        Console.WriteLine("WeeklyLeavesTests: " + (Gardens.Length * Weeks * (LogicKinds.Length + SizeKinds.Length))
            + " weekly deals checked in " + clock.ElapsedMilliseconds + " ms");
        return assertions;
    }

    private static void CheckLogicKind(PuzzleKind kind)
    {
        int under = 0;
        int boards = 0;
        foreach (int garden in Gardens)
        {
            for (int week = 1; week <= Weeks; week++)
            {
                int raw = WeeklyBoard.SeedFor(garden, kind, WeeklyBoard.Week(Year, week));
                boards++;
                if (DifficultyChoice.LeavesOf(kind, raw, WeeklyBoard.Tier) < DifficultyChoice.Levels) under++;
            }
        }
        Console.WriteLine("Weekly raw seeds under " + DifficultyChoice.Levels + " leaves, " + kind + ": "
            + under + " of " + boards + " (before the search)");

        foreach (int garden in Gardens)
        {
            for (int week = 1; week <= Weeks; week++)
            {
                int weekKey = WeeklyBoard.Week(Year, week);
                DifficultyChoice.Deal deal = WeeklyBoard.Deal(garden, kind, weekKey);
                Expect(deal.Tier == WeeklyBoard.Tier, kind + " weekly deal is at the weekly tier");
                Expect(deal.Level == DifficultyChoice.Levels, kind + " weekly deal is at the deepest level");
                Expect(DifficultyChoice.LeavesOf(kind, deal.Seed, deal.Tier) == DifficultyChoice.Levels,
                    kind + " garden " + garden + " week " + week + " measures " + DifficultyChoice.Levels + " leaves");

                if (week != 1) continue; // the search is the slow part; one repeat per garden proves determinism
                DifficultyChoice.Deal again = WeeklyBoard.Deal(garden, kind, weekKey);
                Expect(again.Seed == deal.Seed && again.Tier == deal.Tier,
                    kind + " weekly deal is deterministic");
            }
        }
    }

    private static void CheckSizeKind(PuzzleKind kind)
    {
        foreach (int garden in Gardens)
        {
            for (int week = 1; week <= Weeks; week++)
            {
                int weekKey = WeeklyBoard.Week(Year, week);
                DifficultyChoice.Deal deal = WeeklyBoard.Deal(garden, kind, weekKey);
                Expect(deal.Seed == WeeklyBoard.SeedFor(garden, kind, weekKey),
                    kind + " keeps its SeedFor seed");
                Expect(deal.Tier == WeeklyBoard.Tier, kind + " keeps the weekly tier");
            }
        }
    }
}
