namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261130-1601 idea 4: with gentle motion off, a solved board shows the stream the
    /// player made as a still shade that deepens from spring to outlet. Pure and deterministic.
    /// </summary>
    public static class StillBloom
    {
        /// <summary>Strongest share of the deep shade mixed into a tile (keeps dark pipe ink readable).</summary>
        public const float MaxMix = 0.35f;

        /// <summary>
        /// Position along the stream from 0 (spring, or off the stream) to 1 (the last step).
        /// Returns 0 when lastStep is zero or negative, or when step is not positive; clamps at 1.
        /// </summary>
        public static float Weight(int step, int lastStep)
        {
            if (lastStep <= 0 || step <= 0) return 0f;
            if (step >= lastStep) return 1f;
            return (float)step / lastStep;
        }
    }
}
