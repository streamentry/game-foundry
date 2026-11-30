using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Idea 1 measurement gate: every base puzzle board opens with at least two legal first moves.
/// A legal first move is one tap (one clockwise step) on a rotatable, non-anchored tile of the
/// opening position, where the resulting rotations still pass PipeRules.ValidRotations.
/// Pure and deterministic: reads PuzzleCatalog and PipeRules only; copies arrays, mutates nothing.
/// </summary>
internal static class FirstMoveChoiceTests
{
    private static int assertions;

    private const int MinimumFirstMoves = 2;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("FirstMoveChoiceTests failed: " + message);
    }

    public static int Run()
    {
        var shortBoards = new List<string>();
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle board = PuzzleCatalog.Get(chapter);
            int moves = CountLegalFirstMoves(board);
            Expect(board.Initial.Length == board.CellCount, "opening position has the wrong length for board " + Id(chapter, board));
            if (moves < MinimumFirstMoves) shortBoards.Add(Id(chapter, board) + " has " + moves + " legal first move(s)");
        }
        Expect(shortBoards.Count == 0, "base boards with fewer than " + MinimumFirstMoves + " legal first moves: " + string.Join("; ", shortBoards));
        Expect(PuzzleCatalog.Count > 0, "no base boards were checked");
        return assertions;
    }

    private static string Id(int chapter, Puzzle board)
    {
        return "base-" + chapter.ToString("00") + " (" + board.Name + ")";
    }

    /// <summary>Counts single-tap moves from the opening position that keep the board valid.</summary>
    internal static int CountLegalFirstMoves(Puzzle board)
    {
        int legal = 0;
        for (int i = 0; i < board.CellCount; i++)
        {
            if (board.IsAnchored(i)) continue;
            int orientations = PipeRules.OrientationCount(board.Kinds[i]);
            if (orientations < 2) continue;

            int[] next = (int[])board.Initial.Clone();
            next[i] = next[i] % orientations + 1;
            if (next[i] != board.Initial[i] && PipeRules.ValidRotations(board, next)) legal++;
        }
        return legal;
    }
}
