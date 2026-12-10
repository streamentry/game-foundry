using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261211-0101, ideas 4 and 5: the still weather wash and the spoken weather line.
/// The wash must keep Ink-on-Paper at 4.5:1 or better under every colour-vision simulation, and must
/// not flatten the page (it keeps at least 80% of the plain Ink-on-Paper contrast). Spoken lines must be short, plain and free of pressure words.
/// </summary>
internal static class WeatherLookTests
{
    private const string PaperHex = "#F9F2E3";
    private const string InkHex = "#183E34";

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("WeatherLookTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        ColourVision.Vision[] visions =
        {
            ColourVision.Vision.Normal,
            ColourVision.Vision.Protanopia,
            ColourVision.Vision.Deuteranopia,
            ColourVision.Vision.Tritanopia,
        };

        double[] paper = Hex(PaperHex);
        double[] ink = Hex(InkHex);

        CheckThemeHexes();
        CheckWashes(visions, paper, ink);
        CheckSpoken();

        return assertions;
    }

    private static void CheckWashes(ColourVision.Vision[] visions, double[] paper, double[] ink)
    {
        Weather[] all = (Weather[])Enum.GetValues(typeof(Weather));
        double worst = double.MaxValue;
        string worstPair = "";

        foreach (Weather weather in all)
        {
            float r, g, b, a;
            bool hasWash = WeatherLook.StillWash(weather, out r, out g, out b, out a);

            Expect(a <= WeatherLook.MaxWashAlpha, weather + " wash alpha " + a.ToString(CultureInfo.InvariantCulture) + " exceeds MaxWashAlpha");

            if (weather == Weather.Fair || weather == Weather.Windy)
            {
                Expect(!hasWash, weather + " must have no still wash");
                Expect(r == 0f && g == 0f && b == 0f && a == 0f, weather + " no-wash output must be all zeros");
                continue;
            }

            Expect(hasWash, weather + " must have a still wash");
            Expect(a > 0f, weather + " wash alpha must be above zero");

            double[] wash = { r, g, b };
            double alpha = a;
            double[] paperWashed = Composite(paper, wash, alpha);
            double[] inkWashed = Composite(ink, wash, alpha);

            foreach (ColourVision.Vision v in visions)
            {
                double washedRatio = ColourVision.ContrastUnder(v, inkWashed, paperWashed);
                double plainRatio = ColourVision.ContrastUnder(v, ink, paper);
                string pair = "Ink on Paper with " + weather + " wash under " + v;

                if (washedRatio < worst)
                {
                    worst = washedRatio;
                    worstPair = pair;
                }

                Expect(washedRatio >= 4.5, pair + ": " + washedRatio.ToString("0.00", CultureInfo.InvariantCulture) + ":1");
                Expect(washedRatio >= 0.80 * plainRatio, // keeps at least 80% of the plain page contrast
                    "wash flattens the page under " + weather + " " + v + ": plain " +
                    plainRatio.ToString("0.00", CultureInfo.InvariantCulture) + ", washed " +
                    washedRatio.ToString("0.00", CultureInfo.InvariantCulture));
            }
        }

        Console.WriteLine("WeatherLookTests worst washed: " + worstPair + " " +
            worst.ToString("0.00", CultureInfo.InvariantCulture) + ":1");
    }

    private static void CheckSpoken()
    {
        string[] banned = { "now", "hurry", "don't miss", "today only", "come back" };
        Weather[] all = (Weather[])Enum.GetValues(typeof(Weather));

        foreach (Weather weather in all)
            foreach (bool rainbow in new[] { false, true })
            {
                string line = WeatherLook.Spoken(weather, rainbow);
                string again = WeatherLook.Spoken(weather, rainbow);
                Expect(line == again, "Spoken must be deterministic for " + weather + " rainbow=" + rainbow);

                if (line.Length == 0) continue;

                string[] words = line.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                Expect(words.Length <= 6, "Spoken has more than 6 words: " + line);
                Expect(line.EndsWith(".", StringComparison.Ordinal), "Spoken must end with a full stop: " + line);
                Expect(char.IsUpper(line[0]), "Spoken must start with an uppercase letter: " + line);

                string lower = line.ToLowerInvariant();
                foreach (string phrase in banned)
                    Expect(!ContainsWord(lower, phrase), "Spoken contains banned phrase '" + phrase + "': " + line);
            }

        Expect(WeatherLook.Spoken(Weather.Fair, false) == "", "Fair without rainbow must be empty");
        Expect(WeatherLook.Spoken(Weather.Rainy, true) == "Rain today.", "Rainy ignores the rainbow flag");
        Expect(WeatherLook.Spoken(Weather.Fair, true) == "A rainbow over the garden.", "Fair with rainbow line");
        Expect(WeatherLook.Spoken(Weather.Snowy, false) == "Snow today.", "Snowy line");
        Expect(WeatherLook.Spoken(Weather.Windy, false) == "A windy day.", "Windy line");
        Expect(WeatherLook.Spoken(Weather.Hot, false) == "A hot day.", "Hot line");
    }

    private static bool ContainsWord(string lowerLine, string phrase)
    {
        return Regex.IsMatch(lowerLine, @"(^|[^a-z])" + Regex.Escape(phrase) + @"($|[^a-z])");
    }

    private static double[] Composite(double[] baseColour, double[] wash, double alpha)
    {
        return new double[]
        {
            baseColour[0] * (1 - alpha) + wash[0] * alpha,
            baseColour[1] * (1 - alpha) + wash[1] * alpha,
            baseColour[2] * (1 - alpha) + wash[2] * alpha,
        };
    }

    private static void CheckThemeHexes()
    {
        string source = File.ReadAllText(ThemePath());
        Expect(source.Contains("Color Paper = Hex(\"" + PaperHex + "\")"), "Paper is still " + PaperHex + " in MosseloraTheme.cs");
        Expect(source.Contains("Color Ink = Hex(\"" + InkHex + "\")"), "Ink is still " + InkHex + " in MosseloraTheme.cs");
    }

    private static double[] Hex(string hex)
    {
        string h = hex.TrimStart('#');
        return new double[]
        {
            int.Parse(h.Substring(0, 2), NumberStyles.HexNumber) / 255.0,
            int.Parse(h.Substring(2, 2), NumberStyles.HexNumber) / 255.0,
            int.Parse(h.Substring(4, 2), NumberStyles.HexNumber) / 255.0,
        };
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
        throw new Exception("WeatherLookTests could not locate MosseloraTheme.cs.");
    }
}
