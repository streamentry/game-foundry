using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261206-0100, idea 4: the unfound slots of the memory shelf (your firsts) were drawn
/// as a 0.16-alpha pencil literal over Paper, about 1.2:1, so the shelf looked empty to adults 40+.
/// This pins the replacement: the book's one "not yet" ink, UnfoundInk (MosseloraTheme.PencilInk at
/// UnfoundAlpha over Paper), which keeps >= 3:1 (WCAG 1.4.11 non-text) under all four vision types and
/// stays quieter than the solid token. Vision 20261209-2031 idea 4: the memory shelf, almanac, pairings
/// and visitors all use UnfoundInk, so the old 0.16 and 0.18 literals must not return anywhere in the Journal.
/// Colours are parsed from the Unity sources; kept slots are not covered here.
/// </summary>
internal static class ShelfSilhouetteTests
{
    private const double Required = 3.0;
    private const int MinUnfoundInkUses = 5;
    private const string MemoryShelfMethod = "private void MemoryShelfRow(";
    private const string OldLiteral16 = "new Color(0.33f, 0.30f, 0.25f, 0.16f)";
    private const string OldLiteral18 = "new Color(0.33f, 0.30f, 0.25f, 0.18f)";
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ShelfSilhouetteTests failed: " + message);
    }

    public static int Run()
    {
        string unity = FindRepoFile("games/evergrove/Assets/Scripts/Unity");
        string themeSource = File.ReadAllText(Path.Combine(unity, "MosseloraTheme.cs"));
        string journalSource = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Journal.cs"));

        Dictionary<string, double[]> palette = ParsePalette(themeSource);
        Expect(palette.ContainsKey("PencilInk") && palette.ContainsKey("Paper"), "PencilInk and Paper parsed from MosseloraTheme.cs");
        double[] pencil = palette["PencilInk"];
        double[] paper = palette["Paper"];

        string shelf = ExtractMethod(journalSource, MemoryShelfMethod);
        Expect(shelf.Length > 0, "MemoryShelfRow found in EvergroveApp.Journal.cs");

        // The old near-invisible literals are gone from the whole Journal, not just the shelf.
        Expect(!journalSource.Contains(OldLiteral16), "Journal no longer uses the old 0.16-alpha literal");
        Expect(!journalSource.Contains(OldLiteral18), "Journal no longer uses the old 0.18-alpha literal");

        // The one unfound ink is a helper of PencilInk rgb with the named alpha constant, and the constant is 0 < a < 1.
        Expect(Regex.IsMatch(journalSource, @"private static Color UnfoundInk => new Color\(MosseloraTheme\.PencilInk\.r, MosseloraTheme\.PencilInk\.g, MosseloraTheme\.PencilInk\.b, UnfoundAlpha\);"),
            "UnfoundInk helper is PencilInk rgb with UnfoundAlpha");
        Expect(Regex.IsMatch(shelf, @"\bUnfoundInk\b"), "MemoryShelfRow uses UnfoundInk");
        int uses = Regex.Matches(journalSource, @"\bUnfoundInk\b").Count - 1; // minus the helper definition
        Expect(uses >= MinUnfoundInkUses, $"UnfoundInk is used at least {MinUnfoundInkUses} times (found {uses})");
        double alpha = ParseAlphaConstant(journalSource, "UnfoundAlpha");
        Expect(alpha > 0 && alpha < 1, $"UnfoundAlpha is between 0 and 1 (found {Fmt(alpha)})");

        // Composite exactly as Unity alpha-blends it (sRGB, alpha over Paper), then vision-simulated.
        double[] composite = Composite(pencil, alpha, paper);
        var visions = (ColourVision.Vision[])Enum.GetValues(typeof(ColourVision.Vision));
        var ratios = new List<string>();
        foreach (ColourVision.Vision v in visions)
        {
            double ratio = ColourVision.ContrastUnder(v, composite, paper);
            ratios.Add(v + " " + Fmt(ratio));
            Expect(ratio >= Required, $"unfound silhouette on Paper under {v} is {Fmt(ratio)}:1, needs {Fmt(Required)}:1");
        }

        // Quieter than kept art: below the solid PencilInk contrast under normal vision.
        double solid = ColourVision.ContrastUnder(ColourVision.Vision.Normal, pencil, paper);
        double normal = ColourVision.ContrastUnder(ColourVision.Vision.Normal, composite, paper);
        Expect(normal < solid, $"silhouette ({Fmt(normal)}:1) is quieter than solid PencilInk ({Fmt(solid)}:1)");

        Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
            "Memory shelf unfound: PencilInk alpha {0} over Paper; ratios {1} (solid {2}:1 normal).",
            Fmt(alpha), string.Join(", ", ratios), Fmt(solid)));

        return assertions;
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

    /// <summary>Returns the text of one method from its signature up to the next line that closes it at 8 spaces.</summary>
    private static string ExtractMethod(string source, string signature)
    {
        int start = source.IndexOf(signature, StringComparison.Ordinal);
        if (start < 0) return string.Empty;
        int end = source.IndexOf("\n        }\n", start, StringComparison.Ordinal);
        return end < 0 ? string.Empty : source.Substring(start, end - start);
    }

    private static double ParseAlphaConstant(string source, string name)
    {
        Match m = Regex.Match(source, @"private const float " + name + @" = ([0-9.]+)f;");
        Expect(m.Success, name + " declared as a float constant in EvergroveApp.Journal.cs");
        return double.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture);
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
        throw new Exception("ShelfSilhouetteTests could not locate " + relativeFolder + " from the working or binary directory.");
    }
}
