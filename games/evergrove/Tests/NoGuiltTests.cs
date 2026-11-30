using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261129-0801: wording guard. The vision forbids obligation, guilt when someone stops
/// playing, reciprocity pressure, streaks, timers and fake urgency. This scans every shipped C# string
/// literal under Assets/Scripts/Core and Assets/Scripts/Unity for banned phrases.
/// </summary>
internal static class NoGuiltTests
{
    private static readonly Regex StringLiteral = new Regex(@"""(?:[^""\\\n]|\\.)*""", RegexOptions.Compiled);

    private static readonly string[] Banned =
    {
        "waiting for you", "is waiting", "are waiting", "miss you", "missed you", "come back",
        "don't forget", "dont forget", "lonely", "hurry", "streak", "before it's too late",
        "you haven't", "you have not", "while you were away", "where have you been", "been a while",
        "it's been", "don't leave", "abandon", "neglect", "wilting", "last chance", "only today",
        "expires", "you owe", "return the favour", "return the favor",
    };

    // Reviewed hits that are not pressure on the player. Each needs a one-line reason.
    private static readonly (string FileName, string Phrase, string Reason)[] Allow =
    {
        // Welcome-back lines on return; they name the absence only to say nothing is lost. Reviewer: borderline, see report.
        ("Companion.cs", "been a while", "welcome-back line on return: 'nothing's lost', no penalty for absence"),
        ("Companion.cs", "it's been", "welcome-back line on return: 'that's all right', no penalty for absence"),
        ("Companion.cs", "while you were away", "welcome-back line: 'Nothing's lost', reassurance not guilt; reviewer: borderline"),
        ("GameLocalization.cs", "come back", "tree season change ('come back greener'), not about the player"),
        ("EvergroveApp.GardenNotes.cs", "is waiting", "garden item state (seedling in basket); no decay or deadline"),
        ("EvergroveApp.Letters.cs", "is waiting", "accessibility label for an unread gift dot; no deadline or count"),
        ("EvergroveApp.MapActions.cs", "is waiting", "accessibility label for a cutting in basket; no deadline"),
        ("EvergroveApp.Menu.cs", "come back", "navigation affordance: how to leave the quiet layer"),
        ("FamilySheet.cs", "is waiting", "parcel item state ('A cutting ... is waiting in your basket'); names no person"),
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
        if (!ok) throw new Exception("NoGuiltTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        // Self-test: the matcher must catch a synthetic guilt line, and must skip comment lines.
        Scan selfTest = new Scan();
        ScanLines("synthetic/Synthetic.cs", new[] { "        Say(\"Your grandchild is waiting for you\");" }, selfTest);
        Expect(selfTest.Hits.Any(h => h.Phrase == "waiting for you"), "matcher catches the synthetic guilt literal");
        Scan commentTest = new Scan();
        ScanLines("synthetic/Synthetic.cs", new[] { "    // Your grandchild is waiting for you" }, commentTest);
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
        Expect(unallowed.Count == 0, unallowed.Count + " guilt or pressure literal(s) found:\n" + detail);

        Console.WriteLine("NoGuiltTests: " + assertions + " assertions, " + scan.Files + " files, " + scan.Literals + " literals");
        return assertions;
    }

    private static string FindRoot()
    {
        string dir = AppContext.BaseDirectory;
        while (dir != null && !File.Exists(Path.Combine(dir, "Assets/Scripts/Core/WorldModel.cs")))
            dir = Path.GetDirectoryName(dir);
        if (dir == null) throw new Exception("NoGuiltTests failed: Assets/Scripts/Core/WorldModel.cs not found above " + AppContext.BaseDirectory);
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
                // Normalise curly apostrophes so "don't" also matches "don’t".
                string lower = match.Value.Replace('’', '\'').ToLowerInvariant();
                foreach (string phrase in Banned)
                {
                    if (!lower.Contains(phrase, StringComparison.Ordinal)) continue;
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
