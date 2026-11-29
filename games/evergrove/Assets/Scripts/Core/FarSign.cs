using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261129-2001, idea 4: the beyond-the-mist name is drawn inside the next stretch,
    /// which lies under the night layers (evening shade, snow veil, season grade, day light). At night
    /// the faint name falls to about 1.7:1, so it is not drawn when it cannot be read at 4.5:1; the
    /// drops still show progress. Rain/hot weather washes and the snowy-weather extra veil are not
    /// modelled. The literals match GardenMapView.ShowDrops and are checked by NightSignTests.
    /// </summary>
    public static class FarSign
    {
        public const double Required = 4.5;

        /// <summary>The beyond-the-mist name colour (its alpha is <see cref="TextAlpha"/>).</summary>
        public static readonly GradeRgb TextInk = new GradeRgb(0.30f, 0.34f, 0.32f);
        public const float TextAlpha = 0.90f;

        /// <summary>The evening shade colour; its alpha is the day's Dark.</summary>
        public static readonly GradeRgb Shade = new GradeRgb(0.02f, 0.03f, 0.08f);

        /// <summary>The snow veil colour; its alpha is SeasonLook.SnowLying.</summary>
        public static readonly GradeRgb Snow = new GradeRgb(0.97f, 0.98f, 1f);

        /// <summary>The house paper colour, #F9F2E3, the painting behind the mist.</summary>
        public static readonly GradeRgb Paper = new GradeRgb(0xF9 / 255f, 0xF2 / 255f, 0xE3 / 255f);

        /// <summary>
        /// WCAG contrast of the name as drawn under the night layers, against the same layers on the
        /// bare painting.
        /// </summary>
        public static double Contrast(float dark, GradeRgb tint, float tintAlpha, Season season)
        {
            GradeRgb textPainted = SeasonGrade.Over(TextInk, TextAlpha, Paper);
            GradeRgb text = Layers(textPainted, dark, tint, tintAlpha, season);
            GradeRgb ground = Layers(Paper, dark, tint, tintAlpha, season);
            return SeasonGrade.Contrast(text, ground);
        }

        /// <summary>True when the name can be drawn at 4.5:1 or better for this light and season.</summary>
        public static bool Readable(float dark, GradeRgb tint, float tintAlpha, Season season) =>
            Contrast(dark, tint, tintAlpha, season) >= Required;

        /// <summary>The night layers over a scene colour, in the order GardenMapView draws them.</summary>
        private static GradeRgb Layers(GradeRgb scene, float dark, GradeRgb tint, float tintAlpha, Season season)
        {
            GradeRgb c = scene;
            if (dark > 0.005f) c = SeasonGrade.Over(Shade, dark, c);
            float veil = SeasonLook.SnowLying(season);
            if (veil > 0f) c = SeasonGrade.Over(Snow, veil, c);
            c = SeasonGrade.Apply(c, season);
            if (tintAlpha > 0.005f) c = SeasonGrade.Over(tint, tintAlpha, c);
            return c;
        }
    }
}
