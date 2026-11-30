using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-1601 idea 4: the still stream shade. Weight is monotone and clamped, and
/// on every board the solved stream starts at the spring and reaches further tiles. The deep
/// shade mixed at MaxMix keeps a WCAG relative luminance of at least 0.6, so dark pipe ink
/// stays readable. Pure and deterministic.
/// </summary>
internal static class StillBloomTests
{
    private static int assertions;

    private const string SolvedTileHex = "#E4F5EF";
    private const string StillStreamDeepHex = "#B9DDD3";
    private const double MinLuminance = 0.6;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("StillBloomTests failed: " + message);
    }

    public static int Run()
    {
        Expect(StillBloom.Weight(0, 5) == 0f, "step 0 must weigh 0");
        Expect(StillBloom.Weight(-3, 5) == 0f, "negative step must clamp to 0");
        Expect(StillBloom.Weight(9, 5) == 1f, "step past lastStep must clamp to 1");
        Expect(StillBloom.Weight(3, 0) == 0f, "lastStep 0 must give 0");
        Expect(StillBloom.Weight(3, -2) == 0f, "negative lastStep must give 0");

        for (int last = 1; last <= 20; last++)
        {
            Expect(StillBloom.Weight(last, last) == 1f, "Weight(n,n) must be 1 for lastStep " + last);
            float previous = StillBloom.Weight(0, last);
            Expect(previous == 0f, "Weight(0," + last + ") must be 0");
            for (int step = 1; step <= last; step++)
            {
                float current = StillBloom.Weight(step, last);
                Expect(current >= previous, "Weight must not decrease at step " + step + " of " + last);
                Expect(current >= 0f && current <= 1f, "Weight out of range at step " + step + " of " + last);
                previous = current;
            }
        }

        int boards = 0;
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            int maxVariant = chapter == 0 ? 0 : 3;
            for (int variant = 0; variant <= maxVariant; variant++)
            {
                Puzzle board = ReactiveWatercourses.ForChapter(chapter, variant);
                string id = "chapter " + chapter + " variant " + variant;
                int[] steps = FlowOrder.StepsFromSpring(board, board.Solution);
                int spring = -1;
                for (int i = 0; i < board.CellCount && spring < 0; i++)
                    if (board.Kinds[i] == PipeKind.End) spring = i;

                Expect(spring >= 0, id + " has no spring");
                Expect(steps[spring] == 0, id + " spring tile must be step 0");
                int maxStep = 0;
                foreach (int step in steps) if (step > maxStep) maxStep = step;
                Expect(maxStep > 0, id + " solved stream must reach beyond the spring");
                boards++;
            }
        }
        Expect(boards == 45, "expected 45 boards, checked " + boards);

        double ground = Luminance(Hex(SolvedTileHex));
        double deep = Luminance(Hex(StillStreamDeepHex));
        double[] mixed = Mix(Hex(SolvedTileHex), Hex(StillStreamDeepHex), StillBloom.MaxMix);
        double mixedLuminance = Luminance(mixed);
        Expect(ground >= MinLuminance, "SolvedTile luminance " + ground.ToString("0.000") + " is below " + MinLuminance);
        Expect(deep < ground, "deep shade must be darker than the ground");
        Expect(mixedLuminance >= MinLuminance,
            "mixed still shade luminance " + mixedLuminance.ToString("0.000") + " is below " + MinLuminance);

        Console.WriteLine("StillBloom: checked " + boards + " boards; ground L=" + ground.ToString("0.000") +
            ", deep L=" + deep.ToString("0.000") + ", mixed at MaxMix L=" + mixedLuminance.ToString("0.000") + ".");
        return assertions;
    }

    private static double[] Hex(string html)
    {
        return new double[]
        {
            Convert.ToInt32(html.Substring(1, 2), 16),
            Convert.ToInt32(html.Substring(3, 2), 16),
            Convert.ToInt32(html.Substring(5, 2), 16),
        };
    }

    private static double[] Mix(double[] from, double[] to, float amount)
    {
        var result = new double[3];
        for (int c = 0; c < 3; c++) result[c] = from[c] + (to[c] - from[c]) * amount;
        return result;
    }

    /// <summary>WCAG 2.x relative luminance of an sRGB colour given as 0-255 channels.</summary>
    private static double Luminance(double[] rgb)
    {
        double r = Linear(rgb[0]), g = Linear(rgb[1]), b = Linear(rgb[2]);
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }

    private static double Linear(double channel)
    {
        double c = channel / 255.0;
        return c <= 0.03928 ? c / 12.92 : Math.Pow((c + 0.055) / 1.055, 2.4);
    }
}
