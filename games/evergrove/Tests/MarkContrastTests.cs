using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261210-0101, idea 4: the hint ring (EvergroveApp.Puzzle.cs) and the axle mark are
/// drawn over board tiles and must hold WCAG 1.4.11 non-text contrast (3:1) on every tile state
/// under normal vision and the three colour-vision simulations. ThemeContrastTests covers the
/// pipe channels and inks, not these marks. Colours are parsed from MosseloraTheme.cs so the
/// test cannot drift.
/// </summary>
internal static class MarkContrastTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("MarkContrastTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        Dictionary<string, double[]> rgb = ParseTheme(File.ReadAllText(ThemePath()));

        string[] marks = { "HintRing", "AxleMark" };
        string[] tiles = { "DryTile", "WetTile", "SolvedTile", "AnchoredTile", "HintRowTile", "HintFocusTile" };
        ColourVision.Vision[] visions =
        {
            ColourVision.Vision.Normal,
            ColourVision.Vision.Protanopia,
            ColourVision.Vision.Deuteranopia,
            ColourVision.Vision.Tritanopia,
        };

        Expect(rgb.ContainsKey("HintRing"), "HintRing is defined in MosseloraTheme.cs");
        Expect(rgb.ContainsKey("AxleMark"), "AxleMark is defined in MosseloraTheme.cs");

        double worst = double.MaxValue;
        string worstPair = "";
        foreach (string mark in marks)
            foreach (string tile in tiles)
            {
                Expect(rgb.ContainsKey(tile), tile + " is defined in MosseloraTheme.cs");
                foreach (ColourVision.Vision v in visions)
                {
                    double ratio = ColourVision.ContrastUnder(v, rgb[mark], rgb[tile]);
                    string pair = mark + " on " + tile + " under " + v;
                    if (ratio < worst)
                    {
                        worst = ratio;
                        worstPair = pair;
                    }
                    Expect(ratio >= 3.0, mark + " on " + tile + " under " + v + ": " +
                        ratio.ToString("0.00", CultureInfo.InvariantCulture) + ":1");
                }
            }

        Console.WriteLine("MarkContrastTests worst: " + worstPair + " " +
            worst.ToString("0.00", CultureInfo.InvariantCulture) + ":1");
        return assertions;
    }

    private static Dictionary<string, double[]> ParseTheme(string source)
    {
        var rgb = new Dictionary<string, double[]>(StringComparer.Ordinal);
        foreach (Match m in Regex.Matches(source, @"Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
        {
            string hex = m.Groups[2].Value;
            double r = int.Parse(hex.Substring(0, 2), NumberStyles.HexNumber) / 255.0;
            double g = int.Parse(hex.Substring(2, 2), NumberStyles.HexNumber) / 255.0;
            double b = int.Parse(hex.Substring(4, 2), NumberStyles.HexNumber) / 255.0;
            rgb[m.Groups[1].Value] = new double[] { r, g, b };
        }
        Expect(rgb.Count >= 20, "theme palette parsed from MosseloraTheme.cs");
        return rgb;
    }

    private static string ThemePath()
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                foreach (string rel in new[] { "games/evergrove/Assets/Scripts/Unity", "Assets/Scripts/Unity" })
                {
                    string candidate = Path.Combine(dir, rel, "MosseloraTheme.cs");
                    if (File.Exists(candidate)) return candidate;
                }
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new Exception("MarkContrastTests could not locate MosseloraTheme.cs.");
    }
}
