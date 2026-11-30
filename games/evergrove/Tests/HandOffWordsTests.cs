using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Evergrove.Core;

/// <summary>
/// Vision run 20261130-0801, idea 2: the hand-off wording gate. Every English line that
/// <see cref="TakeTurns"/> can produce for zero to five players, every turn up to the player
/// count, and every seat count for the solved line, must avoid ranking words (who won, who is
/// ahead) and pressure words (hurry, only seconds). Ordinals such as "second of three" are allowed.
/// Matching is case-insensitive and on whole words or phrases. Pure; not wired into play.
/// </summary>
internal static class HandOffWordsTests
{
    private const int MaxPlayersChecked = 5;

    private static readonly string[] BannedTerms =
    {
        // Ranking.
        "win", "winner", "wins", "won", "lose", "loses", "beat", "beats",
        "ahead", "behind", "best", "score", "faster", "first place",
        // Pressure.
        "hurry", "quick", "quickly", "last chance", "only seconds",
    };

    private static int assertions;
    private static int stringsChecked;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("HandOffWordsTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        stringsChecked = 0;
        foreach (string line in HandOffLines())
        {
            CheckLine(line);
        }
        Expect(stringsChecked > 0, "the gate checks at least one hand-off string");
        Console.WriteLine("HandOffWordsTests: " + stringsChecked + " strings, " + assertions + " assertions");
        return assertions;
    }

    // Every string TakeTurns can produce over the sampled ranges.
    private static List<string> HandOffLines()
    {
        var lines = new List<string>();
        for (int players = 0; players <= MaxPlayersChecked; players++)
        {
            lines.Add(TakeTurns.TableCaption(players));
            lines.Add(TakeTurns.SpokenSolved(players));
            for (int turn = 0; turn <= players; turn++)
            {
                lines.Add(TakeTurns.Spoken(turn, players));
                lines.Add(TakeTurns.SpokenStart(turn, players));
                lines.Add(TakeTurns.SpokenBack(turn, players));
                lines.Add(TakeTurns.SpokenHint(turn, players));
                lines.Add(TakeTurns.TableCaption(players, turn));
                for (int seats = 0; seats <= MaxPlayersChecked; seats++)
                {
                    lines.Add(TakeTurns.SpokenSolved(players, turn, seats));
                }
            }
        }
        return lines;
    }

    private static void CheckLine(string line)
    {
        stringsChecked++;
        var tokens = new List<string>();
        foreach (Match match in Regex.Matches(line.ToLowerInvariant(), "[a-z]+"))
        {
            tokens.Add(match.Value);
        }
        string words = " " + string.Join(" ", tokens) + " ";
        foreach (string term in BannedTerms)
        {
            Expect(!words.Contains(" " + term + " "), "banned word \"" + term + "\" in hand-off string: \"" + line + "\"");
        }
    }
}
