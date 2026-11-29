using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0801: text drawn over the garden painting must keep WCAG 4.5:1 through the
/// whole day, not only at noon. The evening shade, the winter snow veil, the season grade and the
/// day-light wash sit over the painting and under every thing, sign and mark. Only text whose
/// background is the painting and that is drawn under those layers is checked here. Colours and
/// literals are parsed from the Unity sources so this test cannot drift from what the map draws.
/// The beyond-the-mist stretch name failed at night (run 20261129-0801, 1.69:1 at midnight). Vision
/// run 20261129-2001 resolves it by hiding the name when it cannot be read at 4.5:1 (FarSign.Readable),
/// so the hidden samples must be exactly the ones below 4.5:1; see CheckFarSign().
/// </summary>
internal static class NightSignTests
{
    private const double Required = 4.5;
    // winter: snow veil keeps the name in the mist; finding recorded in vision run 20261129-2001
    private const int WinterShownSamples = 0;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("NightSignTests failed: " + message);
    }

    private sealed class Pair
    {
        public string Name = "";
        public GradeRgb Text;
        public float TextAlpha = 1f;
        public GradeRgb Background;
    }

    /// <summary>The lowest contrast seen for one model, with where it happened.</summary>
    private sealed class Worst
    {
        public double Ratio = double.MaxValue;
        public string Where = "";
        public int Samples;
        public int Below;
    }

    public static int Run()
    {
        string unity = FindRepoFile("games/evergrove/Assets/Scripts/Unity");
        string themeSource = File.ReadAllText(Path.Combine(unity, "MosseloraTheme.cs"));
        string mapSource = File.ReadAllText(Path.Combine(unity, "GardenMapView.cs"));
        Dictionary<string, GradeRgb> palette = ParsePalette(themeSource);
        GradeRgb paper = Get(palette, "Paper");

        // Literals read from GardenMapView.cs.
        Match beyond = Regex.Match(mapSource,
            @"beyond\.color = new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, ([\d.]+)f\);");
        Expect(beyond.Success, "beyond-the-mist text colour found in GardenMapView.cs");
        Match shadeLit = Regex.Match(mapSource,
            @"dim\.color = new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, Dark\);");
        Expect(shadeLit.Success, "evening shade colour (alpha Dark) found in GardenMapView.cs");
        Match snowLit = Regex.Match(mapSource,
            @"veil\.color = new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, SeasonLook\.SnowLying");
        Expect(snowLit.Success, "snow veil colour found in GardenMapView.cs");
        Match labelLit = Regex.Match(mapSource, @"label\.color = MosseloraTheme\.(\w+);");
        Expect(labelLit.Success, "river-name sign label colour found in GardenMapView.cs");

        // Draw order. Each night layer is a later sibling under the land than the stretch that
        // holds the beyond-the-mist text, and the river-name plank is drawn after the layers.
        int mist = SourceIndex(mapSource, "\"Next reach in mist\"");
        int shade = SourceIndex(mapSource, "\"Evening shade\"");
        int snow = SourceIndex(mapSource, "\"Snow lying\"");
        int grade = SourceIndex(mapSource, "\"Season grade\"");
        int light = SourceIndex(mapSource, "\"Day light\"");
        int plank = SourceIndex(mapSource, "\"River name \"");
        Expect(mist < shade, "next-reach mist is drawn before the evening shade");
        Expect(shade < snow && snow < grade && grade < light,
            "night layers drawn in order: Evening shade, Snow lying, Season grade, Day light");
        Expect(light < plank, "river-name plank is drawn after the night layers (not darkened)");
        Expect(Regex.IsMatch(mapSource, @"view\.apronRect = nextRect;"),
            "beyond-the-mist text is parented to the next-reach stretch (apronRect = nextRect)");

        // Only text over the painting is checked under the night layers (SeasonContrastTests Graded == true).
        var graded = new List<Pair>
        {
            new Pair
            {
                Name = "Beyond-the-mist text on the next stretch",
                Text = ParseRgb(beyond),
                TextAlpha = ParseAlpha(beyond),
                Background = paper, // the painting under the mist, as SeasonContrastTests models it
            },
        };
        GradeRgb shadeRgb = ParseRgb(shadeLit);
        GradeRgb snowRgb = ParseRgb(snowLit);

        var seasons = new[] { Season.Spring, Season.Summer, Season.Autumn, Season.Winter };
        int checkedPairs = 0;
        var failures = new List<string>();

        foreach (Pair pair in graded)
        {
            // Model A (the brief): text is drawn on top of the night layers, with its own alpha.
            var onTop = new Worst();
            // Model B (sibling order): the text sits in the stretch drawn before the layers,
            // so the layers also lie over the text.
            var underLayers = new Worst();

            foreach (Season season in seasons)
            {
                for (int minute = 0; minute <= 1425; minute += 15)
                {
                    DayTint tint = DayLight.TintAt(minute / 60, minute % 60);

                    GradeRgb groundA = Layers(paper, season, tint, shadeRgb, snowRgb);
                    GradeRgb textA = SeasonGrade.Over(pair.Text, pair.TextAlpha, groundA);
                    Record(onTop, SeasonGrade.Contrast(textA, groundA), season, minute);

                    GradeRgb textPainted = SeasonGrade.Over(pair.Text, pair.TextAlpha, paper);
                    GradeRgb textB = Layers(textPainted, season, tint, shadeRgb, snowRgb);
                    GradeRgb groundB = Layers(paper, season, tint, shadeRgb, snowRgb);
                    Record(underLayers, SeasonGrade.Contrast(textB, groundB), season, minute);
                }
            }

            checkedPairs++;
            Console.WriteLine(Describe(pair.Name + " [text on top of the layers]", onTop));
            Console.WriteLine(Describe(pair.Name + " [text under the layers]", underLayers));

            // Model A is printed for comparison only: GardenMapView parents this text to the next
            // stretch, which is drawn before the night layers, so model B is what the player sees.
            // The beyond-the-mist name is not required to pass here: it is hidden when unreadable,
            // and CheckFarSign() requires exactly the hidden samples to be the unreadable ones.
            if (!pair.Name.StartsWith("Beyond-the-mist", StringComparison.Ordinal) && underLayers.Ratio < Required)
                failures.Add($"{pair.Name} (text under the layers) is {Fmt(underLayers.Ratio)}:1 at {underLayers.Where}, needs {Fmt(Required)}:1");
            Expect(onTop.Samples == 96 * seasons.Length, $"{pair.Name} sampled every 15 minutes in every season");

            if (pair.Name.StartsWith("Beyond-the-mist", StringComparison.Ordinal))
                CheckFarSign(pair, mapSource, shadeRgb, snowRgb, seasons);
        }

        Console.WriteLine("Not under the night layers (not checked): the river-name sign label (" + labelLit.Groups[1].Value +
            ") sits on the stream-sign plank, which is drawn after Day light, so the night layers never darken it;");
        Console.WriteLine("  the UI and toast pairs in SeasonContrastTests (Ink, SecondaryInk, EarthInk, White on the action buttons, Ink on QuietAction) sit on cards and buttons, not the painting.");
        Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
            "NightSign: {0} pair checked x {1} seasons x 96 times of day (every 15 minutes).",
            checkedPairs, seasons.Length));

        Expect(checkedPairs >= 1, "at least one pair is checked under the night layers");
        foreach (string failure in failures)
            Expect(false, failure);

        return assertions;
    }

    /// <summary>
    /// Vision run 20261129-2001, idea 4: the beyond-the-mist name is drawn only when FarSign says it
    /// reads at 4.5:1. Checks FarSign's literals against GardenMapView and the palette, that FarSign
    /// equals this test's own model B for every season and quarter-hour, that the hidden samples are
    /// exactly those below 4.5:1, that the name shows at noon, and that ShowDrops asks before drawing.
    /// </summary>
    private static void CheckFarSign(Pair pair, string mapSource, GradeRgb shadeRgb, GradeRgb snowRgb, Season[] seasons)
    {
        // Literals in FarSign are the ones GardenMapView draws with.
        Match beyond = Regex.Match(mapSource,
            @"beyond\.color = new Color\(([\d.]+)f, ([\d.]+)f, ([\d.]+)f, ([\d.]+)f\);");
        GradeRgb textLit = ParseRgb(beyond);
        Expect(FarSign.TextInk.R == textLit.R && FarSign.TextInk.G == textLit.G && FarSign.TextInk.B == textLit.B
            && FarSign.TextAlpha == ParseAlpha(beyond), "FarSign text colour and alpha equal GardenMapView's beyond.color");
        Expect(FarSign.Shade.R == shadeRgb.R && FarSign.Shade.G == shadeRgb.G && FarSign.Shade.B == shadeRgb.B,
            "FarSign evening shade colour equals GardenMapView's dim.color");
        Expect(FarSign.Snow.R == snowRgb.R && FarSign.Snow.G == snowRgb.G && FarSign.Snow.B == snowRgb.B,
            "FarSign snow colour equals GardenMapView's veil.color");
        Expect(Math.Abs(FarSign.Paper.R - pair.Background.R) < 1e-9 && Math.Abs(FarSign.Paper.G - pair.Background.G) < 1e-9
            && Math.Abs(FarSign.Paper.B - pair.Background.B) < 1e-9, "FarSign paper equals the house Paper colour");

        // Source: ShowDrops asks FarSign before it creates the name.
        int showDrops = mapSource.IndexOf("void ShowDrops(", StringComparison.Ordinal);
        int ask = mapSource.IndexOf("FarSign.Readable(", StringComparison.Ordinal);
        int create = mapSource.IndexOf("new GameObject(\"Beyond the mist\"", StringComparison.Ordinal);
        Expect(showDrops >= 0 && ask > showDrops && ask < create,
            "GardenMapView.ShowDrops calls FarSign.Readable( before it creates \"Beyond the mist\"");

        int total = 0, hiddenBelow = 0, shownAbove = 0, hidden = 0;
        int shownTotal = 0;
        int winterShown = 0;
        double maxDiff = 0;
        var lines = new List<string>();
        foreach (Season season in seasons)
        {
            int shown = 0, first = -1, last = -1;
            for (int minute = 0; minute <= 1425; minute += 15)
            {
                DayTint tint = DayLight.TintAt(minute / 60, minute % 60);
                GradeRgb textPainted = SeasonGrade.Over(pair.Text, pair.TextAlpha, pair.Background);
                GradeRgb textB = Layers(textPainted, season, tint, shadeRgb, snowRgb);
                GradeRgb groundB = Layers(pair.Background, season, tint, shadeRgb, snowRgb);
                double modelB = SeasonGrade.Contrast(textB, groundB);

                double far = FarSign.Contrast(tint.Dark, new GradeRgb(tint.R, tint.G, tint.B), tint.A, season);
                maxDiff = Math.Max(maxDiff, Math.Abs(far - modelB));

                bool readable = FarSign.Readable(tint.Dark, new GradeRgb(tint.R, tint.G, tint.B), tint.A, season);
                total++;
                if (readable)
                {
                    shown++;
                    shownTotal++;
                    if (first < 0) first = minute;
                    last = minute;
                    if (modelB < Required) shownAbove++;
                }
                else
                {
                    hidden++;
                    if (modelB >= Required) hiddenBelow++;
                }
                if (minute == 720 && season != Season.Winter)
                    Expect(readable, $"the beyond-the-mist name shows at noon in {season} ({Fmt(modelB)}:1)");
                if (minute == 720 && season == Season.Winter)
                {
                    // winter: snow veil keeps the name in the mist; finding recorded in vision run 20261129-2001
                    Expect(modelB < Required && !readable, "winter noon name is hidden by the snow veil");
                    Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
                        "FarSign winter noon ratio (12:00 Winter): {0}:1, hidden", Fmt(modelB)));
                }
            }
            lines.Add(string.Format(CultureInfo.InvariantCulture, "  {0}: shown {1}/96, earliest {2}, latest {3}",
                season, shown, Clock(first), Clock(last)));
            if (season == Season.Winter) winterShown = shown;
        }

        // winter: snow veil keeps the name in the mist; finding recorded in vision run 20261129-2001
        Expect(winterShown == WinterShownSamples,
            "winter shown samples changed: " + winterShown + " (pinned " + WinterShownSamples + ")");

        Expect(maxDiff < 1e-9, "FarSign.Contrast equals the model B ratio for every season and quarter-hour (max diff " + maxDiff.ToString("G3", CultureInfo.InvariantCulture) + ")");
        Expect(shownAbove == 0, "every shown sample reads at 4.5:1 or better under the layers");
        Expect(hiddenBelow == 0, "every hidden sample is below 4.5:1 under the layers (none hidden that would read)");
        Expect(hidden > 0, "some night samples are hidden (the finding is real and the rule is in use)");

        Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
            "FarSign beyond-the-mist name: shown {0}/{1} samples (hidden {2}).", shownTotal, total, hidden));
        foreach (string line in lines) Console.WriteLine(line);
    }

    private static string Clock(int minute)
    {
        if (minute < 0) return "none";
        return string.Format(CultureInfo.InvariantCulture, "{0:00}:{1:00}", minute / 60, minute % 60);
    }

    /// <summary>The night layers over a scene colour, in the order GardenMapView draws them.</summary>
    private static GradeRgb Layers(GradeRgb scene, Season season, DayTint tint, GradeRgb shade, GradeRgb snow)
    {
        GradeRgb c = scene;
        if (tint.Dark > 0.005f) c = SeasonGrade.Over(shade, tint.Dark, c);
        float veil = SeasonLook.SnowLying(season);
        if (veil > 0f) c = SeasonGrade.Over(snow, veil, c);
        c = SeasonGrade.Apply(c, season);
        if (tint.A > 0.005f) c = SeasonGrade.Over(new GradeRgb(tint.R, tint.G, tint.B), tint.A, c);
        return c;
    }

    private static void Record(Worst worst, double ratio, Season season, int minute)
    {
        worst.Samples++;
        if (ratio < Required) worst.Below++;
        if (ratio < worst.Ratio)
        {
            worst.Ratio = ratio;
            worst.Where = string.Format(CultureInfo.InvariantCulture, "{0:00}:{1:00} {2}", minute / 60, minute % 60, season);
        }
    }

    private static string Describe(string label, Worst worst)
    {
        return string.Format(CultureInfo.InvariantCulture,
            "{0}: lowest {1}:1 at {2}; {3} of {4} samples below {5}:1",
            label, Fmt(worst.Ratio), worst.Where, worst.Below, worst.Samples, Required);
    }

    private static string Fmt(double value)
    {
        return value.ToString("0.00", CultureInfo.InvariantCulture);
    }

    private static int SourceIndex(string source, string token)
    {
        int at = source.IndexOf(token, StringComparison.Ordinal);
        Expect(at >= 0, $"{token} found in GardenMapView.cs");
        return at;
    }

    private static GradeRgb Get(Dictionary<string, GradeRgb> palette, string name)
    {
        Expect(palette.ContainsKey(name), $"palette colour {name} exists");
        return palette[name];
    }

    private static GradeRgb ParseRgb(Match m)
    {
        return new GradeRgb(float.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture),
            float.Parse(m.Groups[2].Value, CultureInfo.InvariantCulture),
            float.Parse(m.Groups[3].Value, CultureInfo.InvariantCulture));
    }

    private static float ParseAlpha(Match m)
    {
        return float.Parse(m.Groups[4].Value, CultureInfo.InvariantCulture);
    }

    /// <summary>Reads every `public static readonly Color Name = Hex("#RRGGBB");` in MosseloraTheme.cs.</summary>
    private static Dictionary<string, GradeRgb> ParsePalette(string source)
    {
        var palette = new Dictionary<string, GradeRgb>();
        foreach (Match m in Regex.Matches(source, @"public static readonly Color (\w+) = Hex\(""#([0-9A-Fa-f]{6})""\)"))
        {
            string hex = m.Groups[2].Value;
            palette[m.Groups[1].Value] = new GradeRgb(
                Convert.ToInt32(hex.Substring(0, 2), 16) / 255f,
                Convert.ToInt32(hex.Substring(2, 2), 16) / 255f,
                Convert.ToInt32(hex.Substring(4, 2), 16) / 255f);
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
        throw new Exception("NightSignTests could not locate " + relativeFolder + " from the working or binary directory.");
    }
}
