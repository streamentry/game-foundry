namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261202-0102, idea 4: nonogram clue numbers read at arm's length.
    /// Clue numbers were drawn in MosseloraTheme.EarthInk (#765F45) on the board bed, which composites to about
    /// 2.9:1 (below the 4.5:1 a player needs for small numerals), and a finished line's clue was an alpha-0.35
    /// ink that composited to about 1.5:1. Both are replaced here with opaque warm bark browns chosen so the active
    /// clue passes 4.5:1 and the resting clue passes 3:1 on the bed under Normal, Protanopia, Deuteranopia and
    /// Tritanopia (checked in Tests/ClueInkTests.cs). The resting clue stays a lighter brown, so a finished line
    /// steps back without becoming unreadable.
    /// The bed is the BoardKit.BedFill Image (alpha 0.55) drawn over the card (MosseloraTheme.CardFill), and the
    /// project uses gamma colour space, so the composite is 0.55*BedFill + 0.45*CardFill per sRGB channel.
    /// Also used on sowing beds (SowBoard: distance numerals, basket count) and on garden plot clues
    /// (PlotsBoard: <see cref="Clue"/> on the plot tones). Tests/BedLabelInkTests.cs checks them.
    /// Pure: no UnityEngine. Values are sRGB 0..1.
    /// </summary>
    public static class BoardInks
    {
        /// <summary>Active row and column clue numerals: #4A3A2A, a deep warm bark brown.</summary>
        public static readonly float[] Clue = { 74f / 255f, 58f / 255f, 42f / 255f };

        /// <summary>Finished row or column clue numerals: #6E5A44, a lighter warm brown that steps back.</summary>
        public static readonly float[] RestingClue = { 110f / 255f, 90f / 255f, 68f / 255f };

        /// <summary>
        /// Seeds-in-basket count on a sowing bed: #183F2F, a deep forest green. It is green where
        /// the distance numerals are bark brown, so "seeds home" never reads as another distance.
        /// </summary>
        public static readonly float[] BasketCount = { 24f / 255f, 63f / 255f, 47f / 255f };

        /// <summary>BoardKit.BedFill colour, opaque part (its alpha is <see cref="BedAlpha"/>).</summary>
        public static readonly float[] BedFill = { 0.55f, 0.5f, 0.36f };

        /// <summary>BoardKit.BedFill alpha.</summary>
        public const float BedAlpha = 0.55f;

        /// <summary>MosseloraTheme.CardFill #FBF7EC, the card the bed sits on.</summary>
        public static readonly float[] CardFill = { 251f / 255f, 247f / 255f, 236f / 255f };

        /// <summary>
        /// The bed as seen on the card: BedFill at BedAlpha composited over CardFill, per sRGB channel
        /// (out = a*src + (1-a)*dst, the gamma-space blend Unity applies here). Returns a fresh array.
        /// </summary>
        public static double[] Bed()
        {
            var bed = new double[3];
            for (int i = 0; i < 3; i++)
                bed[i] = BedAlpha * BedFill[i] + (1.0 - BedAlpha) * CardFill[i];
            return bed;
        }
    }
}
