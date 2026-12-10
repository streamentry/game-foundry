namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261211-0101, ideas 4 and 5: the day's weather for players with gentle motion off
    /// (a still wash) and for screen readers (words). Cosmetic: never changes a puzzle, reward or progress.
    /// </summary>
    public static class WeatherLook
    {
        /// <summary>The strongest alpha any still wash may use over the page.</summary>
        public const float MaxWashAlpha = 0.08f;

        /// <summary>
        /// A flat, still colour wash for the day's weather. Returns false (all zeros) for fair days
        /// and windy days, because wind cannot be drawn still.
        /// </summary>
        public static bool StillWash(Weather weather, out float r, out float g, out float b, out float a)
        {
            switch (weather)
            {
                case Weather.Rainy:
                    r = 0.42f; g = 0.50f; b = 0.60f; a = 0.07f;
                    return true;
                case Weather.Snowy:
                    r = 0.92f; g = 0.95f; b = 1.00f; a = 0.06f;
                    return true;
                case Weather.Hot:
                    r = 0.98f; g = 0.80f; b = 0.45f; a = 0.06f;
                    return true;
                default:
                    r = 0f; g = 0f; b = 0f; a = 0f;
                    return false;
            }
        }

        /// <summary>
        /// The short sentence a screen reader speaks for the day's weather. The rainbow line is
        /// only meaningful on a fair day; other weather ignores the flag. Empty when there is nothing to say.
        /// </summary>
        public static string Spoken(Weather weather, bool rainbow)
        {
            switch (weather)
            {
                case Weather.Rainy: return "Rain today.";
                case Weather.Snowy: return "Snow today.";
                case Weather.Windy: return "A windy day.";
                case Weather.Hot: return "A hot day.";
                case Weather.Fair: return rainbow ? "A rainbow over the garden." : "";
                default: return "";
            }
        }
    }
}
