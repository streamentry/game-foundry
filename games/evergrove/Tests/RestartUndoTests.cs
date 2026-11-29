using System;
using System.Collections.Generic;
using System.Text.Json;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-2001, idea 5: a restart is one more undoable step. Restart keeps the undo
/// history, puts the board before it back on the stack, takes no step on a board already at its
/// Initial, ends any redo on a new move, and survives a save (which keeps the newest UndoLimit boards).
/// </summary>
internal static class RestartUndoTests
{
    private const int Moves = 15;
    private static int assertions;
    private static readonly JsonSerializerOptions Options = new JsonSerializerOptions { IncludeFields = true };

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("RestartUndoTests failed: " + message);
    }

    private static string Key(int[] values)
    {
        return string.Join(",", values);
    }

    private static List<int> Movable(Puzzle board)
    {
        var tiles = new List<int>();
        for (int i = 0; i < board.CellCount; i++)
            if (!board.IsAnchored(i)) tiles.Add(i);
        return tiles;
    }

    /// <summary>Solves the live board by rotating each movable tile to its answer.</summary>
    private static void Solve(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int tile = 0; tile < board.CellCount; tile++)
            for (int attempt = 0; attempt < 4 && world.Rotations[tile] != board.Solution[tile]; attempt++)
                Expect(world.Rotate(tile), "solver rotates a movable tile");
        Expect(world.Solved, "board solved by reference orientations");
    }

    /// <summary>A world at the given round: each earlier board is solved and the choice opens the next.</summary>
    private static WorldModel AtRound(int round, VillageChoice choice)
    {
        WorldModel world = WorldModel.New();
        for (int r = 0; r < round; r++)
        {
            Solve(world);
            Expect(world.Choose(choice), "choice opens the next board");
        }
        Expect(world.Round == round && !world.CanUndo, "fixture board reached with no undo steps");
        return world;
    }

    /// <summary>Rotates the first `count` movable tiles (cycling) and returns the board after each move.</summary>
    private static List<int[]> Rotate(WorldModel world, int count)
    {
        var states = new List<int[]> { world.Rotations };
        List<int> tiles = Movable(world.CurrentPuzzle);
        for (int step = 0; step < count; step++)
        {
            Expect(world.Rotate(tiles[step % tiles.Count]), "movable tile rotates");
            states.Add(world.Rotations);
        }
        return states;
    }

    private static void FreshBoardRestart(Func<WorldModel> make, string label)
    {
        WorldModel world = make();
        int[] initial = world.CurrentPuzzle.Initial;
        string historyBefore = Key(world.Export().history);
        Expect(Key(world.Rotations) == Key(initial), label + ": a fresh board starts on its Initial");

        Expect(world.Restart(), label + ": restart on a fresh board succeeds");
        Expect(Key(world.Rotations) == Key(initial), label + ": restart returns the Initial board");
        Expect(!world.CanUndo && world.UndoDepth == 0, label + ": restart of a fresh board takes no undo step");
        Expect(Key(world.Export().history) == historyBefore, label + ": the undo history is unchanged");
        Expect(!world.CanRedo, label + ": no redo after a restart of a fresh board");
    }

    private static void RestartAfterMovesIsUndoable(Func<WorldModel> make, string label)
    {
        WorldModel world = make();
        int[] initial = world.CurrentPuzzle.Initial;
        List<int[]> states = Rotate(world, 3);
        int[] board = world.Rotations; // B: the board after three moves
        Expect(world.UndoDepth == 3, label + ": three moves make three undo steps");

        Expect(world.Restart(), label + ": restart after moves succeeds");
        Expect(Key(world.Rotations) == Key(initial), label + ": restart returns the Initial board");
        Expect(world.CanUndo && world.UndoDepth == 4, label + ": the restart is a fourth undo step");

        Expect(world.Undo() && Key(world.Rotations) == Key(board), label + ": undo of the restart gives B");
        Expect(world.UndoDepth == 3, label + ": one undo step left after taking back the restart");
        Expect(world.Undo() && Key(world.Rotations) == Key(states[2]),
            label + ": undo again gives the board after two moves (earlier history survived)");
        Expect(world.UndoDepth == 2, label + ": two undo steps left");

        Expect(world.Redo() && Key(world.Rotations) == Key(board), label + ": redo gives B back");
        Expect(world.Redo() && Key(world.Rotations) == Key(initial), label + ": redo again gives the Initial board");
        Expect(!world.CanRedo, label + ": nothing left to redo");
    }

    private static void NewMoveAfterRestartClearsRedo(Func<WorldModel> make, string label)
    {
        WorldModel world = make();
        Rotate(world, 2);
        Expect(world.Restart(), label + ": restart succeeds");
        Expect(world.Undo(), label + ": undo takes back the restart");
        Expect(world.CanRedo, label + ": the restart can be redone before a new move");

        List<int> tiles = Movable(world.CurrentPuzzle);
        Expect(world.Rotate(tiles[0]), label + ": a new move after the undo succeeds");
        Expect(!world.CanRedo && world.RedoDepth == 0 && !world.Redo(), label + ": a new move ends redo");
    }

    private static void SaveKeepsNewestBoardsAfterRestart(Func<WorldModel> make, string label)
    {
        WorldModel world = make();
        int[] initial = world.CurrentPuzzle.Initial;
        List<int[]> states = Rotate(world, Moves);
        int[] board = world.Rotations; // B: the board before the restart
        Expect(world.UndoDepth == Moves, label + ": every move is an undo step in the session");

        Expect(world.Restart() && Key(world.Rotations) == Key(initial), label + ": restart returns the Initial board");
        Expect(world.UndoDepth == Moves + 1, label + ": the restart is one more step in the session");

        WorldSnapshot saved = world.Export();
        Expect(saved.history.Length == WorldModel.UndoLimit * world.CurrentPuzzle.CellCount,
            label + ": a save keeps the newest UndoLimit boards");
        string json = JsonSerializer.Serialize(saved, Options);
        WorldSnapshot parsed = JsonSerializer.Deserialize<WorldSnapshot>(json, Options);

        WorldModel restored;
        Expect(WorldModel.TryRestore(parsed, out restored), label + ": a world saved right after a restart restores");
        Expect(Key(restored.Rotations) == Key(initial), label + ": the restored board is the Initial board");
        Expect(restored.CanUndo && restored.UndoDepth == WorldModel.UndoLimit,
            label + ": the restored world keeps UndoLimit undo steps");
        Expect(restored.Undo() && Key(restored.Rotations) == Key(board),
            label + ": undo after restore gives the pre-restart board B");

        int undone = 1;
        while (restored.CanUndo)
        {
            Expect(restored.Undo(), label + ": undo succeeds while steps remain");
            undone++;
        }
        Expect(undone == WorldModel.UndoLimit, label + ": exactly UndoLimit boards were saved");
        // The ten saved boards are states[6..15]; undoing all ten ends on states[6], the oldest kept board.
        Expect(Key(restored.Rotations) == Key(states[Moves - WorldModel.UndoLimit + 1]),
            label + ": the saved history reaches back exactly UndoLimit boards");
    }

    private static void SolvedBoardRestartIsUndoable(Func<WorldModel> make, string label)
    {
        WorldModel world = make();
        int[] initial = world.CurrentPuzzle.Initial;
        Solve(world);
        int[] solved = world.Rotations;

        Expect(world.Restart(), label + ": restart on a solved board succeeds");
        Expect(Key(world.Rotations) == Key(initial) && !world.Solved, label + ": restart clears the solved state");
        Expect(world.Undo() && Key(world.Rotations) == Key(solved) && world.Solved,
            label + ": undo of a restart from a solved board gives the solved board back");
    }

    private static void RestartRefusedWhenCompleted()
    {
        WorldModel world = WorldModel.New();
        for (int guard = 0; !world.Completed && guard < 100; guard++)
        {
            Solve(world);
            Expect(world.Choose(VillageChoice.ShadeTree), "choice opens the next board");
        }
        Expect(world.Completed, "a run can be completed by solving and choosing");
        int depth = world.UndoDepth;
        Expect(!world.Restart() && world.UndoDepth == depth,
            "restart refuses a completed run and takes no step");
    }

    public static int Run()
    {
        // Chapter 0, a chapter 3 board reached through the Bridge choice, and a reactive variant
        // (chapter 1 after the ShadeTree choice, which opens variant 1).
        var fixtures = new List<KeyValuePair<string, Func<WorldModel>>> {
            new KeyValuePair<string, Func<WorldModel>>("chapter 0", () => AtRound(0, VillageChoice.ShadeTree)),
            new KeyValuePair<string, Func<WorldModel>>("chapter 3 bridge", () => AtRound(3, VillageChoice.Bridge)),
            new KeyValuePair<string, Func<WorldModel>>("reactive chapter 1", () => AtRound(1, VillageChoice.ShadeTree)),
        };
        foreach (KeyValuePair<string, Func<WorldModel>> fixture in fixtures)
        {
            string label = fixture.Key;
            Func<WorldModel> make = fixture.Value;
            FreshBoardRestart(make, label);
            RestartAfterMovesIsUndoable(make, label);
            NewMoveAfterRestartClearsRedo(make, label);
            SaveKeepsNewestBoardsAfterRestart(make, label);
            SolvedBoardRestartIsUndoable(make, label);
        }
        Expect(AtRound(1, VillageChoice.ShadeTree).BoardVariant != 0,
            "the reactive fixture really is a variant board");
        RestartRefusedWhenCompleted();
        return assertions;
    }
}
