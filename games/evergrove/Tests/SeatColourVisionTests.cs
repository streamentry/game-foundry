using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1201, idea 4: each seat's colour stays apart for every eye. On one device a coloured
/// pip shows whose turn it is, so every pair of TurnPalette colours must stay at least 0.15 apart (RGB distance
/// of simulated colours, the same metric and threshold as the axle gate in ColourVisionTests) under Normal,
/// Protanopia, Deuteranopia and Tritanopia (Machado 2009, severity 1.0). Each seat's PipInk must also reach WCAG
/// 3:1 against the card it is drawn on (CardFill), and against Paper, measured on the simulated colours.
/// Findings (2026-11-29). Pip inks: fixed in the same run (TurnPalette.PipInk now darkens until 3:1 holds under all
/// four visions), so the pip pins below are zero and act as a requirement. Seat pair: fixed in vision run
/// 20261129-1601 idea 3 (TurnPalette rose 0.56,0.37,0.40 -> 0.555,0.365,0.400), so the seat pins are zero too.
/// Every seat pair must now reach 0.15 under all four visions; the threshold is not weakened.
///   Seat pairs under 0.15 before the fix: sage/rose under deuteranopia, 0.145 (#8C8670 vs #726F65).
///   Pip inks under 3:1 before the fix: sky on CardFill under protanopia 2.894 (#8792AD on #FAF6EB);
///                       sky on Paper under protanopia 2.912 (#848EA8 on #F6F1E2);
///                       honey on Paper under deuteranopia 2.984 (#988E60 on #F8F3E3).
/// Lowest values now: seat distance 0.152 (sage/rose, deuteranopia; was 0.145), pip contrast 3.045 (sky on CardFill,
/// protanopia), so every pip reads at 3:1 or more. Tritanopia is clean.
/// </summary>
internal static class SeatColourVisionTests
{
    private const double MinSeatDistance = 0.15;
    private const double MinPipContrast = 3.0;
    private static int assertions;

    // Pinned failing counts, in AllVisions() order: Normal, Protanopia, Deuteranopia, Tritanopia.
    // Zero: every seat pair reaches 0.15 under every vision (sage/rose under deuteranopia was the one failure).
    private static readonly int[] PinnedSeatFailures = { 0, 0, 0, 0 };

    // Pinned failing pip-ink counts per background (rows), in AllVisions() order.
    private static readonly string[] PipBackgrounds = { "CardFill", "Paper" };
    private static readonly int[,] PinnedPipFailures =
    {
        { 0, 0, 0, 0 }, // CardFill: fixed (sky under protanopia was 2.894)
        { 0, 0, 0, 0 }, // Paper: fixed (sky under protanopia 2.912, honey under deuteranopia 2.984)
    };

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SeatColourVisionTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        Dictionary<string, float[]> theme = ParseTheme(File.ReadAllText(ThemePath()));

        ColourVision.Vision[] visions = AllVisions();
        for (int k = 0; k < visions.Length; k++)
            AssertSeatsStayApart(visions[k], PinnedSeatFailures[k]);

        for (int b = 0; b < PipBackgrounds.Length; b++)
            for (int k = 0; k < visions.Length; k++)
                AssertPipInksRead(PipBackgrounds[b], theme[PipBackgrounds[b]], visions[k], PinnedPipFailures[b, k]);

        Console.WriteLine("SeatColourVision: " + assertions + " assertions, pinned to observed failures");
        return assertions;
    }

    // Every pair of seat colours is at least 0.15 apart under this vision. The pinned count is the observed number of pairs below it.
    private static void AssertSeatsStayApart(ColourVision.Vision v, int pinned)
    {
        var failing = new List<string>();
        double lowest = double.MaxValue;
        string lowestAt = "";
        for (int i = 0; i < TurnPalette.Count; i++)
        {
            for (int j = i + 1; j < TurnPalette.Count; j++)
            {
                double[] a = SeatSimulated(i, v);
                double[] b = SeatSimulated(j, v);
                double distance = Distance(a, b);
                string pair = TurnPalette.Name(i) + "/" + TurnPalette.Name(j);
                if (distance < lowest) { lowest = distance; lowestAt = pair; }
                if (distance < MinSeatDistance)
                    failing.Add(pair + " " + Fmt(distance) + " " + Hex(a) + " vs " + Hex(b));
            }
        }
        Console.WriteLine("seat distance " + v + ": lowest " + Fmt(lowest) + " (" + lowestAt + "), below 0.15: " + failing.Count +
                          (failing.Count > 0 ? " [" + string.Join("; ", failing) + "]" : ""));
        Expect(failing.Count == pinned,
            "seat pairs below 0.15 under " + v + " were " + failing.Count + ", pinned " + pinned + "; " + string.Join("; ", failing));
    }

    // Each seat's pip ink reads at 3:1 on this background under this vision. The pinned count is the observed number of seats below it.
    private static void AssertPipInksRead(string backgroundName, float[] background, ColourVision.Vision v, int pinned)
    {
        var failing = new List<string>();
        double lowest = double.MaxValue;
        string lowestAt = "";
        for (int i = 0; i < TurnPalette.Count; i++)
        {
            float[] ink = TurnPalette.PipInk(i, background);
            double contrast = SimulatedContrast(ink, background, v);
            string seat = TurnPalette.Name(i) + " pip on " + backgroundName;
            if (contrast < lowest) { lowest = contrast; lowestAt = seat; }
            if (contrast < MinPipContrast)
                failing.Add(seat + " " + Fmt(contrast) + " " + Hex(Simulate(ink, v)) + " on " + Hex(Simulate(background, v)));
        }
        Console.WriteLine("pip contrast " + v + " on " + backgroundName + ": lowest " + Fmt(lowest) + " (" + lowestAt + "), below 3:1: " + failing.Count +
                          (failing.Count > 0 ? " [" + string.Join("; ", failing) + "]" : ""));
        Expect(failing.Count == pinned,
            "pip inks below 3:1 on " + backgroundName + " under " + v + " were " + failing.Count + ", pinned " + pinned +
            "; " + string.Join("; ", failing));
    }

    private static double[] SeatSimulated(int turn, ColourVision.Vision v)
    {
        float[] c = TurnPalette.Rgb(turn);
        return ColourVision.Simulate(c[0], c[1], c[2], v);
    }

    private static double SimulatedContrast(float[] ink, float[] background, ColourVision.Vision v)
    {
        double[] simInk = Simulate(ink, v);
        double[] simBg = Simulate(background, v);
        return TurnPalette.Contrast(
            TurnPalette.Luminance((float)simInk[0], (float)simInk[1], (float)simInk[2]),
            TurnPalette.Luminance((float)simBg[0], (float)simBg[1], (float)simBg[2]));
    }

    private static double Distance(double[] a, double[] b)
    {
        double dr = a[0] - b[0], dg = a[1] - b[1], db = a[2] - b[2];
        return Math.Sqrt(dr * dr + dg * dg + db * db);
    }

    private static string Fmt(double value)
    {
        return value.ToString("0.000", CultureInfo.InvariantCulture);
    }

    private static string Hex(double[] rgb)
    {
        return "#" + ToByte(rgb[0]).ToString("X2") + ToByte(rgb[1]).ToString("X2") + ToByte(rgb[2]).ToString("X2");
    }

    private static int ToByte(double channel)
    {
        return (int)Math.Round(Math.Max(0.0, Math.Min(1.0, channel)) * 255.0);
    }

    private static double[] Simulate(float[] c, ColourVision.Vision v)
    {
        return ColourVision.Simulate(c[0], c[1], c[2], v);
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

    private static Dictionary<string, float[]> ParseTheme(string source)
    {
        var colours = new Dictionary<string, float[]>(StringComparer.Ordinal);
        foreach (Match m in Regex.Matches(source, @"Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
        {
            string hex = m.Groups[2].Value;
            colours[m.Groups[1].Value] = new float[]
            {
                int.Parse(hex.Substring(0, 2), NumberStyles.HexNumber) / 255f,
                int.Parse(hex.Substring(2, 2), NumberStyles.HexNumber) / 255f,
                int.Parse(hex.Substring(4, 2), NumberStyles.HexNumber) / 255f,
            };
        }
        Expect(colours.ContainsKey("CardFill") && colours.ContainsKey("Paper"),
            "CardFill and Paper parsed from MosseloraTheme.cs");
        return colours;
    }

    private static string ThemePath()
    {
        return UnityPath("MosseloraTheme.cs");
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
        throw new Exception("SeatColourVisionTests could not locate " + fileName + ".");
    }
}
