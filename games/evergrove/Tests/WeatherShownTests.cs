using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// vision 20261211-0101 idea 2: the neighbours talk only about weather the garden shows. With the
/// light off the map draws no weather, so no rain forecast is given and the while-away sentence
/// names no weather. With the light on, nothing changes.
/// </summary>
internal static class WeatherShownTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("WeatherShownTests failed: " + message);
    }

    public static int Run()
    {
        RainForecastFollowsTheLight();
        WhileAwayNamesNoWeatherWithTheLightOff();
        SinceSentenceWithoutWeather();
        return assertions;
    }

    private static void RainForecastFollowsTheLight()
    {
        var start = new DateTime(2027, 1, 1);
        const int dayCount = 400;
        int comingWithLight = 0;
        for (int garden = 0; garden <= 3; garden++)
        {
            WorldModel world = LivingGarden(garden);
            Season season = GardenSeason.For(world);
            for (int d = 0; d < dayCount; d++)
            {
                DateTime today = start.AddDays(d);
                var dark = new CompanionContext(today, weather: Weather.Fair, lightOn: false);
                var lit = new CompanionContext(today, weather: Weather.Fair, lightOn: true);
                Expect(Find(CompanionFacts.For(world, dark), FactKind.RainComing, 1) == null,
                    "light off: no rain forecast on " + today.ToString("yyyy-MM-dd") + " garden " + garden);
                bool expected = RiverWeather.RainComing(today, garden, season);
                bool shown = Find(CompanionFacts.For(world, lit), FactKind.RainComing, 1) != null;
                Expect(shown == expected,
                    "light on: rain forecast exactly as before on " + today.ToString("yyyy-MM-dd") + " garden " + garden);
                if (expected) comingWithLight++;
            }
        }
        Expect(comingWithLight > 0, "some rain forecasts exercised with the light on (" + comingWithLight + ")");
    }

    private static void WhileAwayNamesNoWeatherWithTheLightOff()
    {
        var today = new DateTime(2027, 3, 15);
        for (int garden = 0; garden <= 3; garden++)
        {
            WorldModel world = LivingGarden(garden);
            Season season = GardenSeason.For(world);
            for (int gap = 2; gap <= 60; gap++)
            {
                DateTime last = today.AddDays(-gap);
                var dark = new CompanionContext(today, lastSeen: last, weather: Weather.Fair, lightOn: false);
                Fact away = Find(CompanionFacts.For(world, dark), FactKind.WeatherWhileAway, 0);
                Expect(away != null, "a while-away fact for a " + gap + "-day gap");
                string spoken = CompanionSpeech.Legacy(away, 0);
                Expect(spoken != null, "Mira speaks the while-away fact (" + gap + " days)");
                string lower = spoken.ToLowerInvariant();
                foreach (string word in new[] { "rain", "snow", "wind", "hot", "weather" })
                    Expect(!lower.Contains(word), "light off: no '" + word + "' in \"" + spoken + "\"");
                Expect(spoken.Contains("looked after itself"), "light off: the garden looked after itself: " + spoken);
                Expect(away.Key == "away:" + last.ToString("yyyyMMdd"), "light off: the fact keeps its key");
                Expect(away.IntSlot("days") == gap, "light off: the days are kept (" + gap + ")");
                Expect(away.Weight == CompanionFacts.RareWeight, "light off: the weight is kept");

                var lit = new CompanionContext(today, lastSeen: last, weather: Weather.Fair, lightOn: true);
                Fact shown = Find(CompanionFacts.For(world, lit), FactKind.WeatherWhileAway, 0);
                string expectedWeather = DayWeather.WhileAway(last, today, season, garden, out int litDays);
                Expect(shown != null && shown.Slot("weather") == expectedWeather,
                    "light on: the weather slot is unchanged for a " + gap + "-day gap");
                Expect(litDays == gap, "light on: days match the gap");
            }
        }
    }

    private static void SinceSentenceWithoutWeather()
    {
        Expect(DayWeather.SinceSentence("", 5) == "Since you were last here, the garden looked after itself.",
            "empty weather, short gap: " + DayWeather.SinceSentence("", 5));
        Expect(DayWeather.SinceSentence("", 31) == "A good while has passed. The garden looked after itself.",
            "empty weather, long gap: " + DayWeather.SinceSentence("", 31));
        Expect(DayWeather.SinceSentence(null, 3) == DayWeather.SinceSentence("", 3),
            "null weather reads as empty");
        Expect(DayWeather.SinceSentence("two rainy days", 5) ==
               "Since you were last here: two rainy days. The garden looked after itself.",
            "a named weather is unchanged");
    }

    private static Fact Find(IReadOnlyList<Fact> feed, FactKind kind, int keeper)
    {
        foreach (Fact f in feed)
            if (f.Kind == kind && f.Keeper == keeper) return f;
        return null;
    }

    private static void SolveBoard(WorldModel model)
    {
        Puzzle board = model.CurrentPuzzle;
        for (int index = 0; index < board.CellCount; index++)
        {
            for (int turns = 0; turns < 8 && model.Rotations[index] != board.Solution[index]; turns++)
                model.Rotate(index);
        }
        Expect(model.Solved, "board solved by rotation");
    }

    private static WorldModel LivingGarden(int garden)
    {
        WorldModel world = WorldModel.New(PlayMode.Living, garden);
        SolveBoard(world);
        Expect(world.Choose(VillageChoice.Flowers), "first village choice recorded");
        return world;
    }
}
