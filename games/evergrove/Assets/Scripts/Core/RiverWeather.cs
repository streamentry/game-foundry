using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Checklist 48: weather moves down the river. Rain upstream today reaches the garden
    /// tomorrow, and a neighbour says so. The rule holds both ways: upstream is rainy today
    /// exactly when home is rainy tomorrow. It is built on <see cref="DayWeather"/> without
    /// changing it, so every existing day keeps its weather. The forecast is true by
    /// construction: upstream today is read off tomorrow's own weather. Cosmetic, like all
    /// weather (I353): it never changes a puzzle, a reward or progress.
    /// </summary>
    public static class RiverWeather
    {
        // A separate stream of sky for the valley above, so dry upstream days still vary.
        private const int UpstreamSalt = 7919;

        /// <summary>
        /// What Orin says on the day before the rain reaches home. Orin notices what is built,
        /// and the bridge and gutters are what the river's rain touches first. The season can
        /// turn before tomorrow, so the line promises only "if the season holds".
        /// </summary>
        public const string ComingLine = "Rain on the hills upstream today. If the season holds, it'll reach us by tomorrow.";

        /// <summary>Tomorrow's weather at home: the day the river's weather arrives.</summary>
        public static Weather Tomorrow(DateTime day, int garden, Season season)
        {
            return DayWeather.For(day.Date.AddDays(1), season, garden);
        }

        /// <summary>
        /// Today's weather upstream. Rain upstream today is rain at home tomorrow. Otherwise the
        /// valley has its own sky, which is never rain, so the rule holds in both directions.
        /// </summary>
        public static Weather Upstream(DateTime day, int garden, Season season)
        {
            if (Tomorrow(day, garden, season) == Weather.Rainy) return Weather.Rainy;
            Weather above = DayWeather.For(day.Date, season, garden + UpstreamSalt);
            return above == Weather.Rainy ? Weather.Fair : above;
        }

        /// <summary>True on the day before rain reaches home: the neighbour says it is coming.</summary>
        public static bool RainComing(DateTime day, int garden, Season season)
        {
            return Tomorrow(day, garden, season) == Weather.Rainy;
        }

        /// <summary>
        /// True when the coming rain would still be true after one season turn: tomorrow is rainy
        /// under <paramref name="season"/> and under the season that follows it. Used by tests to
        /// measure how often a single turn would break the old, unhedged promise.
        /// </summary>
        public static bool HoldsAcrossTurn(DateTime day, int garden, Season season)
        {
            Season next = (Season)(((int)season + 1) % 4);
            return RainComing(day, garden, season)
                && DayWeather.For(day.Date.AddDays(1), next, garden) == Weather.Rainy;
        }
    }
}
