using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0401, idea 4: the difficulty chooser on a puzzle card reads for every eye.
/// The chosen level is a ForestAction fill with a white numeral; an unchosen level is a QuietAction fill with an
/// EarthInk numeral (EvergroveApp.Difficulty.cs, AddLevelButton). The caption is EarthInk text on the card
/// background, which is CardFill: the "Tree puzzle card" Image in TreePlay.cs (Build, line 396), inside which the
/// chooser row sits (EvergroveApp.Difficulty.cs, AttachLeavesChooser). Colours are copied from MosseloraTheme.cs
/// and re-read from that file, so this guard cannot drift from what the game draws. Checked under Normal,
/// Protanopia, Deuteranopia and Tritanopia.
/// </summary>
internal static class ChooserContrastTests
{
    private const double MinText = 4.5;
    private const double MinFill = 3.0;

    // MosseloraTheme.ForestAction
    private const string ForestActionHex = "#1F5A43";
    // MosseloraTheme.QuietAction
    private const string QuietActionHex = "#EFE6D2";
    // MosseloraTheme.EarthInk
    private const string EarthInkHex = "#765F45";
    // MosseloraTheme.CardFill, the card background (TreePlay.cs:396)
    private const string CardFillHex = "#FBF7EC";

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChooserContrastTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        Dictionary<string, string> theme = ParseThemeHex(File.ReadAllText(UnityPath("MosseloraTheme.cs")));
        CheckSource(theme, "ForestAction", ForestActionHex);
        CheckSource(theme, "QuietAction", QuietActionHex);
        CheckSource(theme, "EarthInk", EarthInkHex);
        CheckSource(theme, "CardFill", CardFillHex);

        // The chooser must still be drawn from these tokens, not from literal copies.
        string difficulty = File.ReadAllText(UnityPath("EvergroveApp.Difficulty.cs"));
        Expect(difficulty.Contains("chosen ? MosseloraTheme.ForestAction : MosseloraTheme.QuietAction"),
            "EvergroveApp.Difficulty.cs fills a chosen level with ForestAction and an unchosen one with QuietAction");
        Expect(difficulty.Contains("numeral.color = chosen ? Color.white : MosseloraTheme.EarthInk;"),
            "EvergroveApp.Difficulty.cs draws a chosen numeral white and an unchosen one in EarthInk");
        Expect(difficulty.Contains("text.color = MosseloraTheme.EarthInk;"),
            "EvergroveApp.Difficulty.cs draws the leaves caption in EarthInk");
        string tree = File.ReadAllText(UnityPath("TreePlay.cs"));
        Expect(tree.Contains("MosseloraArt.Round(cardImage, MosseloraTheme.CardFill, 26);"),
            "TreePlay.cs paints the Tree puzzle card background with CardFill");

        double[] white = { 1.0, 1.0, 1.0 };
        double[] forest = Rgb(ForestActionHex);
        double[] quiet = Rgb(QuietActionHex);
        double[] earth = Rgb(EarthInkHex);
        double[] card = Rgb(CardFillHex);

        var pairs = new[]
        {
            new Pair("white numeral on ForestAction", white, forest, MinText),
            new Pair("EarthInk numeral on QuietAction", earth, quiet, MinText),
            new Pair("EarthInk caption on CardFill", earth, card, MinText),
            new Pair("ForestAction fill vs QuietAction fill", forest, quiet, MinFill),
        };

        Pair weakest = null;
        double weakestScore = double.MaxValue;
        ColourVision.Vision weakestVision = ColourVision.Vision.Normal;
        double weakestRatio = 0;

        foreach (Pair pair in pairs)
        {
            foreach (ColourVision.Vision v in AllVisions())
            {
                double ratio = ColourVision.ContrastUnder(v, pair.A, pair.B);
                Expect(ratio >= pair.Minimum,
                    pair.Name + " is at least " + Format(pair.Minimum) + ":1 under " + v + ", was " + Format(ratio));
                // Compare pairs by how far they sit above their own minimum, so 3:1 fills and 4.5:1 text are comparable.
                double score = ratio / pair.Minimum;
                if (score < weakestScore)
                {
                    weakestScore = score;
                    weakest = pair;
                    weakestVision = v;
                    weakestRatio = ratio;
                }
            }
        }

        Console.WriteLine("ChooserContrastTests lowest pair: " + weakest.Name + " under " + weakestVision
            + " ratio " + Format(weakestRatio) + " (minimum " + Format(weakest.Minimum) + ")");

        return assertions;
    }

    private sealed class Pair
    {
        public Pair(string name, double[] a, double[] b, double minimum)
        {
            Name = name;
            A = a;
            B = b;
            Minimum = minimum;
        }

        public string Name { get; }
        public double[] A { get; }
        public double[] B { get; }
        public double Minimum { get; }
    }

    private static void CheckSource(Dictionary<string, string> theme, string name, string expectedHex)
    {
        Expect(theme.ContainsKey(name), name + " is defined in MosseloraTheme.cs");
        Expect(string.Equals(theme[name], expectedHex, StringComparison.OrdinalIgnoreCase),
            name + " in MosseloraTheme.cs is " + theme[name] + ", test expects " + expectedHex);
    }

    private static string Format(double value)
    {
        return value.ToString("0.000", CultureInfo.InvariantCulture);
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

    private static Dictionary<string, string> ParseThemeHex(string source)
    {
        var colours = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (Match m in Regex.Matches(source, @"Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
            colours[m.Groups[1].Value] = "#" + m.Groups[2].Value;
        return colours;
    }

    private static string UnityPath(string fileName)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                foreach (string rel in new[] { "games/evergrove/Assets/Scripts/Unity", "Assets/Scripts/Unity" })
                {
                    string candidate = Path.Combine(dir, rel, fileName);
                    if (File.Exists(candidate)) return candidate;
                }
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new Exception("ChooserContrastTests could not locate " + fileName + ".");
    }
}
