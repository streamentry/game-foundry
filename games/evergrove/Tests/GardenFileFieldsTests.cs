using System;
using System.IO;
using System.Reflection;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0801: every WorldSnapshot field must be listed in the garden file's SnapshotKeys
/// and read on import, and river replays must survive export and import while old files still load.
/// </summary>
internal static class GardenFileFieldsTests
{
    private const string Stamp = "2026-11-29T00:00:00Z";
    private const string TransferPath = "games/evergrove/Assets/Scripts/Core/GardenTransfer.cs";
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("GardenFileFieldsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        EveryFieldIsListedAndRead();
        RiverReplaysRoundTrip();
        ZeroReplaysAreNotWritten();
        ZeroReplayFileStillImports();
        Console.WriteLine("GardenFileFieldsTests: " + assertions + " assertions");
        return assertions;
    }

    // Reads the source text, since SnapshotKeys is private: a field added to WorldSnapshot without
    // a matching key and read in GardenTransfer fails here.
    private static void EveryFieldIsListedAndRead()
    {
        string path = FindRepoFile(TransferPath);
        Expect(path != null, "GardenTransfer.cs found from the test folder");
        string source = File.ReadAllText(path);
        Match keys = Regex.Match(source, @"SnapshotKeys = new HashSet<string>\s*\{(?<body>.*?)\};", RegexOptions.Singleline);
        Expect(keys.Success, "SnapshotKeys initializer found in GardenTransfer.cs");
        string keyBody = keys.Groups["body"].Value;

        FieldInfo[] fields = typeof(WorldSnapshot).GetFields();
        Expect(fields.Length > 0, "WorldSnapshot has public fields to check");
        foreach (FieldInfo field in fields)
        {
            string name = field.Name;
            Expect(keyBody.Contains("\"" + name + "\""), "snapshot field listed in SnapshotKeys: " + name);
            Expect(Regex.IsMatch(source, @"Read\w+\(fields, """ + Regex.Escape(name) + "\""),
                "snapshot field read on import: " + name);
        }
    }

    private static void RiverReplaysRoundTrip()
    {
        WorldModel world = WithReplays(3);
        Expect(world.RiverReplays >= 2, "the garden has at least two river replays before export");

        string text = GardenTransfer.Export(world, Stamp);
        bool ok = GardenTransfer.TryImport(text, out WorldModel imported, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && imported != null, "a garden with river replays imports cleanly");
        Expect(imported.RiverReplays == world.RiverReplays, "river replays survive export and import");
        Expect(Reaches(imported) == Reaches(world), "the river reaches match after import");
        Expect(GardenTransfer.Export(imported, Stamp) == text, "a garden with river replays re-exports byte-identically");
    }

    // Zero replays leave the file byte-identical to the format before this field existed.
    private static void ZeroReplaysAreNotWritten()
    {
        WorldModel world = Finished();
        Expect(world.RiverReplays == 0, "a finished garden with no replays has zero river replays");
        string text = GardenTransfer.Export(world, Stamp);
        Expect(!text.Contains("riverReplays"), "a zero-replay file does not write riverReplays");
    }

    // Files without the key, such as every file exported before this fix, import with zero replays.
    private static void ZeroReplayFileStillImports()
    {
        string text = GardenTransfer.Export(Finished(), Stamp);
        bool ok = GardenTransfer.TryImport(text, out WorldModel imported, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && imported != null, "a zero-replay garden file imports");
        Expect(imported.RiverReplays == 0, "an absent riverReplays key imports as zero");
    }

    private static int Reaches(WorldModel world)
    {
        return GardenMap.ReachesFor(world.Choices.Length, world.Completed, world.PuzzlesSolved, world.RiverReplays);
    }

    // A living garden whose story is finished: every choice made, no puzzle solved yet.
    private static WorldModel Finished()
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            Puzzle board = world.CurrentPuzzle;
            for (int i = 0; i < board.CellCount; i++)
                while (world.Rotations[i] != board.Solution[i]) world.Rotate(i);
            world.Choose((VillageChoice)(chapter % 3));
        }
        Expect(world.Completed && world.Choices.Length == PuzzleCatalog.Count, "the story finishes with every choice made");
        return world;
    }

    // The finished garden with every story thing solved, then `replays` replays of the first tree.
    private static WorldModel WithReplays(int replays)
    {
        WorldModel world = Finished();
        for (int i = 0; i < world.Choices.Length; i++) world.SolveTree(i);
        for (int n = 0; n < replays; n++) world.SolveTree(0);
        return world;
    }

    private static string FindRepoFile(string relativePath)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            string dir = Path.GetFullPath(start);
            while (dir != null)
            {
                string candidate = Path.Combine(dir, relativePath);
                if (File.Exists(candidate)) return candidate;
                dir = Path.GetDirectoryName(dir);
            }
        }
        return null;
    }
}
