using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1601, idea 4: the not-yet text in the almanac (unfound neighbours, unseen
/// visitors) was drawn in a faded pencil ink (alpha 0.7 and 0.6 over Paper), which composites to
/// about 3.1:1 and 2.6:1, below WCAG 4.5:1 for players over 40. This pins the solid PencilInk token
/// that replaces it: >= 4.5:1 on Paper for every eye, clearly lighter than Ink, warm, and used by the
/// almanac instead of the old literal. Colours are parsed from the Unity sources.
/// </summary>
internal static class PencilInkTests
{
    private const double Required = 4.5;
    private const double MinInkDistance = 1.5;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("PencilInkTests failed: " + message);
    }

    public static int Run()
    {
        string unity = FindRepoFile("games/evergrove/Assets/Scripts/Unity");
        string themeSource = File.ReadAllText(Path.Combine(unity, "MosseloraTheme.cs"));
        string journalSource = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Journal.cs"));

        Dictionary<string, double[]> palette = ParsePalette(themeSource);
        Expect(palette.ContainsKey("PencilInk"), "MosseloraTheme.PencilInk exists as a Hex colour");
        Expect(palette.ContainsKey("Paper") && palette.ContainsKey("Ink"), "Paper and Ink parsed from MosseloraTheme.cs");

        double[] pencil = palette["PencilInk"];
        double[] paper = palette["Paper"];
        double[] ink = palette["Ink"];

        // Warm and lighter than Ink: R > G > B on the token itself.
        Expect(pencil[0] > pencil[1] && pencil[1] > pencil[2], "PencilInk is warm (R > G > B)");

        // WCAG 4.5:1 on Paper under every simulated vision type.
        var visions = (ColourVision.Vision[])Enum.GetValues(typeof(ColourVision.Vision));
        var report = new List<string>();
        foreach (ColourVision.Vision v in visions)
        {
            double ratio = ContrastUnder(v, pencil, paper);
            report.Add(v + " " + Fmt(ratio));
            Expect(ratio >= Required,
                $"PencilInk on Paper under {v} is {Fmt(ratio)}:1, needs {Fmt(Required)}:1");
        }

        // Still distinct from Ink (found rows) under normal vision.
        double inkDistance = ContrastUnder(ColourVision.Vision.Normal, pencil, ink);
        Expect(inkDistance >= MinInkDistance,
            $"PencilInk vs Ink is {Fmt(inkDistance)}:1, needs {Fmt(MinInkDistance)}:1");

        // The old faded ink, composited over Paper exactly as Unity blends it (sRGB, alpha over).
        double[] oldInk = { 0.4, 0.36, 0.3 };
        double oldAt07 = ContrastUnder(ColourVision.Vision.Normal, Composite(oldInk, 0.7, paper), paper);
        double oldAt06 = ContrastUnder(ColourVision.Vision.Normal, Composite(oldInk, 0.6, paper), paper);
        Expect(oldAt07 < Required && oldAt06 < Required, "the old faded ink really was below 4.5:1 (finding recorded)");

        // The old literal is gone from every Unity script.
        foreach (string file in Directory.GetFiles(unity, "*.cs", SearchOption.AllDirectories))
        {
            string text = File.ReadAllText(file);
            Expect(!text.Contains("new Color(0.4f, 0.36f, 0.3f,"),
                "no faded pencil literal remains in " + Path.GetFileName(file));
        }

        // The almanac uses the token, not a literal.
        int uses = Regex.Matches(journalSource, @"MosseloraTheme\.PencilInk\b").Count;
        Expect(uses >= 4, $"EvergroveApp.Journal.cs uses PencilInk at least 4 times (found {uses})");

        Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
            "PencilInk: #{0} on Paper {1}; vs Ink {2}:1 normal. Old faded ink on Paper: alpha 0.7 {3}:1, alpha 0.6 {4}:1.",
            Hex(pencil), string.Join(", ", report), Fmt(inkDistance), Fmt(oldAt07), Fmt(oldAt06)));

        return assertions;
    }

    /// <summary>WCAG ratio of two sRGB 0..1 colours after the vision simulation is applied to both.</summary>
    private static double ContrastUnder(ColourVision.Vision v, double[] a, double[] b)
    {
        double[] sa = ColourVision.Simulate(a[0], a[1], a[2], v);
        double[] sb = ColourVision.Simulate(b[0], b[1], b[2], v);
        return ColourVision.Contrast(
            ColourVision.RelativeLuminance(sa[0], sa[1], sa[2]),
            ColourVision.RelativeLuminance(sb[0], sb[1], sb[2]));
    }

    private static double[] Composite(double[] text, double alpha, double[] background)
    {
        return new[]
        {
            alpha * text[0] + (1 - alpha) * background[0],
            alpha * text[1] + (1 - alpha) * background[1],
            alpha * text[2] + (1 - alpha) * background[2],
        };
    }

    private static string Hex(double[] c)
    {
        return string.Format(CultureInfo.InvariantCulture, "{0:X2}{1:X2}{2:X2}",
            (int)Math.Round(c[0] * 255), (int)Math.Round(c[1] * 255), (int)Math.Round(c[2] * 255));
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
        {
            string hex = m.Groups[2].Value;
            palette[m.Groups[1].Value] = new[]
            {
                Convert.ToInt32(hex.Substring(0, 2), 16) / 255.0,
                Convert.ToInt32(hex.Substring(2, 2), 16) / 255.0,
                Convert.ToInt32(hex.Substring(4, 2), 16) / 255.0,
            };
        }
        Expect(palette.Count >= 9, "theme palette parsed from MosseloraTheme.cs");
        return palette;
    }

    /// <summary>Finds a folder by walking up from the working directory and the test binary.</summary>
    private static string FindRepoFile(string relativeFolder)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                string candidate = Path.Combine(dir, relativeFolder);
                if (File.Exists(Path.Combine(candidate, "MosseloraTheme.cs")))
                    return candidate;
                string inner = Path.Combine(dir, relativeFolder.Substring("games/evergrove/".Length));
                if (relativeFolder.StartsWith("games/evergrove/") && File.Exists(Path.Combine(inner, "MosseloraTheme.cs")))
                    return inner;
                dir = Path.GetDirectoryName(dir);
            }
        }
        throw new Exception("PencilInkTests could not locate " + relativeFolder + " from the working or binary directory.");
    }
}
