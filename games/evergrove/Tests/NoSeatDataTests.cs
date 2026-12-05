using System;
using System.Collections.Generic;
using System.Reflection;
using Evergrove.Core;

/// <summary>
/// Privacy guard for side-by-side family play (I263): a garden records only which things were solved
/// together. It never stores who played, how many were at the table, whose turn it was, or anything
/// about children. These tests fail if a future field, or a table size, leaves such a trace.
/// </summary>
internal static class NoSeatDataTests
{
    private const string Iso = "2026-12-06T12:00:00Z";
    private const int BaseSeeds = 500;
    private const int MinimumMembers = 40;

    private static readonly string[] ForbiddenInNames =
    {
        "seat", "player", "turn", "child", "kid", "birth", "colour", "color",
    };

    private static readonly string[] ForbiddenInText = { "seat", "player", "turn", "child" };

    // Snapshot members that exist today and are legitimately about something else. Empty: no
    // current member trips the guard. Add an entry only with a comment saying why it is safe.
    private static readonly string[] Allowlist = new string[0];

    private static readonly int[] Solved = { 0, 4, WorldModel.BoughtBase };

    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("No-seat-data test failed: " + message);
    }

    public static int Run()
    {
        MembersCarryNoSeatData();
        TableSizeLeavesNoTrace();
        TogetherIsOnlyThingIndices();
        PlayedTextMatchesFreshWords();
        return assertions;
    }

    private static void MembersCarryNoSeatData()
    {
        List<string> names = MemberNames();
        Expect(names.Count >= MinimumMembers, "reflection sees the snapshot members");
        Console.WriteLine("No-seat-data guard checked " + names.Count + " snapshot members.");
        foreach (string name in names)
        {
            if (Array.IndexOf(Allowlist, name) >= 0) continue;
            foreach (string word in ForbiddenInNames)
                Expect(name.IndexOf(word, StringComparison.OrdinalIgnoreCase) < 0,
                    "member '" + name + "' does not mention '" + word + "'");
            Expect(!IsAgeWord(name), "member '" + name + "' is not an age");
        }
    }

    private static List<string> MemberNames()
    {
        const BindingFlags flags = BindingFlags.Public | BindingFlags.Instance;
        List<string> names = new List<string>();
        foreach (FieldInfo field in typeof(WorldSnapshot).GetFields(flags)) names.Add(field.Name);
        foreach (PropertyInfo property in typeof(WorldSnapshot).GetProperties(flags)) names.Add(property.Name);
        return names;
    }

    /// <summary>True for "age" and for any camelCase or underscore name whose last word is "age" ("playerAge").</summary>
    private static bool IsAgeWord(string name)
    {
        if (string.Equals(name, "age", StringComparison.OrdinalIgnoreCase)) return true;
        int start = 0;
        for (int i = 1; i < name.Length; i++)
        {
            if (char.IsUpper(name[i])) start = i;
            else if (name[i] == '_') start = i + 1;
        }
        return string.Equals(name.Substring(start), "age", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>The garden every case starts from: six grown things, two solved, and one bought plant solved.</summary>
    private static WorldModel Base()
    {
        WorldModel w = Grown(6);
        WorldSnapshot s = w.Export();
        s.seeds = BaseSeeds;
        Expect(WorldModel.TryRestore(s, out w), "base garden restores");
        w.SolveTree(0);
        w.SolveTree(4);
        Expect(w.Buy(2, 60) && w.Buy(0, 61), "base garden buys two plants");
        w.SolveBought(0);
        return w;
    }

    private static WorldModel Grown(int count)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        for (int chapter = 0; chapter < count; chapter++)
        {
            Puzzle board = world.CurrentPuzzle;
            for (int i = 0; i < board.CellCount; i++)
                while (world.Rotations[i] != board.Solution[i]) world.Rotate(i);
            world.Choose((VillageChoice)(chapter % 3));
        }
        return world;
    }

    /// <summary>
    /// Simulates a table of the given size taking turns over a few boards. The turn values are only
    /// computed and checked, never passed to the model, so nothing about the table is stored.
    /// </summary>
    private static void SimulateTable(int players)
    {
        int seated = 1;
        for (int i = 0; i < TakeTurns.MaxPlayers && seated != players; i++)
            seated = TakeTurns.NextPlayers(seated);
        Expect(seated == players, "the simulated table reaches " + players + " players");
        for (int board = 0; board < 3; board++)
        {
            int turn = TakeTurns.StartingTurn(board, seated);
            for (int step = 0; step < seated; step++)
                turn = TakeTurns.Next(turn, seated);
            Expect(turn >= 0 && turn < seated, "a simulated turn stays at the table");
        }
    }

    /// <summary>The base garden with each solved thing marked together, after simulating a table of the given size.</summary>
    private static WorldModel PlayedTogether(int players)
    {
        WorldModel w = Base();
        foreach (int thing in Solved)
        {
            SimulateTable(players);
            Expect(w.MarkTogether(thing), "marks thing " + thing + " together");
        }
        return w;
    }

    private static void TableSizeLeavesNoTrace()
    {
        WorldModel two = PlayedTogether(2);
        WorldModel four = PlayedTogether(4);
        Expect(GardenTransfer.SnapshotJson(two.Export()) == GardenTransfer.SnapshotJson(four.Export()),
            "a table of 2 and a table of 4 export identical snapshot JSON");
        Expect(GardenTransfer.Export(two, Iso) == GardenTransfer.Export(four, Iso),
            "a table of 2 and a table of 4 export identical garden file text");
    }

    private static bool IsThingIndex(WorldModel w, int thing)
    {
        if (thing >= 0 && thing < w.Choices.Length) return true;
        return thing >= WorldModel.BoughtBase && thing - WorldModel.BoughtBase < w.BoughtCount;
    }

    private static void TogetherIsOnlyThingIndices()
    {
        WorldModel w = Base();
        string before = GardenTransfer.SnapshotJson(w.Export());
        Expect(w.TogetherCount == 0, "the base garden has nothing together");
        foreach (int thing in Solved) Expect(w.MarkTogether(thing), "marks thing " + thing + " together");
        WorldSnapshot after = w.Export();
        Expect(after.together.Length == Solved.Length, "the together list holds exactly the marked things");
        for (int i = 0; i < after.together.Length; i++)
        {
            Expect(IsThingIndex(w, after.together[i]), "entry " + after.together[i] + " is a valid thing index");
            Expect(i == 0 || after.together[i - 1] < after.together[i], "the together list is strictly ascending");
        }
        after.together = Array.Empty<int>();
        Expect(GardenTransfer.SnapshotJson(after) == before, "with together blanked, nothing else changed");
    }

    private static int CountOf(string text, string word)
    {
        int count = 0;
        for (int at = text.IndexOf(word, StringComparison.OrdinalIgnoreCase); at >= 0;
             at = text.IndexOf(word, at + word.Length, StringComparison.OrdinalIgnoreCase))
            count++;
        return count;
    }

    private static void PlayedTextMatchesFreshWords()
    {
        WorldModel fresh = Base();
        WorldModel played = PlayedTogether(2);
        string freshFile = GardenTransfer.Export(fresh, Iso);
        string playedFile = GardenTransfer.Export(played, Iso);
        string freshJson = GardenTransfer.SnapshotJson(fresh.Export());
        string playedJson = GardenTransfer.SnapshotJson(played.Export());
        Expect(playedJson != freshJson, "the played garden differs from the fresh one in the together list");
        foreach (string word in ForbiddenInText)
        {
            Expect(CountOf(playedFile, word) == CountOf(freshFile, word),
                "the garden file has no more '" + word + "' than a fresh garden");
            Expect(CountOf(playedJson, word) == CountOf(freshJson, word),
                "the snapshot JSON has no more '" + word + "' than a fresh garden");
        }
    }
}
