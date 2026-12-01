using System;
using System.Globalization;

namespace Evergrove.Core
{
    /// <summary>
    /// v1 #35: a weekly deeper board. Each ISO week a garden offers one harder board per
    /// favourite kind, dealt from the garden, the kind and the week. There is no timer and no
    /// penalty: skipping costs nothing and nothing expires. The week's board is simply replaced
    /// by next week's. Pure rules; the UI hook comes later.
    /// </summary>
    public static class WeeklyBoard
    {
        /// <summary>Every weekly board is dealt at the deepest tier.</summary>
        public const int Tier = TreePuzzles.Tiers - 1;

        // A salt that keeps weekly seeds apart from ReplayBoards' linear replay seeds.
        private const uint Salt = 0x7F4A7C15u;

        /// <summary>A stable week key for an ISO year and ISO week: year * 100 + week.</summary>
        public static int Week(int year, int isoWeek)
        {
            if (isoWeek < 1 || isoWeek > 53) throw new ArgumentOutOfRangeException(nameof(isoWeek));
            return year * 100 + isoWeek;
        }

        /// <summary>
        /// The week key of a date given as yyyymmdd, using the ISO 8601 week-numbering year
        /// (so 2026-12-31 is 2026 week 53 and 2027-01-04 is 2027 week 1).
        /// </summary>
        public static int IsoWeekOf(int yyyymmdd)
        {
            var date = new DateTime(yyyymmdd / 10000, yyyymmdd / 100 % 100, yyyymmdd % 100);
            return Week(ISOWeek.GetYear(date), ISOWeek.GetWeekOfYear(date));
        }

        /// <summary>
        /// The seed for a garden's weekly board of a kind in a week. Well mixed, so adjacent weeks
        /// and neighbouring gardens deal unrelated boards, and salted so it never repeats a
        /// ReplayBoards seed for the same garden.
        /// </summary>
        public static int SeedFor(int garden, PuzzleKind kind, int weekKey)
        {
            unchecked
            {
                uint h = Mix(Salt ^ (uint)garden);
                h = Mix(h ^ ((uint)kind + 1u) * 0x9E3779B1u);
                h = Mix(h ^ (uint)weekKey * 0x85EBCA6Bu);
                return (int)h;
            }
        }

        /// <summary>
        /// Whether a kind offers a weekly board. True only where the generator proves the
        /// top-tier board has exactly one solution (test: WeeklyBoardTests).
        /// Included: Water (TreePuzzles checks PipeRules.CountSolutions), Sudoku (givens counted
        /// unique), Plots (field counted unique), StreamPath (meadow counted unique, within budget),
        /// Sums (the generator's deduction settles every cell, which implies one solution),
        /// Doorstep (one given per symmetry class fixes every answer).
        /// Excluded, and why: Pairs (a shuffled memory match, nothing to deduce); Mosaic (a shuffle
        /// with a fixed target, no uniqueness check); Mahjong (many valid removal orders, no unique
        /// solution); Nonogram (picture library, clues not checked for uniqueness); Sowing (a deal
        /// fixed by the seed count alone, no uniqueness check, only seven boards per tier);
        /// Pieces (a tiling grown from pieces, tilings never counted).
        /// </summary>
        public static bool HasWeekly(PuzzleKind kind)
        {
            switch (kind)
            {
                case PuzzleKind.Water:
                case PuzzleKind.Sudoku:
                case PuzzleKind.Sums:
                case PuzzleKind.Plots:
                case PuzzleKind.StreamPath:
                case PuzzleKind.Doorstep:
                    return true;
                default:
                    return false;
            }
        }

        /// <summary>
        /// Vision run 20261201-0801, idea 1: the board a garden is dealt for a kind in a week, at the
        /// deepest level. Sudoku, Sums and Doorstep search from SeedFor for the first board that measures
        /// the deepest leaves; the other kinds keep SeedFor and the weekly tier (DifficultyChoice.DealAt).
        /// </summary>
        public static DifficultyChoice.Deal Deal(int garden, PuzzleKind kind, int weekKey)
        {
            return DifficultyChoice.DealAt(kind, SeedFor(garden, kind, weekKey), DifficultyChoice.Levels);
        }

        /// <summary>
        /// Vision run 20261201-0801, idea 2: the sheet's menu label. It says "deepest", the level the
        /// board is dealt at, and never "deeper".
        /// </summary>
        public const string MenuLabel = "This week's deepest boards";

        /// <summary>Vision run 20261201-0801, idea 2: the weekly sheet's title.</summary>
        public const string SheetTitle = "Deepest boards";

        /// <summary>Vision run 20261201-0801, idea 2: the weekly sheet's header.</summary>
        public const string SheetHeader = "One board a week for each kind, at the deepest level. No timer, and it pays nothing.";

        /// <summary>Vision run 20261201-0801, idea 2: the name of a weekly kind as players see it.</summary>
        public static string KindName(PuzzleKind kind)
        {
            switch (kind)
            {
                case PuzzleKind.Water: return "Water";
                case PuzzleKind.Sudoku: return "Sudoku";
                case PuzzleKind.Plots: return "Plots";
                case PuzzleKind.StreamPath: return "Stream";
                case PuzzleKind.Sums: return "Sums";
                case PuzzleKind.Doorstep: return "Doorstep";
                default: return kind.ToString();
            }
        }

        /// <summary>
        /// Vision run 20261201-0801, idea 2: a kind button's caption. It names the chosen level only when
        /// that level is the deepest, so the caption never claims more than the board gives.
        /// </summary>
        public static string KindCaption(PuzzleKind kind, int chosenLevel)
        {
            return chosenLevel == DifficultyChoice.Levels ? KindName(kind) + ", the level you chose" : KindName(kind);
        }

        /// <summary>Vision run 20261201-0801, idea 4: the open card's name, which names its kind.</summary>
        public static string CardName(PuzzleKind kind)
        {
            return "This week's " + KindName(kind) + " board";
        }

        /// <summary>
        /// Vision run 20261201-0801, idea 5: the long-press and screen-reader caption for a kind button.
        /// It adds "It is the level you chose." only when that level is the deepest.
        /// </summary>
        public static string SpokenCaption(PuzzleKind kind, int chosenLevel)
        {
            string spoken = KindName(kind) + " board at the deepest level. No timer.";
            return chosenLevel == DifficultyChoice.Levels ? spoken + " It is the level you chose." : spoken;
        }

        private static uint Mix(uint x)
        {
            unchecked
            {
                x ^= x >> 16;
                x *= 0x7FEB352Du;
                x ^= x >> 15;
                x *= 0x846CA68Bu;
                x ^= x >> 16;
                return x;
            }
        }
    }
}
