using Evergrove.Core;
using UnityEngine;
using UnityEngine.UI;

namespace Evergrove.UnityClient
{
    /// <summary>
    /// Vision run 20261211-0101, ideas 4 and 5. Kept out of GardenMapView.cs, which holds a fixed line count.
    /// Idea 4: with gentle motion off the moving weather layer is not drawn, so a rainy, snowy or hot day
    /// gets a still, soft wash instead (WeatherLook.StillWash); fair and windy days get none.
    /// Idea 5: the day's weather (or a rainbow) as words a screen reader reads as static text, in a
    /// transparent node named "Weather words" (WeatherLook.Spoken). Both follow WeatherNow and RainbowNow,
    /// which are Fair and false when the day light is off, so words and picture always agree.
    /// </summary>
    internal sealed partial class GardenMapView
    {
        /// <summary>The still wash (motion off only); nothing on fair and windy days or with motion on.</summary>
        private static void StillWeather(Transform host)
        {
            if (FirefliesMove || !WeatherLook.StillWash(WeatherNow, out float r, out float g, out float b, out float a)) return;
            var wash = new GameObject("Weather still " + WeatherNow, typeof(RectTransform));
            wash.transform.SetParent(host, false);
            var rect = (RectTransform)wash.transform;
            rect.anchorMin = Vector2.zero;
            rect.anchorMax = Vector2.one;
            rect.offsetMin = rect.offsetMax = Vector2.zero;
            var image = wash.AddComponent<Image>();
            image.color = new Color(r, g, b, a);
            image.raycastTarget = false;
        }

        /// <summary>The day's weather in words for a screen reader; not drawn, not tapped.</summary>
        private static void SpeakWeather(Transform host)
        {
            string words = WeatherLook.Spoken(WeatherNow, RainbowNow);
            if (string.IsNullOrEmpty(words)) return;
            var node = new GameObject("Weather words", typeof(RectTransform));
            node.transform.SetParent(host, false);
            var rect = (RectTransform)node.transform;
            rect.anchorMin = new Vector2(0f, 1f);
            rect.anchorMax = Vector2.one;
            rect.pivot = new Vector2(0.5f, 1f);
            rect.sizeDelta = new Vector2(0f, 48f);
            var text = node.AddComponent<Text>();
            text.font = LongPressCaption.DefaultFont;
            text.text = words;
            text.color = new Color(0f, 0f, 0f, 0f);
            text.raycastTarget = false;
        }
    }
}
