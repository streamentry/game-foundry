using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-1601, idea 3: a hint already started keeps its tile. A saved step-1 or
/// step-2 hint that names a tile other than the planner's current choice must restore that exact
/// tile, advance without rotating at step 1 to 2, and correct only that tile at step 3.
/// </summary>
internal static class HintCarryTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("HintCarryTests failed: " + message);
    }

    private static string Key(int[] values)
    {
        return string.Join(",", values);
    }

    // Finds a wrong, movable tile that the planner would not pick for the opening board.
    private static int OtherWrongTile(Puzzle puzzle, int[] rotations, int planned)
    {
        for (int i = 0; i < puzzle.CellCount; i++)
        {
            if (i == planned || puzzle.IsAnchored(i) || rotations[i] == puzzle.Solution[i]) continue;
            return i;
        }
        return -1;
    }

    public static int Run()
    {
        // Path A: the player asked for the row hint, then the saved tile is switched to another tile.
        WorldModel world = WorldModel.New();
        Puzzle puzzle = world.CurrentPuzzle;
        int[] opening = world.Rotations;
        int planned = HintPlanner.SelectTarget(puzzle, opening);
        Expect(planned >= 0, "opening board has a planned hint target");
        int other = OtherWrongTile(puzzle, opening, planned);
        Expect(other >= 0, "opening board has a second wrong movable tile");

        Expect(world.AdvanceGentleHint() == 1 && world.HintTile == planned,
            "first request notices the planner's row");
        WorldSnapshot snap = world.Export();
        snap.hintTile = other;
        WorldModel loaded;
        Expect(WorldModel.TryRestore(snap, out loaded) && loaded.HintStep == 1 &&
               loaded.HintTile == other, "saved step-1 hint restores the carried tile");
        Expect(loaded.AdvanceGentleHint() == 2 && loaded.HintStep == 2 && loaded.HintTile == other,
            "step 2 keeps the carried tile");
        Expect(Key(loaded.Rotations) == Key(opening), "step 2 does not rotate anything");
        Expect(loaded.AdvanceGentleHint() == 3, "step 3 applies the carried hint");
        int[] after = loaded.Rotations;
        Expect(after[other] == loaded.CurrentPuzzle.Solution[other],
            "step 3 corrects exactly the carried tile");
        bool othersUnchanged = true;
        for (int i = 0; i < after.Length; i++)
        {
            if (i != other && after[i] != opening[i]) othersUnchanged = false;
        }
        Expect(othersUnchanged, "step 3 leaves every other tile's rotation unchanged");
        Expect(loaded.HintStep == 0 && loaded.HintTile == -1 && loaded.HintsUsed == 1,
            "step 3 clears the carried hint and counts one help");

        // Path B: a saved step-2 hint is restored directly and applied on the next request.
        WorldModel focus = WorldModel.New();
        WorldSnapshot focusSnap = focus.Export();
        focusSnap.hintStep = 2;
        focusSnap.hintTile = other;
        WorldModel restored;
        Expect(WorldModel.TryRestore(focusSnap, out restored) && restored.HintStep == 2 &&
               restored.HintTile == other, "saved step-2 hint restores the carried tile");
        Expect(restored.AdvanceGentleHint() == 3, "step 2 request applies the carried hint");
        int[] focusAfter = restored.Rotations;
        Expect(focusAfter[other] == restored.CurrentPuzzle.Solution[other],
            "step-2 carry corrects exactly the carried tile");
        bool focusOthersUnchanged = true;
        for (int i = 0; i < focusAfter.Length; i++)
        {
            if (i != other && focusAfter[i] != opening[i]) focusOthersUnchanged = false;
        }
        Expect(focusOthersUnchanged, "step-2 carry leaves every other tile unchanged");
        return assertions;
    }
}
