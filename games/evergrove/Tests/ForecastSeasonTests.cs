using System;
using Evergrove.Core;

/// <summary>
/// Vision idea 2: Orin's rain forecast stays true when the season turns. The forecast line
/// promises only what holds if the season holds, and the count below shows the old, unhedged
/// line would have been false on some days. Pure, deterministic, no clock.
/// </summary>
internal static class ForecastSeasonTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ForecastSeason test failed: " + message);
    }

    private static readonly int[] Gardens = { 0, 1, 2, 7, 42 };
    private static readonly Season[] Seasons = { Season.Spring, Season.Summer, Season.Autumn, Season.Winter };

    public static int Run()
    {
        assertions = 0;
        string line = RiverWeather.ComingLine;

        // The new line, exactly, and its length.
        Expect(line == "Rain on the hills upstream today. If the season holds, it'll reach us by tomorrow.",
            "the new line's exact text");
        Expect(line.Length == 82, "the new line is 82 characters: " + line.Length);
        Expect(line.Length <= 90, "the new line fits the 90-character limit");
        Expect(!line.Contains("!"), "the new line has no exclamation mark");
        Expect(line.Contains("If the season holds"), "the new line hedges on the season");
        Expect(!line.Contains("It'll reach the garden by tomorrow."), "the new line drops the old promise");

        // Read-aloud rule: no sentence over 12 words.
        string[] sentences = line.Split(new[] { ". " }, StringSplitOptions.None);
        Expect(sentences.Length == 2, "the line has two sentences");
        foreach (string sentence in sentences)
            Expect(sentence.Split(' ').Length <= 12, "no sentence over 12 words: " + sentence);

        // Measure the hole: days when the old promise would have been false, because the season
        // turns before tomorrow and tomorrow is not rainy under the next season.
        var start = new DateTime(2026, 1, 1);
        const int dayCount = 1096; // 2026 to 2028, leap year included
        int oldLineFalse = 0, comingDays = 0, holding = 0;
        foreach (Season season in Seasons)
            foreach (int garden in Gardens)
                for (int d = 0; d < dayCount; d++)
                {
                    DateTime day = start.AddDays(d);
                    bool coming = RiverWeather.RainComing(day, garden, season);
                    bool holds = RiverWeather.HoldsAcrossTurn(day, garden, season);

                    // Holding across a turn implies the forecast is rainy at home tomorrow under both seasons.
                    if (holds)
                    {
                        Season next = (Season)(((int)season + 1) % 4);
                        Expect(RiverWeather.Tomorrow(day, garden, season) == Weather.Rainy,
                            "a holding forecast is rainy tomorrow: " + day);
                        Expect(DayWeather.For(day.AddDays(1), next, garden) == Weather.Rainy,
                            "a holding forecast is rainy under the next season: " + day);
                        holding++;
                    }

                    // Deterministic: the same inputs give the same answer later in the day.
                    Expect(holds == RiverWeather.HoldsAcrossTurn(day.AddHours(13), garden, season),
                        "the same hold result all day: " + day);

                    if (coming)
                    {
                        comingDays++;
                        if (!holds) oldLineFalse++;
                    }
                }

        Expect(comingDays > 0, "rain is coming on some days: " + comingDays);
        Expect(holding <= comingDays, "holding days are a subset of coming days");
        Expect(oldLineFalse > 0,
            "the old line would be false in at least one case (the hole): " + oldLineFalse + " of " + comingDays);

        return assertions;
    }
}
