using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1201, idea 5: a frozen garden file from 2026-11-29 must keep opening.
/// The Golden text was exported once by the build that wrote it and is pasted here verbatim; the test
/// never rebuilds the world. Every later build must still import it, restore the same facts, and
/// re-export it byte for byte.
/// </summary>
internal static class GoldenGardenFileTests
{
    private const string Stamp = "2026-11-29T12:00:00Z";
    private const int ChapterCount = 12;
    private const int ExpectedPuzzlesSolved = 14;
    private const int ExpectedRiverReplays = 3;
    private const int ExpectedBought = 2;
    private const int ExpectedTogether = 4;
    private const string ExpectedName = "Kettle Lane";
    private static readonly int[] ExpectedChoices = { 0, 2, 1, 0, 2, 1, 0, 2, 1, 0, 2, 1 };
    private static readonly int[] ExpectedTogetherChoices = { 1, 4, 9 };

    private const string Golden = @"{""format"":""mosselora-garden"",""formatVersion"":1,""exportedAtUtc"":""2026-11-29T12:00:00Z"",""checksumSha256"":""f4b8cff53a45c37177cd5f3514f4790a377aa7cf2c9279aa43a448632796773c"",""snapshot"":{""version"":4,""mode"":""living"",""round"":12,""solved"":false,""rotations"":[],""previous"":[],""choices"":[0,2,1,0,2,1,0,2,1,0,2,1],""hintsUsed"":0,""boardVariant"":0,""lastSolvedVariant"":3,""hintStep"":0,""hintTile"":-1,""variantSchedule"":[],""history"":[],""garden"":7,""placements"":[-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1],""plantings"":[],""seeds"":206,""treeSolved"":[0,1,2,3,4,5,6,7,8,9,10,11],""bought"":[0,1,1,10],""boughtSolved"":[0,1],""gifts"":[],""parcelIds"":[],""letters"":[],""letterFrom"":[],""helped"":[],""helpedFrom"":[],""fruit"":8,""fruitGiven"":[0,0,0],""lastFruitTo"":-1,""together"":[1,4,9,2000],""lanterns"":[],""ledger"":[1,10,1,10,1,10,1,10,1,20,1,20,1,20,1,20,1,40,1,40,1,40,1,40,2,2,2,2,2,2,3,-50,1,10,3,-50,1,10],""riverReplays"":3,""gardenName"":""Kettle Lane""}}";

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("GoldenGardenFileTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        bool ok = GardenTransfer.TryImport(Golden, out WorldModel restored, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && restored != null,
            "the frozen 2026-11-29 garden file imports, error " + error);

        Expect(restored.Round == ChapterCount && restored.Completed, "the story is finished at chapter 12");
        Expect(!restored.Solved, "no board is open after the finished story");
        Expect(SameInts(restored.Choices, ExpectedChoices), "the twelve chapter choices, including the reconsidered one, are restored");
        Expect(restored.PuzzlesSolved == ExpectedPuzzlesSolved, "all 12 thing trees and 2 nursery plants are solved, 14 in all");
        for (int i = 0; i < ChapterCount; i++)
            Expect(restored.TreeSolved(i), "thing tree " + i + " is solved");
        Expect(restored.RiverReplays == ExpectedRiverReplays, "3 river replays are restored");
        Expect(restored.BoughtCount == ExpectedBought, "2 nursery purchases are restored");
        Expect(restored.TogetherCount == ExpectedTogether, "4 together marks are restored");
        for (int i = 0; i < ChapterCount; i++)
        {
            bool expected = Array.IndexOf(ExpectedTogetherChoices, i) >= 0;
            Expect(restored.SolvedTogether(i) == expected, "together mark on thing " + i + " is " + expected);
        }
        Expect(restored.SolvedTogether(WorldModel.BoughtBase), "together mark on the first nursery plant is restored");
        Expect(!restored.SolvedTogether(WorldModel.BoughtBase + 1), "the second nursery plant has no together mark");
        Expect(restored.GardenName == ExpectedName, "the garden name is restored as " + ExpectedName);

        string reexport = GardenTransfer.Export(restored, Stamp);
        Expect(reexport == Golden,
            "garden file format changed: a file from 2026-11-29 no longer round-trips; see docs/SAVE_AND_MIGRATION.md §9");

        // One character changed inside a value (the name's e becomes f) must fail the checksum.
        string tampered = Golden.Replace("Kettle Lane", "Kettle Lanf");
        bool tamperedOk = GardenTransfer.TryImport(tampered, out WorldModel _, out GardenImportError tamperedError);
        Expect(!tamperedOk && tamperedError == GardenImportError.ChecksumMismatch,
            "a one-character change in a value fails the checksum, got " + tamperedError);

        Console.WriteLine("GoldenGardenFileTests: " + assertions + " assertions, 1 frozen 2026-11-29 garden file (905 characters) opens and re-exports byte for byte");
        return assertions;
    }

    private static bool SameInts(int[] a, int[] b)
    {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++)
            if (a[i] != b[i]) return false;
        return true;
    }
}
