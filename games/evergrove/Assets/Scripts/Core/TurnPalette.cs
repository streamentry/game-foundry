using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Four take-turns colours (sage green, honey, sky, rose) with distinct lightness steps, so they
    /// still differ in greyscale. v1 #92 / vision run 20261128-0927 idea 4. Pure: no Unity.
    /// </summary>
    public static class TurnPalette
    {
        public const int Count = 4;

        // Honey and rose were darkened or lightened from the first proposal (honey 0.97,0.87,0.60
        // -> 1.00,0.91,0.62; rose 0.84,0.56,0.60 -> 0.56,0.37,0.40) because under protanopia rose
        // sat at 1.22:1 against leaf and honey at 1.25:1 against sky. These two colours are the
        // fewest changes that lift every pair under Normal, protanopia, deuteranopia and tritanopia
        // to at least 1.36:1 (smallest pair now 1.365:1, honey-sky under protanopia).
        // Vision run 20261129-1601 idea 3: rose 0.56,0.37,0.40 -> 0.555,0.365,0.400 (#8E5D66) so leaf/rose
        // reach 0.15 under deuteranopia (was 0.145, #8C8670 vs #726F65; now 0.152). Found by a scan of rose
        // within 0.08 per channel: this is the smallest Euclidean change that also keeps every pair at 1.36:1
        // or more under all four visions and rose red-led. The smallest pair is still honey-sky under protanopia.
        private static readonly float[][] Colours =
        {
            new float[] { 0.42f, 0.57f, 0.43f }, // leaf (sage green)
            new float[] { 1.00f, 0.91f, 0.62f }, // honey
            new float[] { 0.64f, 0.77f, 0.91f }, // sky
            new float[] { 0.555f, 0.365f, 0.400f }, // rose
        };

        /// <summary>RGB in 0..1 for a turn index; wraps around. Returns a fresh copy.</summary>
        public static float[] Rgb(int turn)
        {
            int index = ((turn % Count) + Count) % Count;
            float[] source = Colours[index];
            return new float[] { source[0], source[1], source[2] };
        }

        private static readonly string[] Names = { "leaf", "honey", "sky", "rose" };

        /// <summary>
        /// Vision run 20261128-1901, idea 4: the pip's side length in points, growing with the text scale
        /// (9 below 125%, 11 from 125% to 149%, 13 at 150% and above).
        /// </summary>
        public static float PipSize(int textPercent)
        {
            if (textPercent >= 150) return 13f;
            if (textPercent >= 125) return 11f;
            return 9f;
        }

        /// <summary>
        /// Vision run 20261128-1901, idea 4: the centre-to-centre step between pips in points, growing with the
        /// text scale (12 below 125%, 14 from 125% to 149%, 16 at 150% and above).
        /// </summary>
        public static float PipSpacing(int textPercent)
        {
            if (textPercent >= 150) return 16f;
            if (textPercent >= 125) return 14f;
            return 12f;
        }

        /// <summary>
        /// The palette's own paint names, so a seat can be called by the colour its pip shows. Wraps like
        /// <see cref="Rgb"/>: the same index gives the same colour. Never throws.
        /// </summary>
        public static string Name(int turn)
        {
            int index = ((turn % Count) + Count) % Count;
            return Names[index];
        }

        /// <summary>WCAG 1.4.11 non-text contrast a seat's pip must reach on the card it sits on.</summary>
        public const double PipContrast = 3.0;

        // The smallest brightness factor PipInk will try; below this a pip would read as black.
        private const double MinPipFactor = 0.2;

        /// <summary>
        /// A seat's pip ink on a background: the seat's colour, darkened (all channels scaled together,
        /// so its hue holds) in steps of 0.02 until its contrast against the background reaches
        /// <see cref="PipContrast"/> under normal vision and under protanopia, deuteranopia and tritanopia
        /// (vision run 20261129-1201, idea 4: sky on the card was 2.89:1 under protanopia, honey on Paper 2.98:1
        /// under deuteranopia). A colour already that dark is returned as a copy, unchanged. The
        /// darkening stops at 0.2 of the colour at the very worst. Wraps like <see cref="Rgb"/>.
        /// Throws ArgumentException for a null background or one that is not three channels.
        /// Returns a fresh array and never mutates <paramref name="background"/>.
        /// </summary>
        public static float[] PipInk(int turn, float[] background)
        {
            if (background == null) throw new ArgumentException("background is required", "background");
            if (background.Length != 3) throw new ArgumentException("background needs three channels", "background");
            float[] start = Rgb(turn);
            if (ReadsForEveryEye(start, background)) return start;
            for (int step = 1; step <= 40; step++)
            {
                double factor = Math.Max(MinPipFactor, 1.0 - 0.02 * step);
                float[] scaled = Scale(start, factor);
                if (ReadsForEveryEye(scaled, background)) return scaled;
            }
            return Scale(start, MinPipFactor);
        }

        private static readonly ColourVision.Vision[] Visions =
        {
            ColourVision.Vision.Normal, ColourVision.Vision.Protanopia,
            ColourVision.Vision.Deuteranopia, ColourVision.Vision.Tritanopia,
        };

        // True when the ink reaches PipContrast on the background under every simulated vision.
        private static bool ReadsForEveryEye(float[] ink, float[] background)
        {
            foreach (ColourVision.Vision vision in Visions)
            {
                double[] i = ColourVision.Simulate(ink[0], ink[1], ink[2], vision);
                double[] b = ColourVision.Simulate(background[0], background[1], background[2], vision);
                double li = Luminance((float)i[0], (float)i[1], (float)i[2]);
                double lb = Luminance((float)b[0], (float)b[1], (float)b[2]);
                if (Contrast(li, lb) < PipContrast) return false;
            }
            return true;
        }

        private static float[] Scale(float[] colour, double factor)
        {
            return new float[]
            {
                (float)(colour[0] * factor),
                (float)(colour[1] * factor),
                (float)(colour[2] * factor),
            };
        }

        /// <summary>How long the take-turns token takes to ease to its next colour (idea 4).</summary>
        public const float FadeSeconds = 0.18f;

        /// <summary>Smoothstep easing: 0 at or below 0, 1 at or above 1, never NaN.</summary>
        public static float Ease(float t)
        {
            if (!(t > 0f)) return 0f;
            if (t >= 1f) return 1f;
            return t * t * (3f - 2f * t);
        }

        /// <summary>
        /// The colour a fade shows at t in 0..1 between two RGB colours (eased). t at or below 0 is exactly
        /// <paramref name="from"/>, at or above 1 exactly <paramref name="to"/>. Returns a fresh array.
        /// </summary>
        public static float[] Blend(float[] from, float[] to, float t)
        {
            if (!(t > 0f)) return new float[] { from[0], from[1], from[2] };
            if (t >= 1f) return new float[] { to[0], to[1], to[2] };
            float e = Ease(t);
            var result = new float[3];
            for (int i = 0; i < 3; i++)
            {
                float v = from[i] + (to[i] - from[i]) * e;
                result[i] = v < 0f ? 0f : (v > 1f ? 1f : v);
            }
            return result;
        }

        /// <summary>WCAG 2.x relative luminance of an sRGB colour.</summary>
        public static double Luminance(float r, float g, float b)
        {
            return 0.2126 * Linear(r) + 0.7152 * Linear(g) + 0.0722 * Linear(b);
        }

        /// <summary>WCAG contrast ratio between two relative luminances.</summary>
        public static double Contrast(double l1, double l2)
        {
            double max = Math.Max(l1, l2);
            double min = Math.Min(l1, l2);
            return (max + 0.05) / (min + 0.05);
        }

        private static double Linear(float c)
        {
            return c <= 0.04045 ? c / 12.92 : Math.Pow((c + 0.055) / 1.055, 2.4);
        }
    }
}
