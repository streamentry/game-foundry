using System;
using System.Collections.Generic;
using Evergrove.Core;

/// <summary>
/// Durability snapshot: pins a 64-bit FNV-1a fingerprint of every shipped base puzzle board, so an
/// update cannot silently change a puzzle that a saved garden references. Each board's stored
/// solution must also still validate and complete. Pure and deterministic: reads PuzzleCatalog and
/// PipeRules only, and never uses randomised hashing.
/// </summary>
internal static class ShippedBoardPinTests
{
    private static int assertions;

    private const int ExpectedCount = 12;

    private static readonly ulong[] ExpectedFingerprints =
    {
        0x4A48299E031C2CABUL, // 00 First Bend
        0x4B3FB88BB1907F05UL, // 01 Rainwater
        0x0061149F50CC968FUL, // 02 The Long Way
        0xB4801B1C5E39041DUL, // 03 Flowing Home
        0x348B67F514CA7569UL, // 04 Copper Run
        0xD7D8A46C7E43C1F6UL, // 05 Final Garden
        0xCF4EDE7EE9BC87ACUL, // 06 Sunlit Bend
        0xBB884A48FB33A9C8UL, // 07 Stone Crossing
        0x333D2A0C747069C0UL, // 08 Moonwater
        0xFB8677834C440B41UL, // 09 Winding Meadow
        0x41B1C783EABC353DUL, // 10 Old Orchard
        0x760365A8CDEC8A43UL, // 11 Homeward Creek
    };

    private const ulong OffsetBasis = 14695981039346656037UL;
    private const ulong Prime = 1099511628211UL;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("ShippedBoardPinTests failed: " + message);
    }

    public static int Run()
    {
        Expect(PuzzleCatalog.Count > 0, "no base boards were found in PuzzleCatalog");
        Expect(PuzzleCatalog.Count == ExpectedCount,
            "PuzzleCatalog.Count is " + PuzzleCatalog.Count + " but the pinned count is " + ExpectedCount);

        for (int i = 0; i < PuzzleCatalog.Count; i++)
        {
            Puzzle board = PuzzleCatalog.Get(i);
            string id = "base-" + i.ToString("00") + " (" + board.Name + ")";
            ulong actual = Fingerprint(board);
            Expect(actual == ExpectedFingerprints[i],
                id + " fingerprint is 0x" + actual.ToString("X16") + "UL, pinned as 0x" + ExpectedFingerprints[i].ToString("X16") + "UL");
            Expect(board.Solution.Length == board.CellCount, id + " solution length does not match cell count");
            Expect(PipeRules.ValidRotations(board, board.Solution), id + " stored solution fails ValidRotations");
            Expect(PipeRules.IsComplete(board, board.Solution), id + " stored solution is not complete");
        }
        return assertions;
    }

    /// <summary>64-bit FNV-1a over the board's shipped fields, in a fixed order.</summary>
    internal static ulong Fingerprint(Puzzle board)
    {
        unchecked
        {
            ulong hash = OffsetBasis;
            MixString(ref hash, board.Name ?? "");
            MixInt(ref hash, board.Size);
            MixInt(ref hash, board.Kinds.Length);
            for (int i = 0; i < board.Kinds.Length; i++) MixInt(ref hash, (int)board.Kinds[i]);
            MixArray(ref hash, board.Initial);
            MixArray(ref hash, board.Solution);
            MixInt(ref hash, board.AnchoredTile);
            MixString(ref hash, board.EnvironmentalRule ?? "");
            return hash;
        }
    }

    private static void MixArray(ref ulong hash, int[] values)
    {
        MixInt(ref hash, values.Length);
        for (int i = 0; i < values.Length; i++) MixInt(ref hash, values[i]);
    }

    private static void MixString(ref ulong hash, string text)
    {
        for (int i = 0; i < text.Length; i++) MixInt(ref hash, text[i]);
        MixInt(ref hash, 0);
    }

    private static void MixInt(ref ulong hash, int value)
    {
        unchecked
        {
            uint bits = (uint)value;
            for (int shift = 0; shift < 32; shift += 8)
            {
                hash ^= (byte)(bits >> shift);
                hash *= Prime;
            }
        }
    }
}
