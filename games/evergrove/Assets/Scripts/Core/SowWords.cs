using System;

namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261204-0922, idea 5: every seed in a sowing bed is shown or said. These are the words a
    /// long-press caption (and a screen reader) gives for a seed bed and for the basket, so the count never
    /// depends on the painted dots alone. Plain English, at most two sentences, each at most six words, with
    /// numerals and "1 seed" singular. Pure: no UnityEngine.
    /// </summary>
    public static class SowWords
    {
        /// <summary>
        /// A seed bed at a distance from the basket. Empty: "Bed 3: empty." With seeds: "Bed 3: 2 seeds. Ready at 3."
        /// When ready (the bed is sown-ready and the board is not locked): "Bed 3: 3 seeds. Ready to sow."
        /// </summary>
        public static string Bed(int distance, int seeds, bool ready)
        {
            if (distance < 1) throw new ArgumentOutOfRangeException(nameof(distance));
            if (seeds < 0) throw new ArgumentOutOfRangeException(nameof(seeds));

            string head = "Bed " + distance + ": ";
            if (seeds == 0) return head + "empty.";

            string count = seeds + (seeds == 1 ? " seed." : " seeds.");
            return ready ? head + count + " Ready to sow." : head + count + " Ready at " + distance + ".";
        }

        /// <summary>The basket count: "Basket: 4 of 12 seeds home." Singular only when the total is one seed.</summary>
        public static string Basket(int home, int total)
        {
            if (total < 1) throw new ArgumentOutOfRangeException(nameof(total));
            if (home < 0 || home > total) throw new ArgumentOutOfRangeException(nameof(home));

            return "Basket: " + home + " of " + total + (total == 1 ? " seed" : " seeds") + " home.";
        }
    }
}
