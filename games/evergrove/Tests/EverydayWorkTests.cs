using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261211-0101, idea 1: an everyday board always asks for at least three turns.
/// DealWater steps a water seed until the board starts with EverydayFloor misaligned tiles; a seed that
/// already passes is kept. Every dealt board keeps exactly one answer, and a replay never repeats the
/// stream dealt just before it.
/// </summary>
internal static class EverydayWorkTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("EverydayWorkTests failed: " + message);
    }

    private const int Seeds = 4000;
    private const int ReplaySeeds = 1000;
    private const int UniquenessSeeds = 300;

    public static int Run()
    {
        assertions = 0;
        int changed = 0;

        for (int seed = 0; seed < Seeds; seed++)
        {
            for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
            {
                int dealt = ReplayBoards.DealWater(seed, tier, "", false);
                Puzzle board = TreePuzzles.For(dealt, tier);

                Expect(ReplayBoards.Misaligned(board) >= ReplayBoards.EverydayFloor,
                    "seed " + seed + " tier " + tier + " deals fewer than 3 misaligned tiles");
                Expect(!PipeRules.IsComplete(board, board.Initial),
                    "seed " + seed + " tier " + tier + " deals a complete board");

                if (seed < UniquenessSeeds)
                    Expect(PipeRules.CountSolutions(board, 2) == 1,
                        "seed " + seed + " tier " + tier + " does not have exactly one answer");

                if (ReplayBoards.Misaligned(TreePuzzles.For(seed, tier)) >= ReplayBoards.EverydayFloor)
                    Expect(dealt == seed,
                        "seed " + seed + " tier " + tier + " already passes but was changed");

                if (tier == 0 && dealt != seed) changed++;
            }
        }

        Expect(changed == 26, "tier-0 changed seed count is " + changed + ", expected 26");

        for (int seed = 0; seed < ReplaySeeds; seed++)
        {
            for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
            {
                string last = ReplayBoards.StreamKey(TreePuzzles.For(seed, tier));
                int dealt = ReplayBoards.DealWater(seed, tier, last, true);
                Puzzle board = TreePuzzles.For(dealt, tier);

                Expect(ReplayBoards.StreamKey(board) != last,
                    "replay of seed " + seed + " tier " + tier + " repeats the previous stream");
                Expect(ReplayBoards.Misaligned(board) >= ReplayBoards.EverydayFloor,
                    "replay of seed " + seed + " tier " + tier + " deals fewer than 3 misaligned tiles");
            }
        }

        for (int seed = 0; seed < 200; seed++)
        {
            int first = ReplayBoards.DealWater(seed, 0, "", false);
            int second = ReplayBoards.DealWater(seed, 0, "", false);
            Expect(first == second, "DealWater is not deterministic for seed " + seed);
        }

        Console.WriteLine("EverydayWorkTests: " + changed + " of " + Seeds + " tier-0 seeds changed (floor " + ReplayBoards.EverydayFloor + ")");
        return assertions;
    }
}
