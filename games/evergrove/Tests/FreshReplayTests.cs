using System;
using System.Collections.Generic;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Vision run 20261209-2031, idea 1: a replay of a water thing never deals the solved stream
/// dealt just before it. Old seeds repeat a stream often at every tier; the fresh seeds never do
/// back to back, and every dealt board keeps exactly one answer.
/// </summary>
internal static class FreshReplayTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("FreshReplayTests failed: " + message);
    }

    private const int Gardens = 20;
    private const int Items = 12;
    private const int Deals = 10;

    private static int BaseSeed(int garden, int item) { return garden * 1000 + item * 7 + 1; }

    private static int DealTier(int baseTier, int deal)
    {
        return ReplayBoards.Tier(baseTier, deal == 0 ? 0 : deal - 1);
    }

    private static int CountOldRepeats(int baseTier)
    {
        int repeats = 0;
        for (int g = 1; g <= Gardens; g++)
            for (int i = 0; i < Items; i++)
            {
                string previous = null;
                for (int d = 0; d < Deals; d++)
                {
                    int tier = DealTier(baseTier, d);
                    string key = ReplayBoards.StreamKey(TreePuzzles.For(ReplayBoards.Seed(BaseSeed(g, i), d), tier));
                    if (previous != null && key == previous) repeats++;
                    previous = key;
                }
            }
        return repeats;
    }

    private static int CountNewRepeats(int baseTier)
    {
        int repeats = 0;
        for (int g = 1; g <= Gardens; g++)
            for (int i = 0; i < Items; i++)
            {
                string previous = null;
                for (int d = 0; d < Deals; d++)
                {
                    int tier = DealTier(baseTier, d);
                    int raw = ReplayBoards.Seed(BaseSeed(g, i), d);
                    int seed = d == 0 ? raw : ReplayBoards.FreshWaterSeed(raw, tier, previous);
                    Puzzle board = TreePuzzles.For(seed, tier);
                    string key = ReplayBoards.StreamKey(board);
                    if (previous != null && key == previous) repeats++;
                    previous = key;
                }
            }
        return repeats;
    }

    private static void CheckNewBoardsHaveOneAnswer(int baseTier)
    {
        for (int g = 1; g <= Gardens; g++)
            for (int i = 0; i < Items; i++)
            {
                string previous = null;
                for (int d = 0; d < Deals; d++)
                {
                    int tier = DealTier(baseTier, d);
                    int raw = ReplayBoards.Seed(BaseSeed(g, i), d);
                    int seed = d == 0 ? raw : ReplayBoards.FreshWaterSeed(raw, tier, previous);
                    Puzzle board = TreePuzzles.For(seed, tier);
                    Expect(PipeRules.CountSolutions(board, 2) == 1,
                        "board has one answer (tier " + baseTier + ", garden " + g + ", item " + i + ", deal " + d + ")");
                    previous = ReplayBoards.StreamKey(board);
                }
            }
    }

    private static string FindHubSource()
    {
        string relative = Path.Combine("Assets", "Scripts", "Unity", "EvergroveApp.Hub.cs");
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                foreach (string candidate in new[] { Path.Combine(dir, relative), Path.Combine(dir, "games", "evergrove", relative) })
                    if (File.Exists(candidate)) return candidate;
                dir = Path.GetDirectoryName(dir);
            }
        }
        return null;
    }

    public static int Run()
    {
        assertions = 0;

        // Old behaviour: the raw seeds repeat a stream back to back (the finding this idea fixes).
        int oldTier0 = CountOldRepeats(0);
        int oldTier1 = CountOldRepeats(1);
        int oldTier2 = CountOldRepeats(2);
        Console.WriteLine("old consecutive repeats: tier0 " + oldTier0 + ", tier1 " + oldTier1 + ", tier2 " + oldTier2);
        Expect(oldTier0 > 0, "old seeds repeat a water stream back to back at tier 0 (the finding)");

        // New behaviour: no consecutive repeats at any base tier, one answer per board.
        int newTier0 = CountNewRepeats(0);
        int newTier1 = CountNewRepeats(1);
        int newTier2 = CountNewRepeats(2);
        Console.WriteLine("new consecutive repeats: tier0 " + newTier0 + ", tier1 " + newTier1 + ", tier2 " + newTier2);
        Expect(newTier0 == 0, "no consecutive repeat at base tier 0");
        Expect(newTier1 == 0, "no consecutive repeat at base tier 1");
        Expect(newTier2 == 0, "no consecutive repeat at base tier 2");
        CheckNewBoardsHaveOneAnswer(0);
        CheckNewBoardsHaveOneAnswer(1);
        CheckNewBoardsHaveOneAnswer(2);

        // Deal 0 keeps the raw seed: the first play is the thing's own board.
        int firstRaw = ReplayBoards.Seed(BaseSeed(1, 0), 0);
        Expect(firstRaw == BaseSeed(1, 0), "deal 0 uses the thing's own seed");

        // FreshWaterSeed contract.
        int s = BaseSeed(3, 5);
        int t = 0;
        Expect(ReplayBoards.FreshWaterSeed(s, t, "") == s, "empty lastStream keeps the seed");
        Expect(ReplayBoards.FreshWaterSeed(s, t, null) == s, "null lastStream keeps the seed");

        string ownKey = ReplayBoards.StreamKey(TreePuzzles.For(s, t));
        int stepped = ReplayBoards.FreshWaterSeed(s, t, ownKey);
        Expect(stepped != s, "a seed whose stream was just played steps away");
        Expect(ReplayBoards.StreamKey(TreePuzzles.For(stepped, t)) != ownKey, "the stepped seed deals a different stream");
        Expect(ReplayBoards.FreshWaterSeed(s, t, ownKey) == stepped, "same inputs give the same seed");

        string otherKey = null;
        for (int x = 1; x < 100 && otherKey == null; x++)
        {
            string key = ReplayBoards.StreamKey(TreePuzzles.For(s + x * 31, t));
            if (key != ownKey) otherKey = key;
        }
        Expect(otherKey != null, "found a stream different from the seed's own");
        Expect(ReplayBoards.FreshWaterSeed(s, t, otherKey) == s, "a different lastStream leaves the seed unchanged");

        // Source check: the Hub wires the fresh seed and passes the replay flag through.
        string hub = FindHubSource();
        Expect(hub != null, "EvergroveApp.Hub.cs found from the working directory or the test binary");
        if (hub != null)
        {
            string source = File.ReadAllText(hub);
            Expect(source.Contains("ReplayBoards.DealWater("), "Hub calls ReplayBoards.DealWater( (keeps the fresh-stream rule, vision 20261211-0101)");
            Expect(source.Contains("replay: replay"), "Hub passes replay: replay");
        }

        return assertions;
    }
}
