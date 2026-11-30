using System;
using Evergrove.Core;

// Vision run 20261201-0401, idea 2: the long-press caption of each level button says the same word
// as the visible chooser label, and logic kinds keep their exact old text.
internal static class ChooserWordsTests
{
    private static int assertions;

    private static readonly PuzzleKind[] AllKinds = (PuzzleKind[])Enum.GetValues(typeof(PuzzleKind));

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ChooserWordsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        foreach (PuzzleKind kind in AllKinds)
            for (int level = 1; level <= DifficultyChoice.Levels; level++)
                foreach (bool chosen in new[] { true, false })
                    Caption(kind, level, chosen);
        LogicKindsKeepOldText();
        NoLeavesWordOutsideLeavesKinds();
        ClampsOutOfRangeLevels();
        return assertions;
    }

    private static void Caption(PuzzleKind kind, int level, bool chosen)
    {
        string caption = DifficultyChoice.ButtonCaption(kind, level, chosen);
        string label = DifficultyChoice.ChooserLabel(kind);
        string where = kind + " level " + level + " chosen " + chosen;
        Expect(caption.StartsWith(label + " ", StringComparison.Ordinal), "caption starts with the label: " + where);
        string suffix = chosen ? ". Chosen now." : ". Tap to choose it.";
        Expect(caption == label + " " + level + suffix, "caption text is exact: " + where);
        Expect(caption.EndsWith(suffix, StringComparison.Ordinal), "caption ends with the right suffix: " + where);
    }

    private static void LogicKindsKeepOldText()
    {
        foreach (PuzzleKind kind in AllKinds)
        {
            if (!DifficultyChoice.MeasuresLogic(kind)) continue;
            for (int level = 1; level <= DifficultyChoice.Levels; level++)
            {
                Expect(DifficultyChoice.ButtonCaption(kind, level, true) == "Leaves " + level + ". Chosen now.",
                    "logic kind keeps the chosen text: " + kind + " level " + level);
                Expect(DifficultyChoice.ButtonCaption(kind, level, false) == "Leaves " + level + ". Tap to choose it.",
                    "logic kind keeps the unchosen text: " + kind + " level " + level);
            }
        }
    }

    private static void NoLeavesWordOutsideLeavesKinds()
    {
        foreach (PuzzleKind kind in AllKinds)
        {
            if (DifficultyChoice.ChooserLabel(kind) == "Leaves") continue;
            for (int level = 1; level <= DifficultyChoice.Levels; level++)
                foreach (bool chosen in new[] { true, false })
                    Expect(!DifficultyChoice.ButtonCaption(kind, level, chosen).Contains("Leaves"),
                        "no caption says Leaves for " + kind + " level " + level);
        }
    }

    private static void ClampsOutOfRangeLevels()
    {
        foreach (PuzzleKind kind in AllKinds)
        {
            Expect(DifficultyChoice.ButtonCaption(kind, -4, true) == DifficultyChoice.ButtonCaption(kind, 1, true),
                "low level clamps to 1 for " + kind);
            Expect(DifficultyChoice.ButtonCaption(kind, 99, false) == DifficultyChoice.ButtonCaption(kind, DifficultyChoice.Levels, false),
                "high level clamps to the deepest for " + kind);
        }
    }
}
