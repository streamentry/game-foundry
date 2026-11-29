using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-1201, idea 3: "Nobody wins at the table". Cooperative family play has no head-to-head
/// scores, rankings, timers or "who solved it faster". This scans every shipped C# string literal under
/// Assets/Scripts/Core and Assets/Scripts/Unity for contest wording, and checks every TakeTurns line for
/// per-person counts (a digit before " taps" or " moves").
/// </summary>
internal static class NoContestTests
{
    private static readonly Regex StringLiteral = new Regex(@"""(?:[^""\\\n]|\\.)*""", RegexOptions.Compiled);
    private static readonly Regex WholeWord = new Regex(@"\b(points|score)\b", RegexOptions.Compiled);
    private static readonly Regex PerPersonCount = new Regex(@"\d (taps|moves)", RegexOptions.Compiled);

    private static readonly string[] Banned =
    {
        "you win", "you won", "winner", "beat ", "faster than", "fastest", "high score", "best score",
        "leaderboard", "ranking", "first place", "came first", "loser", "you lost", "versus", " vs ",
        "your score", "beat your", "who won", "won the",
    };

    // Reviewed hits that are not about ranking people. Each needs a one-line reason.
    private static readonly (string FileName, string Phrase, string Reason)[] Allow =
    {
        ("CompanionRanker.cs", "score", "QA/test breakdown from Explain ('for QA logs and tests', used by EvergroveApp.Qa.cs); a ranker weight, never shown to players"),
        ("GameLocalization.cs", "loser", "substring of 'closer' in 'Show a closer clue'; not a ranking word"),
        ("VillageStory.cs", "loser", "substring of 'closer' in 'Every new crossing brings a neighbor closer.'; not a ranking word"),
    };

    private static int assertions;

    private sealed class Hit
    {
        public string RelPath = "";
        public string FileName = "";
        public int Line;
        public string Literal = "";
        public string Phrase = "";
    }

    private sealed class Scan
    {
        public int Files;
        public int Literals;
        public readonly List<Hit> Hits = new List<Hit>();
    }

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("NoContestTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        // Self-test: the matcher must catch a synthetic contest line, catch whole-word points/score, catch a
        // per-person count, and skip comment lines.
        Scan selfTest = new Scan();
        ScanLines("synthetic/Synthetic.cs", new[] { "        Say(\"You won faster than Honey\");" }, selfTest);
        Expect(selfTest.Hits.Any(h => h.Phrase == "you won"), "matcher catches 'you won' in the synthetic literal");
        Expect(selfTest.Hits.Any(h => h.Phrase == "faster than"), "matcher catches 'faster than' in the synthetic literal");
        Expect(FindPhrases("\"Points north\"").Contains("points"), "matcher catches whole-word 'points'");
        Expect(FindPhrases("\"pointsman\"").Count == 0, "matcher ignores 'points' inside a longer word");
        Expect(FindPhrases("\"3 taps\"").Contains("3 taps"), "matcher catches a digit before ' taps'");
        Scan commentTest = new Scan();
        ScanLines("synthetic/Synthetic.cs", new[] { "    // You won faster than Honey" }, commentTest);
        Expect(commentTest.Hits.Count == 0, "comment lines are skipped");

        string root = FindRoot();
        Scan scan = new Scan();
        foreach (string folder in new[] { "Assets/Scripts/Core", "Assets/Scripts/Unity" })
        {
            string full = Path.Combine(root, folder);
            foreach (string file in Directory.EnumerateFiles(full, "*.cs", SearchOption.AllDirectories)
                         .OrderBy(f => f, StringComparer.Ordinal))
            {
                if (IsDevelopmentOnly(file)) continue;
                string rel = Path.GetRelativePath(root, file).Replace('\\', '/');
                scan.Files++;
                ScanLines(rel, File.ReadAllLines(file), scan);
            }
        }

        Expect(scan.Files >= 100, "scan read at least 100 files, read " + scan.Files);
        Expect(scan.Literals >= 1000, "scan read at least 1000 literals, read " + scan.Literals);
        Expect(Allow.All(a => !string.IsNullOrWhiteSpace(a.Reason)), "every allow-list entry has a reason");
        Expect(Allow.All(a => scan.Hits.Any(h => h.FileName == a.FileName && h.Phrase == a.Phrase)),
            "every allow-list entry matches a real hit (stale entries removed)");

        List<Hit> unallowed = scan.Hits.Where(h => !IsAllowed(h)).ToList();
        string detail = string.Join("\n", unallowed.Select(h =>
            "  " + h.RelPath + ":" + h.Line + ": \"" + h.Literal + "\" contains \"" + h.Phrase + "\""));
        Expect(unallowed.Count == 0, unallowed.Count + " contest literal(s) found:\n" + detail);

        // TakeTurns: every line the table can show, for every size and seat the public API accepts.
        List<string> lines = new List<string>();
        for (int players = 1; players <= TakeTurns.MaxPlayers; players++)
        {
            lines.Add(TakeTurns.TableCaption(players));
            lines.Add(TakeTurns.SpokenSolved(players));
            for (int turn = 0; turn < players; turn++)
            {
                lines.Add(TakeTurns.TableCaption(players, turn));
                lines.Add(TakeTurns.Spoken(turn, players));
                lines.Add(TakeTurns.SpokenStart(turn, players));
                lines.Add(TakeTurns.SpokenBack(turn, players));
                lines.Add(TakeTurns.SpokenHint(turn, players));
            }
            for (int nextTurn = 0; nextTurn < players; nextTurn++)
            {
                for (int seats = 1; seats <= players; seats++)
                {
                    lines.Add(TakeTurns.SpokenSolved(players, nextTurn, seats));
                }
            }
        }

        List<string> contestLines = lines.Where(l => FindPhrases(l).Any(p => !p.EndsWith("taps", StringComparison.Ordinal) && !p.EndsWith("moves", StringComparison.Ordinal))).ToList();
        List<string> countLines = lines.Where(l => PerPersonCount.IsMatch(l.ToLowerInvariant())).ToList();
        Expect(contestLines.Count == 0, contestLines.Count + " TakeTurns line(s) contain contest wording:\n  " +
            string.Join("\n  ", contestLines.Select(l => "\"" + l + "\"")));
        Expect(countLines.Count == 0, countLines.Count + " TakeTurns line(s) show a per-person count:\n  " +
            string.Join("\n  ", countLines.Select(l => "\"" + l + "\"")));

        Console.WriteLine("NoContest: " + scan.Files + " files, " + scan.Literals + " literals, " + scan.Hits.Count +
            " hits (all allow-listed), " + lines.Count + " TakeTurns lines");
        return assertions;
    }

    private static string FindRoot()
    {
        string dir = AppContext.BaseDirectory;
        while (dir != null && !File.Exists(Path.Combine(dir, "Assets/Scripts/Core/WorldModel.cs")))
            dir = Path.GetDirectoryName(dir);
        if (dir == null) throw new Exception("NoContestTests failed: Assets/Scripts/Core/WorldModel.cs not found above " + AppContext.BaseDirectory);
        return dir;
    }

    private static bool IsDevelopmentOnly(string file)
    {
        string normalized = file.Replace('\\', '/');
        string name = Path.GetFileName(file);
        return normalized.Contains("/Dev/") || normalized.Contains("/Editor/") || name.StartsWith("Dev", StringComparison.Ordinal);
    }

    private static bool IsAllowed(Hit hit)
    {
        return Allow.Any(a => a.FileName == hit.FileName && a.Phrase == hit.Phrase);
    }

    /// <summary>Returns each banned phrase, whole-word points/score, or per-person count found in the text.</summary>
    private static List<string> FindPhrases(string text)
    {
        // Normalise curly apostrophes so "don't" also matches "don’t".
        string lower = text.Replace('’', '\'').ToLowerInvariant();
        List<string> found = new List<string>();
        foreach (string phrase in Banned)
        {
            if (lower.Contains(phrase, StringComparison.Ordinal)) found.Add(phrase);
        }
        foreach (Match match in WholeWord.Matches(lower)) found.Add(match.Value);
        foreach (Match match in PerPersonCount.Matches(lower)) found.Add(match.Value);
        return found;
    }

    private static void ScanLines(string relPath, IEnumerable<string> lines, Scan scan)
    {
        int lineNo = 0;
        foreach (string raw in lines)
        {
            lineNo++;
            string trimmed = raw.TrimStart();
            // Comment lines: "//" also covers "///"; "*" covers block-comment continuation lines.
            if (trimmed.StartsWith("//", StringComparison.Ordinal) || trimmed.StartsWith("*", StringComparison.Ordinal)) continue;

            foreach (Match match in StringLiteral.Matches(raw))
            {
                scan.Literals++;
                foreach (string phrase in FindPhrases(match.Value))
                {
                    scan.Hits.Add(new Hit
                    {
                        RelPath = relPath,
                        FileName = Path.GetFileName(relPath),
                        Line = lineNo,
                        Literal = match.Value,
                        Phrase = phrase,
                    });
                }
            }
        }
    }
}
