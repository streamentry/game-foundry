using System;

namespace Evergrove.Core
{
    /// <summary>
    /// I259/I260: replays that stay fresh and deepen. The first play of a thing is always
    /// its own board (seeded by garden and place, so a relative helping plays the same one).
    /// Each replay deals a different seed; a replay of a water thing also steps away from the
    /// stream dealt just before it (FreshWaterSeed). Every few replays the thing's puzzle grows
    /// one tier harder, up to the hardest. Depth is the reward, the economy stays as it is
    /// (first solve always pays more than any replay).
    /// </summary>
    public static class ReplayBoards
    {
        public const int ReplaysPerTier = 3;

        /// <summary>
        /// Odd prime step between candidate water seeds, so each step moves to a new place in
        /// the seed space rather than a neighbouring one.
        /// </summary>
        public const int StepPrime = 104729;

        public static int Seed(int baseSeed, int replays)
        {
            if (replays <= 0) return baseSeed;
            unchecked { return baseSeed + replays * 7919 + 13; }
        }

        public static int Tier(int baseTier, int replays)
        {
            int tier = baseTier + Math.Max(0, replays) / ReplaysPerTier;
            return Math.Max(0, Math.Min(TreePuzzles.Tiers - 1, tier));
        }

        /// <summary>
        /// The identity of a water board's solved stream: its size, tile kinds and answer.
        /// Two boards with the same key are the same puzzle, whatever the scramble.
        /// </summary>
        public static string StreamKey(Puzzle p)
        {
            if (p == null) return "";
            return p.Size + ":" + string.Join(",", p.Kinds) + "|" + string.Join(",", p.Solution);
        }

        /// <summary>
        /// Replays only: a replay of a water thing must not deal the solved stream dealt just
        /// before it. Steps the seed by StepPrime (up to 16 times) until the board's stream differs
        /// from lastStream; returns seed unchanged when lastStream is empty or the seed already
        /// differs. The first play stays the thing's own board and never calls this.
        /// </summary>
        public static int FreshWaterSeed(int seed, int tier, string lastStream)
        {
            if (string.IsNullOrEmpty(lastStream)) return seed;
            for (int k = 0; k <= 16; k++)
            {
                int candidate = unchecked(seed + k * StepPrime);
                if (StreamKey(TreePuzzles.For(candidate, tier)) != lastStream) return candidate;
            }
            return seed;
        }

        /// <summary>Fewest tiles a water board may start with already misaligned (everyday work, vision run 20261211-0101).</summary>
        public const int EverydayFloor = 3;

        /// <summary>Tiles whose starting rotation differs from the solution, compared modulo the tile's orientations.</summary>
        public static int Misaligned(Puzzle p)
        {
            if (p == null) return 0;
            int misaligned = 0;
            for (int i = 0; i < p.CellCount; i++)
            {
                int n = PipeRules.OrientationCount(p.Kinds[i]);
                int diff = p.Initial[i] - p.Solution[i];
                if (((diff % n) + n) % n != 0) misaligned++;
            }
            return misaligned;
        }

        /// <summary>
        /// Vision run 20261211-0101, idea 1: own water things only. A seed that already passes is returned unchanged, so most first plays keep their board. TreePuzzles itself is unchanged, so a seed always deals the same board (a board sent to family stays the board).
        /// </summary>
        public static int DealWater(int seed, int tier, string lastStream, bool replay)
        {
            for (int k = 0; k <= 32; k++)
            {
                int candidate = unchecked(seed + k * StepPrime);
                Puzzle b = TreePuzzles.For(candidate, tier);
                if (Misaligned(b) < EverydayFloor) continue;
                if (replay && !string.IsNullOrEmpty(lastStream) && StreamKey(b) == lastStream) continue;
                return candidate;
            }
            return seed;
        }

        /// <summary>
        /// I292 (idea 7, after shogi's promotion): crowned once a replay has been solved at
        /// the deepest tier. Replays done counts solved replays; the last was dealt at
        /// Tier(base, done - 1). A first solve alone is never crowned, however deep.
        /// </summary>
        /// <summary>
        /// I300 (idea 21, after bonsai, where patience shows in the tree): the size a thing
        /// is drawn at, growing 7% for each tier its replays have deepened it. A thing that
        /// began at the deepest tier has no further to deepen (the crown marks it, I292).
        /// </summary>
        public static float Maturity(int baseTier, int replaysDone)
        {
            int deepened = Tier(baseTier, replaysDone) - Math.Max(0, Math.Min(TreePuzzles.Tiers - 1, baseTier));
            return 1f + 0.07f * Math.Max(0, deepened);
        }

        public static bool Crowned(int baseTier, int replaysDone)
        {
            return replaysDone > 0 && Tier(baseTier, replaysDone - 1) == TreePuzzles.Tiers - 1;
        }
    }
}
