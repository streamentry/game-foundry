using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261204-0922, idea 4: sowing distance numerals, the basket count and garden plot clues read at
/// arm's length. Distance numerals and the basket count sit on the sowing bed (BoardKit.BedFill composited over
/// MosseloraTheme.CardFill, see BoardInks.Bed). Plot clues sit on opaque plot tones (BoardKit.Soil, Picked and
/// PlotsBoard.BedTones). Every ink must reach 4.5:1 under Normal, Protanopia, Deuteranopia and Tritanopia.
/// Old values measured by this file: MosseloraTheme.EarthInk #765F45 on the bed 2.90:1 (worst case), basket
/// MosseloraTheme.ForestAction #1F5A43 on the bed 3.69:1, and EarthInk on BedTones 3.79:1 to 4.21:1.
/// Pure: colours are parsed from the source text, so the values tested are the values drawn.
/// </summary>
internal static class BedLabelInkTests
{
    private const double MinContrast = 4.5;

    // MosseloraTheme.EarthInk and MosseloraTheme.ForestAction (the old inks), for the before-values log.
    private const string OldDistanceInkHex = "#765F45";
    private const string OldBasketInkHex = "#1F5A43";
    // MosseloraTheme.CardFill (the card under the bed)
    private const string CardFillHex = "#FBF7EC";

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("BedLabelInkTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        string sowSource = File.ReadAllText(SourcePath("Assets/Scripts/Unity/SowBoard.cs"));
        string plotsSource = File.ReadAllText(SourcePath("Assets/Scripts/Unity/PlotsBoard.cs"));
        string kitSource = File.ReadAllText(SourcePath("Assets/Scripts/Unity/BoardKit.cs"));

        // Source pins: the labels draw their new inks, and no longer the old theme inks.
        string distanceCall = CallText(sowSource, "\"Distance \" + b");
        Expect(distanceCall.Length > 0, "SowBoard.cs draws the \"Distance \" + b label");
        Expect(!distanceCall.Contains("MosseloraTheme.EarthInk"),
            "SowBoard.cs distance numerals no longer use MosseloraTheme.EarthInk");
        Expect(distanceCall.Contains("new Color(BoardInks.Clue[0], BoardInks.Clue[1], BoardInks.Clue[2], 1f)"),
            "SowBoard.cs distance numerals use BoardInks.Clue");

        string basketCall = CallText(sowSource, "\"Seeds in the basket\"");
        Expect(basketCall.Length > 0, "SowBoard.cs draws the basket count label");
        Expect(!basketCall.Contains("MosseloraTheme.ForestAction"),
            "SowBoard.cs basket count no longer uses MosseloraTheme.ForestAction");
        Expect(basketCall.Contains("BoardInks.BasketCount"), "SowBoard.cs basket count uses BoardInks.BasketCount");

        string markerCall = CallText(plotsSource, "\"Marker\"");
        Expect(markerCall.Length > 0, "PlotsBoard.cs draws the plot clue markers");
        Expect(!markerCall.Contains("MosseloraTheme.EarthInk"), "PlotsBoard.cs plot clues no longer use MosseloraTheme.EarthInk");
        Expect(markerCall.Contains("BoardInks.Clue"), "PlotsBoard.cs plot clues use BoardInks.Clue");

        // Parse the fills the labels sit on, from the source.
        double[] card = Rgb(CardFillHex);
        double[] bed = BoardInks.Bed();
        string bedKit = kitSource;
        Expect(bedKit.Contains("public static readonly Color BedFill = new Color(0.55f, 0.5f, 0.36f, 0.55f);"),
            "BoardKit.cs still declares BedFill = new Color(0.55f, 0.5f, 0.36f, 0.55f)");
        for (int i = 0; i < 3; i++)
        {
            double expected = BoardInks.BedAlpha * BoardInks.BedFill[i] + (1.0 - BoardInks.BedAlpha) * card[i];
            Expect(Math.Abs(bed[i] - expected) < 1e-6, "Bed() channel " + i + " is the BedFill composite over CardFill");
        }

        double[] soil = ParseColour(kitSource, "Soil");
        double[] picked = ParseColour(kitSource, "Picked");
        List<double[]> tones = ParseBedTones(plotsSource);
        Expect(tones.Count == 6, "PlotsBoard.BedTones has six tones, found " + tones.Count);

        double[] clue = AsDouble(BoardInks.Clue);
        double[] basketInk = AsDouble(BoardInks.BasketCount);

        // Bed text: distance numerals and the basket count on the bed composite.
        double worstClue = MinRatio(clue, new[] { bed });
        double worstBasket = MinRatio(basketInk, new[] { bed });
        Expect(worstClue >= MinContrast, "distance numerals (BoardInks.Clue) reach 4.5:1 on the bed, worst " + Format(worstClue));
        Expect(worstBasket >= MinContrast, "basket count (BoardInks.BasketCount) reaches 4.5:1 on the bed, worst " + Format(worstBasket));

        // Plot text: clues on the opaque plot tones.
        var plotFills = new List<double[]> { soil, picked };
        plotFills.AddRange(tones);
        double worstPlot = MinRatio(clue, plotFills.ToArray());
        Expect(worstPlot >= MinContrast, "plot clues (BoardInks.Clue) reach 4.5:1 on Soil, Picked and every BedTones entry, worst "
            + Format(worstPlot));

        // Before values: the old inks, same measurement, for the log.
        double oldDistance = MinRatio(Rgb(OldDistanceInkHex), new[] { bed });
        double oldBasket = MinRatio(Rgb(OldBasketInkHex), new[] { bed });
        double oldPlot = MinRatio(Rgb(OldDistanceInkHex), tones.ToArray());

        Console.WriteLine("BedLabelInkTests distance numerals on the bed, worst of four visions: old EarthInk "
            + Format(oldDistance) + ":1, new BoardInks.Clue " + Format(worstClue) + ":1");
        Console.WriteLine("BedLabelInkTests basket count on the bed, worst of four visions: old ForestAction "
            + Format(oldBasket) + ":1, new BoardInks.BasketCount " + Format(worstBasket) + ":1");
        Console.WriteLine("BedLabelInkTests plot clues on Soil, Picked and BedTones, worst of four visions: old EarthInk "
            + Format(oldPlot) + ":1 (BedTones only), new BoardInks.Clue " + Format(worstPlot) + ":1");

        return assertions;
    }

    // Worst WCAG contrast of ink against every fill, across the four vision simulations.
    private static double MinRatio(double[] ink, double[][] fills)
    {
        double worst = double.MaxValue;
        foreach (ColourVision.Vision v in AllVisions())
            foreach (double[] fill in fills)
                worst = Math.Min(worst, ColourVision.ContrastUnder(v, ink, fill));
        return worst;
    }

    // The text of the call whose argument list contains the marker, up to the closing ");".
    private static string CallText(string source, string marker)
    {
        int at = source.IndexOf(marker, StringComparison.Ordinal);
        if (at < 0) return string.Empty;
        int end = source.IndexOf(");", at, StringComparison.Ordinal);
        return end < 0 ? string.Empty : source.Substring(at, end - at + 2);
    }

    // "public static readonly Color Name = new Color(r, g, b, 1f);" from BoardKit.cs.
    private static double[] ParseColour(string source, string name)
    {
        Match m = Regex.Match(source, @"Color " + name + @" = new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, 1f\)");
        if (!m.Success) throw new Exception("BedLabelInkTests could not find colour " + name + " in BoardKit.cs");
        return ParseFloats(m);
    }

    // The six "new Color(r, g, b, 1f)" entries of PlotsBoard.BedTones.
    private static List<double[]> ParseBedTones(string source)
    {
        int start = source.IndexOf("BedTones = {", StringComparison.Ordinal);
        if (start < 0) throw new Exception("BedLabelInkTests could not find PlotsBoard.BedTones");
        int end = source.IndexOf("};", start, StringComparison.Ordinal);
        string block = source.Substring(start, end - start);
        var tones = new List<double[]>();
        foreach (Match m in Regex.Matches(block, @"new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, 1f\)"))
            tones.Add(ParseFloats(m));
        return tones;
    }

    private static double[] ParseFloats(Match m)
    {
        return new double[]
        {
            double.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture),
            double.Parse(m.Groups[2].Value, CultureInfo.InvariantCulture),
            double.Parse(m.Groups[3].Value, CultureInfo.InvariantCulture),
        };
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
