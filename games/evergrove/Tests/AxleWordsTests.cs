using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0001, idea 5: pins AxleWords.Caption, the words a long-press on an axle end shows.
/// Checks the twelve chapter boards, one hand-built 4x4 board with exact strings, and out-of-range input.
/// Not wired into play.
/// </summary>
internal static class AxleWordsTests
{
    private const int Length = 12;
    private const int SeedLimit = 240;
    private const int HandEdge = 4;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("AxleWordsTests failed: " + message);
    }

    // The caption that names the partner cell on a board of the given edge length.
    private static string Expected(int partner, int size)
    {
        return "Turns with the tile in row " + (partner / size + 1) + ", column " + (partner % size + 1) + ".";
    }

    public static int Run()
    {
        assertions = 0;
        int[] seeds = LinkedForkChapter.DrawByLevel(Length, SeedLimit);
        Expect(seeds.Length == Length, "chapter draws twelve seeds");
        LinkedForkBoard first = null;
        foreach (int seed in seeds)
        {
            LinkedForkBoard board = LinkedForks.Generate(seed);
            Expect(board != null, "chapter seed generates a board");
            CheckChapterBoard(board);
            first ??= board;
        }
        CheckHandBuilt();
        CheckOutOfRange(first);
        Console.WriteLine("AxleWordsTests: " + assertions + " assertions");
        return assertions;
    }

    // Each axle end names the other end; the two captions differ; every other cell is empty.
    private static void CheckChapterBoard(LinkedForkBoard board)
    {
        int size = board.Board.Size;
        int cells = board.Board.CellCount;

        string captionA = AxleWords.Caption(board, board.A);
        string captionB = AxleWords.Caption(board, board.B);
        Expect(captionA == Expected(board.B, size), "axle A names the row and column of B");
        Expect(captionB == Expected(board.A, size), "axle B names the row and column of A");
        Expect(captionA != captionB, "the two axle ends give different captions");

        for (int cell = 0; cell < cells; cell++)
        {
            if (cell == board.A || cell == board.B) continue;
            Expect(AxleWords.Caption(board, cell) == "", "a cell that is not an axle end gives an empty caption");
        }
    }

    // A 4x4 board with the axle ends at cells 0 (row 1, column 1) and 6 (row 2, column 3).
    private static void CheckHandBuilt()
    {
        int[] masks = new int[HandEdge * HandEdge];
        for (int i = 0; i < masks.Length; i++) masks[i] = 1;
        var board = new LinkedForkBoard(new ForkBoard(masks, masks), 0, 6);

        Expect(AxleWords.Caption(board, 0) == "Turns with the tile in row 2, column 3.",
            "hand-built axle A names B at row 2, column 3");
        Expect(AxleWords.Caption(board, 6) == "Turns with the tile in row 1, column 1.",
            "hand-built axle B names A at row 1, column 1");
        Expect(AxleWords.Caption(board, 1) == "", "hand-built non-axle cell gives an empty caption");
    }

    // Null boards, out-of-range cells and extreme values return an empty caption and never throw.
    private static void CheckOutOfRange(LinkedForkBoard chapter)
    {
        Expect(AxleWords.Caption(null, 0) == "", "null board gives an empty caption");
        Expect(AxleWords.Caption(null, -1) == "", "null board with a negative cell gives an empty caption");

        int[] boardCells = { -1, chapter.Board.CellCount, int.MinValue, int.MaxValue };
        foreach (int cell in boardCells)
        {
            Expect(AxleWords.Caption(chapter, cell) == "", "out-of-range cell gives an empty caption");
        }

        int[] masks = new int[HandEdge * HandEdge];
        for (int i = 0; i < masks.Length; i++) masks[i] = 1;
        var hand = new LinkedForkBoard(new ForkBoard(masks, masks), 0, 6);
        Expect(AxleWords.Caption(hand, -1) == "", "hand-built negative cell gives an empty caption");
        Expect(AxleWords.Caption(hand, hand.Board.CellCount) == "", "hand-built cell equal to CellCount gives an empty caption");
        Expect(AxleWords.Caption(hand, int.MinValue) == "", "hand-built int.MinValue gives an empty caption");
        Expect(AxleWords.Caption(hand, int.MaxValue) == "", "hand-built int.MaxValue gives an empty caption");
    }
}
