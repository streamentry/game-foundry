using System;
using System.Collections.Generic;
using System.IO;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0001, idea 4: the postcard wears the garden's season. Pins the one line after
/// the stones line for a living garden, the season named by GardenSeason.For (by progress, never the
/// clock), the walk through all twelve chapters, no line for puzzle-only play, and that the postcard
/// source never reads the clock.
/// </summary>
internal static class PostcardSeasonTests
{
    private static int assertions;
    private const string Stream = "Stream 1 / 12";
    private const string Marker = " in the garden";

    private static void Expect(bool condition, string message)
    {
        assertions++;
        if (!condition) throw new Exception("PostcardSeasonTests failed: " + message);
    }

    /// <summary>Solves the current board by turning each tile to its solution, as the real player does.</summary>
    private static void Solve(WorldModel world)
    {
        Puzzle board = world.CurrentPuzzle;
        for (int i = 0; i < board.CellCount; i++)
        {
            int guard = 0;
            while (world.Rotations[i] != board.Solution[i])
            {
                if (!world.Rotate(i) || ++guard > 4)
                    throw new Exception("PostcardSeasonTests failed: solve failed at tile " + i);
            }
        }
    }

    private static string[] Lines(string card)
    {
        return card.Split('\n');
    }

    /// <summary>Index of the single season line, or -1 when there is none. Fails when there are several.</summary>
    private static int SeasonIndex(string card)
    {
        string[] lines = Lines(card);
        int found = -1;
        for (int i = 0; i < lines.Length; i++)
        {
            if (!lines[i].Contains(Marker)) continue;
            Expect(found < 0, "a postcard has at most one season line");
            found = i;
        }
        return found;
    }

    /// <summary>Which season name a season line carries, or null when it names none.</summary>
    private static Season? SeasonNamed(string line)
    {
        if (line.Contains("Spring" + Marker)) return Season.Spring;
        if (line.Contains("Summer" + Marker)) return Season.Summer;
        if (line.Contains("Autumn" + Marker)) return Season.Autumn;
        if (line.Contains("Winter" + Marker)) return Season.Winter;
        return null;
    }

    /// <summary>Asserts the season line sits right after the stones line of the given card.</summary>
    private static void CheckPlacement(string card, int at)
    {
        string[] lines = Lines(card);
        Expect(lines[at - 1].Contains(Stream), "the season line comes right after the stones line");
    }

    /// <summary>Walks up from the test directory to the evergrove game folder and reads one of its sources.</summary>
    private static string ReadCoreSource(string relative)
    {
        foreach (string start in new[] { Directory.GetCurrentDirectory(), AppContext.BaseDirectory })
        {
            for (var dir = new DirectoryInfo(start); dir != null; dir = dir.Parent)
            {
                string path = Path.Combine(dir.FullName, "games", "evergrove", relative);
                if (File.Exists(path)) return File.ReadAllText(path);
            }
        }
        throw new Exception("PostcardSeasonTests failed: could not find " + relative);
    }

    public static int Run()
    {
        assertions = 0;

        // A fresh living garden is in spring (landscape phase zero), and its line sits after the stones.
        WorldModel fresh = WorldModel.New(PlayMode.Living);
        Expect(fresh.Mode == PlayMode.Living, "a new garden is living");
        string freshCard = GardenPostcard.Build(fresh, Stream);
        int freshAt = SeasonIndex(freshCard);
        Expect(freshAt >= 0, "a fresh living garden has a season line");
        Expect(GardenSeason.For(fresh) == Season.Spring, "a fresh garden is in spring");
        Expect(SeasonNamed(Lines(freshCard)[freshAt]) == Season.Spring, "the fresh season line names spring");
        Expect(Lines(freshCard)[freshAt] == "\U0001F338 Spring in the garden", "the spring line uses the blossom emoji");
        CheckPlacement(freshCard, freshAt);

        // Walk a living garden through all twelve chapters. Each step: exactly one season line,
        // and it names what GardenSeason.For reports for the garden at that moment.
        WorldModel walk = WorldModel.New(PlayMode.Living);
        var seen = new HashSet<Season>();
        for (int chapter = 0; chapter < PuzzleCatalog.Count; chapter++)
        {
            Solve(walk);
            Expect(walk.Choose((VillageChoice)(chapter % 3)), "chapter " + chapter + " accepts its choice");
            string card = GardenPostcard.Build(walk, Stream);
            int at = SeasonIndex(card);
            Expect(at >= 0, "chapter " + chapter + " postcard has a season line");
            Season expected = GardenSeason.For(walk);
            Expect(SeasonNamed(Lines(card)[at]) == expected, "chapter " + chapter + " names the season for its progress");
            CheckPlacement(card, at);
            seen.Add(expected);
        }
        Console.WriteLine("PostcardSeasonTests: seasons seen across the 12-chapter walk: " + string.Join(", ", seen));
        Expect(seen.Contains(Season.Spring), "the walk reaches spring");
        Expect(seen.Contains(Season.Summer), "the walk reaches summer");
        Expect(seen.Contains(Season.Autumn), "the walk reaches autumn");
        Expect(seen.Contains(Season.Winter), "the walk reaches winter");

        // Puzzle-only play has no seasons: no line at all.
        WorldModel puzzle = WorldModel.New(PlayMode.PuzzleOnly);
        string puzzleCard = GardenPostcard.Build(puzzle, Stream);
        Expect(SeasonIndex(puzzleCard) < 0, "a puzzle-only postcard has no season line");
        Expect(!puzzleCard.Contains(Marker), "a puzzle-only postcard never mentions the garden season");

        // By progress, never the clock: the same garden gives the same bytes, and the postcard source
        // never reads DateTime.
        string again = GardenPostcard.Build(walk, Stream);
        Expect(again == GardenPostcard.Build(walk, Stream), "building the same garden twice is identical");
        string source = ReadCoreSource("Assets/Scripts/Core/GardenPostcard.cs");
        Expect(!source.Contains("DateTime"), "the postcard source does not read the clock");

        return assertions;
    }
}
