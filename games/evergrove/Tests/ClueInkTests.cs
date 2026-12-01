using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261202-0102, idea 4: nonogram clue numbers read at arm's length.
/// The clue numbers are drawn on the board bed (BoardKit.BedFill, alpha 0.55, over MosseloraTheme.CardFill). The
/// bed composites to about (0.745, 0.711, 0.614), where MosseloraTheme.EarthInk was about 2.9:1 and a finished
/// line's alpha-0.35 ink was about 1.5:1. BoardInks holds the replacement inks; NonogramBoard.cs must use them.
/// Checked under Normal, Protanopia, Deuteranopia and Tritanopia (ColourVision).
/// </summary>
internal static class ClueInkTests
{
    private const double MinActive = 4.5;
    private const double MinResting = 3.0;
    private const double MinSteps = 1.4;

    // MosseloraTheme.EarthInk (the old clue ink)
    private const string EarthInkHex = "#765F45";
    // MosseloraTheme.CardFill (the card under the bed)
    private const string CardFillHex = "#FBF7EC";

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ClueInkTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        // Source checks: the bed and the card are still the values the composite is computed from.
        string bedKit = File.ReadAllText(SourcePath("Assets/Scripts/Unity/BoardKit.cs"));
        Expect(bedKit.Contains("public static readonly Color BedFill = new Color(0.55f, 0.5f, 0.36f, 0.55f);"),
            "BoardKit.cs still declares BedFill = new Color(0.55f, 0.5f, 0.36f, 0.55f)");

        Dictionary<string, string> theme = ParseThemeHex(File.ReadAllText(SourcePath("Assets/Scripts/Unity/MosseloraTheme.cs")));
        Expect(theme.ContainsKey("CardFill"), "CardFill is defined in MosseloraTheme.cs");
        if (theme.ContainsKey("CardFill"))
            Expect(string.Equals(theme["CardFill"], CardFillHex, StringComparison.OrdinalIgnoreCase),
                "CardFill in MosseloraTheme.cs is #FBF7EC, was " + theme["CardFill"]);

        string board = File.ReadAllText(SourcePath("Assets/Scripts/Unity/NonogramBoard.cs"));
        Expect(board.Contains("BoardInks.Clue"), "NonogramBoard.cs uses BoardInks.Clue");
        Expect(board.Contains("BoardInks.RestingClue"), "NonogramBoard.cs uses BoardInks.RestingClue");
        Expect(!board.Contains("0.36f, 0.33f, 0.26f, 0.35f"),
            "NonogramBoard.cs no longer contains the old faded clue ink 0.36f, 0.33f, 0.26f, 0.35f");

        // The composite bed: 0.55*BedFill + 0.45*CardFill per channel.
        double[] bed = BoardInks.Bed();
        double[] cardFill = Rgb(CardFillHex);
        Expect(bed.Length == 3, "Bed() returns three channels");
        for (int i = 0; i < 3; i++)
        {
            double expected = 0.55 * BoardInks.BedFill[i] + 0.45 * cardFill[i];
            Expect(Math.Abs(bed[i] - expected) < 1e-6,
                "Bed() channel " + i + " is 0.55*BedFill + 0.45*CardFill, was " + Format(bed[i]));
        }

        double[] clue = AsDouble(BoardInks.Clue);
        double[] resting = AsDouble(BoardInks.RestingClue);

        foreach (ColourVision.Vision v in AllVisions())
        {
            double activeRatio = ColourVision.ContrastUnder(v, clue, bed);
            double restingRatio = ColourVision.ContrastUnder(v, resting, bed);
            Expect(activeRatio >= MinActive,
                "active clue is at least " + Format(MinActive) + ":1 on the bed under " + v + ", was " + Format(activeRatio));
            Expect(restingRatio >= MinResting,
                "resting clue is at least " + Format(MinResting) + ":1 on the bed under " + v + ", was " + Format(restingRatio));
        }

        double[] simClueNormal = ColourVision.Simulate(clue[0], clue[1], clue[2], ColourVision.Vision.Normal);
        double[] simRestNormal = ColourVision.Simulate(resting[0], resting[1], resting[2], ColourVision.Vision.Normal);
        double lumClue = ColourVision.RelativeLuminance(simClueNormal[0], simClueNormal[1], simClueNormal[2]);
        double lumRest = ColourVision.RelativeLuminance(simRestNormal[0], simRestNormal[1], simRestNormal[2]);
        Expect(lumRest > lumClue, "resting clue is lighter than the active clue under Normal");
        double steps = ColourVision.Contrast(lumRest, lumClue);
        Expect(steps >= MinSteps,
            "resting and active clue differ by at least " + Format(MinSteps) + ":1 under Normal, was " + Format(steps));

        // Summary: old ratios (over the bed, Normal) and new worst case across the four visions.
        double[] earth = Rgb(EarthInkHex);
        double[] oldFaded = new double[3];
        double[] oldFadedInk = { 0.36, 0.33, 0.26 };
        for (int i = 0; i < 3; i++) oldFaded[i] = 0.35 * oldFadedInk[i] + 0.65 * bed[i];
        double oldEarth = ColourVision.ContrastUnder(ColourVision.Vision.Normal, earth, bed);
        double oldFadedRatio = ColourVision.ContrastUnder(ColourVision.Vision.Normal, oldFaded, bed);

        double worstActive = double.MaxValue;
        double worstResting = double.MaxValue;
        foreach (ColourVision.Vision v in AllVisions())
        {
            worstActive = Math.Min(worstActive, ColourVision.ContrastUnder(v, clue, bed));
            worstResting = Math.Min(worstResting, ColourVision.ContrastUnder(v, resting, bed));
        }

        Console.WriteLine("ClueInkTests old EarthInk " + Format(oldEarth) + ":1 and old faded finished ink "
            + Format(oldFadedRatio) + ":1 on the bed (Normal); new worst case across four visions: active clue "
            + Format(worstActive) + ":1, resting clue " + Format(worstResting) + ":1 on the bed");

        return assertions;
    }

    private static double[] AsDouble(float[] c)
    {
        return new double[] { c[0], c[1], c[2] };
    }

    private static string SourcePath(string relative)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                foreach (string candidate in new[]
                {
                    Path.Combine(dir, "games/evergrove", relative),
                    Path.Combine(dir, relative),
                })
                {
                    if (File.Exists(candidate)) return candidate;
                }
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new FileNotFoundException("Could not find " + relative + " from " + Directory.GetCurrentDirectory());
    }

    private static Dictionary<string, string> ParseThemeHex(string source)
    {
        var colours = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (Match m in Regex.Matches(source, @"Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
            colours[m.Groups[1].Value] = "#" + m.Groups[2].Value;
        return colours;
    }

    private static ColourVision.Vision[] AllVisions()
    {
        return new[]
        {
            ColourVision.Vision.Normal,
            ColourVision.Vision.Protanopia,
            ColourVision.Vision.Deuteranopia,
            ColourVision.Vision.Tritanopia,
        };
    }

    private static double[] Rgb(string hex)
    {
        return new double[]
        {
            int.Parse(hex.Substring(1, 2), NumberStyles.HexNumber) / 255.0,
            int.Parse(hex.Substring(3, 2), NumberStyles.HexNumber) / 255.0,
            int.Parse(hex.Substring(5, 2), NumberStyles.HexNumber) / 255.0,
        };
    }

    private static string Format(double value)
    {
        return value.ToString("0.000", CultureInfo.InvariantCulture);
    }
}
