using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-2001 idea 4: the still shade keeps the pipes readable. With gentle motion
/// off, a solved tile is mixed from SolvedTile toward StillStreamDeep by up to StillBloom.MaxMix.
/// For every pipe-like ink drawn on that shade, WCAG contrast must stay at least 3:1 under normal,
/// protanopia, deuteranopia and tritanopia, at every mix weight from 0 to 1. Colours are parsed
/// from MosseloraTheme.cs and checked against the constants below.
/// </summary>
internal static class StillShadeInkTests
{
    private const double Required = 3.0;
    private const string SolvedTileHex = "#E4F5EF";
    private const string StillStreamDeepHex = "#B9DDD3";
    private const string SolvedPipeHex = "#158190";
    private const string WetPipeHex = "#104953";
    private const string HintRingHex = "#9A6410";
    private const string AxleMarkHex = "#515085";

    private static readonly float[] MixWeights = { 0f, 0.25f, 0.5f, 0.75f, 1f };
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("StillShadeInkTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        string themeSource = File.ReadAllText(FindThemePath());
        Dictionary<string, double[]> palette = ParsePalette(themeSource);

        Expect(palette.ContainsKey("SolvedTile"), "MosseloraTheme.SolvedTile exists as a Hex colour");
        Expect(palette.ContainsKey("StillStreamDeep"), "MosseloraTheme.StillStreamDeep exists as a Hex colour");
        Expect(palette.ContainsKey("SolvedPipe"), "MosseloraTheme.SolvedPipe exists as a Hex colour");
        Expect(palette.ContainsKey("WetPipe"), "MosseloraTheme.WetPipe exists as a Hex colour");
        Expect(palette.ContainsKey("HintRing"), "MosseloraTheme.HintRing exists as a Hex colour");
        Expect(palette.ContainsKey("AxleMark"), "MosseloraTheme.AxleMark exists as a Hex colour");

        Expect(SameColour(palette["SolvedTile"], Hex(SolvedTileHex)), "MosseloraTheme.SolvedTile matches the test constant " + SolvedTileHex);
        Expect(SameColour(palette["StillStreamDeep"], Hex(StillStreamDeepHex)), "MosseloraTheme.StillStreamDeep matches the test constant " + StillStreamDeepHex);
        Expect(SameColour(palette["SolvedPipe"], Hex(SolvedPipeHex)), "MosseloraTheme.SolvedPipe matches the test constant " + SolvedPipeHex);
        Expect(SameColour(palette["WetPipe"], Hex(WetPipeHex)), "MosseloraTheme.WetPipe matches the test constant " + WetPipeHex);
        Expect(SameColour(palette["HintRing"], Hex(HintRingHex)), "MosseloraTheme.HintRing matches the test constant " + HintRingHex);
        Expect(SameColour(palette["AxleMark"], Hex(AxleMarkHex)), "MosseloraTheme.AxleMark matches the test constant " + AxleMarkHex);

        double[] ground = Hex(SolvedTileHex);
        double[] deep = Hex(StillStreamDeepHex);
        double[] deepest = Mix(ground, deep, StillBloom.MaxMix);
        Expect(deepest.Length == 3, "deepest still tile has three channels");
        Expect(Math.Abs(deepest[0] - (ground[0] + (deep[0] - ground[0]) * StillBloom.MaxMix)) <= 1e-9,
            "deepest still tile follows the linear mix formula");

        var inks = new Dictionary<string, double[]>
        {
            { "SolvedPipe", Hex(SolvedPipeHex) },
            { "WetPipe", Hex(WetPipeHex) },
            { "HintRing", Hex(HintRingHex) },
            { "AxleMark", Hex(AxleMarkHex) },
        };
        var visions = (ColourVision.Vision[])Enum.GetValues(typeof(ColourVision.Vision));

        double lowest = double.MaxValue;
        string lowestWhere = "";
        foreach (KeyValuePair<string, double[]> ink in inks)
        {
            foreach (ColourVision.Vision v in visions)
            {
                foreach (float w in MixWeights)
                {
                    double[] background = Mix(ground, deep, w * StillBloom.MaxMix);
                    double ratio = ColourVision.ContrastUnder(v, ink.Value, background);
                    string where = ink.Key + " under " + v + " at weight " + w.ToString("0.00", CultureInfo.InvariantCulture);
                    Expect(ratio >= Required,
                        where + " is " + Fmt(ratio) + ":1, needs " + Fmt(Required) + ":1");
                    if (ratio < lowest)
                    {
                        lowest = ratio;
                        lowestWhere = where;
                    }
                }
            }
        }

        Expect(lowest >= Required, "lowest still-shade ink contrast " + Fmt(lowest) + " (" + lowestWhere + ") is below " + Fmt(Required));
        return assertions;
    }

    private static double[] Mix(double[] from, double[] to, float amount)
    {
        var result = new double[3];
        for (int c = 0; c < 3; c++) result[c] = from[c] + (to[c] - from[c]) * amount;
        return result;
    }

    private static bool SameColour(double[] a, double[] b)
    {
        for (int i = 0; i < 3; i++)
            if (Math.Abs(a[i] - b[i]) > 1e-9) return false;
        return true;
    }

    private static double[] Hex(string html)
    {
        return new[]
        {
            Convert.ToInt32(html.Substring(1, 2), 16) / 255.0,
            Convert.ToInt32(html.Substring(3, 2), 16) / 255.0,
            Convert.ToInt32(html.Substring(5, 2), 16) / 255.0,
        };
    }

    private static string Fmt(double value)
    {
        return value.ToString("0.00", CultureInfo.InvariantCulture);
    }

    /// <summary>Reads every `public static readonly Color Name = Hex("#RRGGBB");` in MosseloraTheme.cs.</summary>
    private static Dictionary<string, double[]> ParsePalette(string source)
    {
        var palette = new Dictionary<string, double[]>();
        foreach (Match m in Regex.Matches(source, @"public static readonly Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
            palette[m.Groups[1].Value] = Hex("#" + m.Groups[2].Value);
        Expect(palette.Count >= 9, "theme palette parsed from MosseloraTheme.cs");
        return palette;
    }

    /// <summary>Finds MosseloraTheme.cs by walking up from the working directory and the test binary.</summary>
    private static string FindThemePath()
    {
        const string relative = "games/evergrove/Assets/Scripts/Unity/MosseloraTheme.cs";
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                string candidate = Path.Combine(dir, relative);
                if (File.Exists(candidate)) return candidate;
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new Exception("StillShadeInkTests could not locate " + relative + " from the working or binary directory.");
    }
}
