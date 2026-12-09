using System;
using System.Collections.Generic;
using System.Text;

namespace Evergrove.Core
{
    /// <summary>
    /// Which garden items a player has ever grown or built, across all gardens
    /// (E2, I174). Stored as a short text of art keys ("build-03,tree-07") so it
    /// survives starting a new garden. Pure, order-independent, tolerant of junk.
    /// Never a checklist with rewards: it only remembers what you made.
    /// </summary>
    public sealed class Almanac
    {
        private readonly HashSet<string> found = new HashSet<string>(StringComparer.Ordinal);

        public static Almanac Parse(string saved)
        {
            var almanac = new Almanac();
            if (string.IsNullOrEmpty(saved)) return almanac;
            foreach (string part in saved.Split(','))
            {
                string key = part.Trim();
                if (IsItemKey(key)) almanac.found.Add(key);
            }
            return almanac;
        }

        /// <summary>
        /// True only for keys the catalogue actually has (tree-00..49, flower-00..49, build-00..99).
        /// Vision run 20261205-0101 idea 3: the suffix must be exactly two ASCII digits, so "tree-+5",
        /// "tree- 5" and Arabic-Indic digits are rejected and the almanac counts only real finds.
        /// </summary>
        public static bool IsItemKey(string key)
        {
            if (string.IsNullOrEmpty(key)) return false;
            int dash = key.LastIndexOf('-');
            if (dash <= 0 || dash != key.Length - 3) return false;
            char tens = key[dash + 1];
            char ones = key[dash + 2];
            if (!IsAsciiDigit(tens) || !IsAsciiDigit(ones)) return false;
            int index = (tens - '0') * 10 + (ones - '0');
            string family = key.Substring(0, dash);
            VillageChoice kind;
            if (family == "tree") kind = VillageChoice.ShadeTree;
            else if (family == "flower") kind = VillageChoice.Flowers;
            else if (family == "build") kind = VillageChoice.Bridge;
            else return false;
            return index < GardenCatalog.CountOf(kind);
        }

        private static bool IsAsciiDigit(char c) { return c >= '0' && c <= '9'; }

        /// <summary>Adds an item; returns true when it is new to the almanac.</summary>
        public bool Add(GardenItem item)
        {
            return item != null && found.Add(item.Art);
        }

        public bool Has(GardenItem item) { return item != null && found.Contains(item.Art); }

        private static readonly string[] Keepers = { "Mira", "Orin", "Fen" };

        /// <summary>
        /// I304 (idea 33, after the museum where every exhibit tells you something): the line
        /// a found item's keeper says about it. Only true things: what you made, and, for a
        /// flower, the season it blooms in (I290).
        /// </summary>
        public static string KeeperLine(GardenItem item)
        {
            if (item == null) return "";
            string keeper = Keepers[(int)item.Family];
            string line = keeper + ": I remember " + item.Memory;
            if (item.Family == VillageChoice.Flowers)
                foreach (Season season in new[] { Season.Spring, Season.Summer, Season.Autumn, Season.Winter })
                    if (Array.IndexOf(GardenCatalog.FlowersOf(season), item.Index) >= 0)
                        return line + ". They bloom in " + season.ToString().ToLowerInvariant() + ".";
            return line + ".";
        }

        /// <summary>
        /// Vision run 20261128-1901, idea 5: the keeper's line, plus one true sentence when this
        /// garden's own choices made the item ("You chose it for this garden."). Vision run
        /// 20261128-2001, idea 5: when that choice's puzzle was also solved together, one more true
        /// sentence follows ("You solved its puzzle together."). It only ever adds true sentences,
        /// never a negative one: a nursery copy in the garden stays silent.
        /// Vision run 20261205-0101 idea 2: when a relative helped with this choice's puzzle, one more
        /// sentence follows, after the together sentence ("Nana helped with its puzzle."). No helped
        /// mark leaves the line byte for byte unchanged. Never mutates the world.
        /// </summary>
        public static string KeeperLine(GardenItem item, WorldModel world)
        {
            string line = KeeperLine(item);
            if (item == null || world == null) return line;
            int[] choices = world.Choices;
            int garden = world.Garden;
            for (int i = 0; i < choices.Length; i++)
            {
                GardenItem made = GardenCatalog.For(garden, Math.Min(i, GardenCatalog.ChaptersPerGarden - 1), (VillageChoice)choices[i]);
                if (made.Art == item.Art)
                {
                    string helper = world.HelpedBy(i);
                    return line + " You chose it for this garden." + ChosenWhen(world, i) +
                        (world.SolvedTogether(i) ? " You solved its puzzle together." : "") +
                        (string.IsNullOrEmpty(helper) ? "" : " " + helper + " helped with its puzzle.");
                }
            }
            return line;
        }

        /// <summary>
        /// Vision run 20261129-2001, idea 2: "You chose it in <season>, after stream <n>." for the
        /// choice at <paramref name="choiceIndex"/>. The season is the one the garden showed while
        /// the player was choosing: GardenSeason.For(world) just before that Choose, when Round is
        /// still the choice index, so the landscape phase of that chapter (no clock, no new saved
        /// field). The stream is the board just solved, numbered as the game shows it (Round + 1),
        /// so choice 0 is "stream 1". Returns "" for non-Living worlds and out-of-range indices.
        /// Never mutates the world.
        /// </summary>
        internal static string ChosenWhen(WorldModel world, int choiceIndex)
        {
            if (world == null || world.Mode != PlayMode.Living || choiceIndex < 0 || choiceIndex >= world.Choices.Length)
                return "";
            if (choiceIndex >= PuzzleCatalog.Count) return "";
            int stream = choiceIndex + 1;
            Season season = GardenSeason.ForStory(VillageScenePlan.LandscapePhaseOf(choiceIndex));
            return " You chose it in " + season.ToString().ToLowerInvariant() + ", after stream " + stream + ".";
        }

        /// <summary>
        /// Vision run 20261209-2031, idea 5: the text a screen reader speaks for one almanac cell.
        /// A found item says its name, with the first letter upper-cased. An unfound item never
        /// says its name (it is still a surprise): it says "Not found yet." followed by the hint
        /// <paramref name="where"/> ("In the nursery now"), which ends with a full stop once. An
        /// empty or missing hint leaves just "Not found yet.". Pure: no Unity types, no world state.
        /// </summary>
        public static string Spoken(GardenItem item, bool found, string where)
        {
            if (found)
            {
                string label = item == null || item.Name == null ? "" : item.Name;
                if (label.Length == 0) return "";
                return char.ToUpperInvariant(label[0]) + label.Substring(1);
            }
            if (string.IsNullOrWhiteSpace(where)) return "Not found yet.";
            string hint = where.TrimEnd();
            return "Not found yet. " + (hint.EndsWith(".", StringComparison.Ordinal) ? hint : hint + ".");
        }

        public int Count { get { return found.Count; } }

        public int CountOf(VillageChoice family)
        {
            int count = 0;
            int total = GardenCatalog.CountOf(family);
            for (int i = 0; i < total; i++) if (found.Contains(GardenCatalog.Get(family, i).Art)) count++;
            return count;
        }

        /// <summary>Stable text form: keys sorted, comma-separated.</summary>
        public string Serialize()
        {
            var keys = new List<string>(found);
            keys.Sort(StringComparer.Ordinal);
            var text = new StringBuilder();
            for (int i = 0; i < keys.Count; i++)
            {
                if (i > 0) text.Append(',');
                text.Append(keys[i]);
            }
            return text.ToString();
        }
    }
}
