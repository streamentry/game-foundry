using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0401, idea 4: the previewed choice card stands out for every eye. A tapped card
/// fills with LeafSoft and takes a LeafAction edge; other cards keep CardFill with a CardEdge. Colours are
/// parsed from MosseloraTheme.cs and checked under Normal, Protanopia, Deuteranopia and Tritanopia.
/// Measured 2026-11-29 (lowest ratio): LeafAction vs LeafSoft 4.742 (protanopia); LeafAction vs Paper
/// 5.146 (protanopia); LeafAction vs CardEdge 3.554 (protanopia). MosseloraTheme.LeafAction is unchanged.
/// </summary>
internal static class PreviewCardTests
{
    private const double MinContrast = 3.0;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("PreviewCardTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        Dictionary<string, double[]> theme = ParseTheme(File.ReadAllText(UnityPath("MosseloraTheme.cs")));
        double[] selectedEdge = theme["LeafAction"];
        double[] selectedFill = theme["LeafSoft"];
        double[] paper = theme["Paper"];
        double[] unselectedEdge = theme["CardEdge"];

        var pairs = new[]
        {
            new KeyValuePair<string, double[]>("LeafAction vs LeafSoft", selectedFill),
            new KeyValuePair<string, double[]>("LeafAction vs Paper", paper),
            new KeyValuePair<string, double[]>("LeafAction vs CardEdge", unselectedEdge),
        };

        foreach (KeyValuePair<string, double[]> pair in pairs)
        {
            double lowest = double.MaxValue;
            ColourVision.Vision lowestVision = ColourVision.Vision.Normal;
            foreach (ColourVision.Vision v in AllVisions())
            {
                double contrast = ColourVision.ContrastUnder(v, selectedEdge, pair.Value);
                Expect(contrast >= MinContrast,
                    pair.Key + " is at least 3:1 under " + v + ", was " + Format(contrast));
                if (contrast < lowest) { lowest = contrast; lowestVision = v; }
            }
            Console.WriteLine("PreviewCardTests " + pair.Key + ": lowest " + Format(lowest) + " under " + lowestVision);
        }

        // The selected state must still be drawn from these colours, not from a literal copy.
        string settings = File.ReadAllText(UnityPath("EvergroveApp.Settings.cs"));
        Expect(settings.Contains("selected ? MosseloraTheme.LeafSoft : MosseloraTheme.CardFill"),
            "EvergroveApp.Settings.cs fills a selected choice card with MosseloraTheme.LeafSoft");
        Expect(settings.Contains("selected ? MosseloraTheme.LeafAction : MosseloraTheme.CardEdge"),
            "EvergroveApp.Settings.cs edges a selected choice card with MosseloraTheme.LeafAction");

        return assertions;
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

    private static Dictionary<string, double[]> ParseTheme(string source)
    {
        var colours = new Dictionary<string, double[]>(StringComparer.Ordinal);
        foreach (Match m in Regex.Matches(source, @"Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
        {
            string hex = m.Groups[2].Value;
            colours[m.Groups[1].Value] = new double[]
            {
                int.Parse(hex.Substring(0, 2), NumberStyles.HexNumber) / 255.0,
                int.Parse(hex.Substring(2, 2), NumberStyles.HexNumber) / 255.0,
                int.Parse(hex.Substring(4, 2), NumberStyles.HexNumber) / 255.0,
            };
        }
        foreach (string name in new[] { "LeafAction", "LeafSoft", "Paper", "CardEdge" })
            Expect(colours.ContainsKey(name), name + " parsed from MosseloraTheme.cs");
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
        throw new Exception("PreviewCardTests could not locate " + fileName + ".");
    }
}
