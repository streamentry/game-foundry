using System;
using System.Collections.Generic;
using System.Globalization;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-2001, idea 1: does the pin give the next board a first thought?
/// Measurement only. Compares production's anchor (ForChapter) with the candidate anchor
/// (CandidateBoard, NOT wired into play) on the 33 reactive boards (chapters 1..11, variants 1..3).
/// Gain = ForcedMoves(board, true) - ForcedMoves(board, false): how many tiles the pinned
/// tile's local propagation fixes beyond what the board fixes without it.
///
/// Observed (first run, pinned below):
///   total gain production = ExpectedTotalGainProd, candidate = ExpectedTotalGainCand
///   boards with gain >= 1: production = ExpectedBoardsGainProd, candidate = ExpectedBoardsGainCand
/// </summary>
internal static class PinReasonTests
{
    private const int ExpectedTotalGainProd = 0;
    private const int ExpectedTotalGainCand = 0;
    private const int ExpectedBoardsGainProd = 0;
    private const int ExpectedBoardsGainCand = 0;
    private const int ExpectedMovedPins = 11;
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("PinReasonTests failed: " + message);
    }

    // Copy of the private ReactiveWatercourses.RotatedOrientation, used to rebuild the unpinned start.
    private static int RotateOrientation(PipeKind kind, int orientation, int turns)
    {
        for (int candidate = 1; candidate <= PipeRules.OrientationCount(kind); candidate++)
        {
            bool matches = true;
            for (int dir = 0; dir < 4; dir++)
            {
                int from = (dir - turns + 4) % 4;
                if (PipeRules.HasPort(kind, orientation, from) != PipeRules.HasPort(kind, candidate, dir))
                {
                    matches = false;
                    break;
                }
            }
            if (matches) return candidate;
        }
        throw new InvalidOperationException("Unable to rotate an authored channel.");
    }

    // Rotated unpinned start orientation for every cell, mirroring ReactiveWatercourses.RotateBoard.
    private static int[] RotatedStarts(Puzzle source, int turns)
    {
        int size = source.Size;
        int[] starts = new int[source.CellCount];
        for (int i = 0; i < source.CellCount; i++)
        {
            int row = i / size, column = i % size;
            for (int turn = 0; turn < turns; turn++)
            {
                int formerRow = row;
                row = column;
                column = size - 1 - formerRow;
            }
            starts[row * size + column] = RotateOrientation(source.Kinds[i], source.Initial[i], turns);
        }
        return starts;
    }

    // Forced tiles over the same set in both runs: every rotatable tile except the board's own
    // production or candidate anchor (p.AnchoredTile). DeductionDepth.ForcedMoves cannot be used for
    // the gain because it drops the anchored tile only when useAnchor is true.
    private static int ForcedOthers(Puzzle p, bool useAnchor)
    {
        bool[][] candidates = DeductionDepth.Candidates(p, useAnchor);
        int forced = 0;
        for (int i = 0; i < p.CellCount; i++)
        {
            if (i == p.AnchoredTile) continue;
            int count = PipeRules.OrientationCount(p.Kinds[i]);
            if (count <= 1) continue;
            int trueCount = 0;
            for (int r = 1; r <= count; r++)
                if (candidates[i][r]) trueCount++;
            if (trueCount == 1) forced++;
        }
        return forced;
    }

    private static bool SameItems<T>(T[] a, T[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++)
            if (!EqualityComparer<T>.Default.Equals(a[i], b[i])) return false;
        return true;
    }

    private static bool Throws<TException>(Action action) where TException : Exception
    {
        try
        {
            action();
            return false;
        }
        catch (TException)
        {
            return true;
        }
        catch (Exception)
        {
            return false;
        }
    }

    public static int Run()
    {
        assertions = 0;
        Expect(PuzzleCatalog.Count - 1 == 11, "catalog has eleven reactive chapters (observed " + (PuzzleCatalog.Count - 1) + ")");

        int boards = 0, moved = 0;
        int totalGainProd = 0, totalGainCand = 0;
        int boardsGainProd = 0, boardsGainCand = 0;
        int candBetter = 0, candWorse = 0;

        for (int chapter = 1; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle source = PuzzleCatalog.Get(chapter);
            for (int variant = 1; variant <= 3; variant++)
            {
                Puzzle prod = ReactiveWatercourses.ForChapter(chapter, variant);
                Puzzle cand = ReactiveWatercourses.CandidateBoard(chapter, variant);
                string where = "chapter " + chapter + ", variant " + variant;
                int candAnchor = ReactiveWatercourses.CandidateAnchor(chapter, variant);
                int prodAnchor = prod.AnchoredTile;

                Expect(cand.Size == prod.Size, "same size (" + where + ")");
                Expect(SameItems(cand.Kinds, prod.Kinds), "same kinds (" + where + ")");
                Expect(SameItems(cand.Solution, prod.Solution), "same solution (" + where + ")");
                Expect(cand.Name == prod.Name, "same name (" + where + ")");
                Expect(cand.EnvironmentalRule == prod.EnvironmentalRule, "same rule text (" + where + ")");
                Expect(cand.AnchoredTile == candAnchor, "candidate board pins the candidate anchor (" + where + ")");
                Expect(cand.Initial[candAnchor] == cand.Solution[candAnchor], "pinned tile starts solved (" + where + ")");

                // Every tile other than the two anchors starts where production had it.
                for (int i = 0; i < cand.CellCount; i++)
                {
                    if (i == candAnchor || i == prodAnchor) continue;
                    Expect(cand.Initial[i] == prod.Initial[i], "unpinned tile " + i + " unchanged (" + where + ")");
                }
                // A tile production pinned, if the pin moved, goes back to its rotated start.
                if (candAnchor != prodAnchor)
                {
                    moved++;
                    int[] rotated = RotatedStarts(source, variant);
                    Expect(cand.Initial[prodAnchor] == rotated[prodAnchor],
                        "released production anchor returns to its rotated start (" + where + ")");
                }
                else
                {
                    Expect(SameItems(cand.Initial, prod.Initial), "same anchor means identical start (" + where + ")");
                }

                int gainProd = ForcedOthers(prod, true) - ForcedOthers(prod, false);
                int gainCand = ForcedOthers(cand, true) - ForcedOthers(cand, false);
                Expect(gainProd >= 0, "production gain is non-negative, observed " + gainProd + " (" + where + ")");
                Expect(gainCand >= 0, "candidate gain is non-negative, observed " + gainCand + " (" + where + ")");
                Expect(ForcedOthers(cand, true) - ForcedOthers(cand, false) == gainCand,
                    "candidate gain is deterministic (" + where + ")");

                boards++;
                totalGainProd += gainProd;
                totalGainCand += gainCand;
                if (gainProd >= 1) boardsGainProd++;
                if (gainCand >= 1) boardsGainCand++;
                if (gainCand > gainProd) candBetter++;
                if (gainCand < gainProd) candWorse++;

                Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
                    "PinReason ch{0} v{1}: prod anchor {2} gain {3} | cand anchor {4} gain {5}",
                    chapter, variant, prodAnchor, gainProd, candAnchor, gainCand));
            }
        }

        Expect(boards == 33, "eleven chapters times three variants");
        Expect(moved == ExpectedMovedPins, "moved pin count is " + ExpectedMovedPins + " (observed " + moved + ")");

        Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
            "PinReason summary: boards {0}, moved {1}; total gain prod {2} cand {3}; boards gain>=1 prod {4} cand {5}; cand>prod {6}, cand<prod {7}",
            boards, moved, totalGainProd, totalGainCand, boardsGainProd, boardsGainCand, candBetter, candWorse));

        Expect(totalGainProd == ExpectedTotalGainProd, "total production gain changed: observed " + totalGainProd);
        Expect(totalGainCand == ExpectedTotalGainCand, "total candidate gain changed: observed " + totalGainCand);
        Expect(boardsGainProd == ExpectedBoardsGainProd, "boards with production gain changed: observed " + boardsGainProd);
        Expect(boardsGainCand == ExpectedBoardsGainCand, "boards with candidate gain changed: observed " + boardsGainCand);

        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateBoard(0, 1)), "chapter 0 throws");
        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateBoard(1, 0)), "variant 0 throws");
        Expect(Throws<ArgumentOutOfRangeException>(() => ReactiveWatercourses.CandidateBoard(1, 4)), "variant 4 throws");
        return assertions;
    }
}
