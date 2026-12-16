using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using Evergrove.Core;

/// <summary>
/// I438: the play screen has one "?" in the same corner, the sheet it opens teaches by picture,
/// explains every mark the board can show, and answers "Why?" with the same deduction the hint
/// used. The test also guards the translation catalogs: adding a key to the English master without
/// adding it to every locale makes GameLocalization refuse the whole catalog, so parity is a gate.
/// </summary>
internal static class HelpSheetTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("HelpSheetTests failed: " + message);
    }

    public static int Run()
    {
        string root = EvergroveRoot();
        string unity = Path.Combine(root, "Assets", "Scripts", "Unity");
        string help = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Help.cs"));
        string menu = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Menu.cs"));
        string hub = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Hub.cs"));
        string puzzle = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Puzzle.cs"));
        string sheets = File.ReadAllText(Path.Combine(unity, "EvergroveApp.Sheets.cs"));

        // ---- The "?" is on every play screen, in the same place, big enough for a thumb.
        Expect(menu.Contains("HelpToken(chrome, false, OpenHelp)"), "the page chrome builds the help token");
        Expect(hub.Contains("HelpToken(titleScreen.transform, true, OpenHelp"), "the garden builds the help token");
        Expect(hub.Contains("HubChrome();"), "the garden's chrome is built");
        Expect(help.Contains("HelpSize = 48f"), "the help token is 48 pt");
        Expect(help.Contains("HelpSize / 2f"), "the help token is round");
        Expect(help.Contains("rect.anchorMin = rect.anchorMax = Vector2.one"), "the help token is in the top corner");
        Expect(help.Contains("GameLocalization.IsRtl(GameLocalization.Current) ? \"؟\" : \"?\""),
            "the question mark turns with the reading direction");
        Expect(help.Contains("new Color(Ink.r, Ink.g, Ink.b, 0f)"), "the help caption is spoken, not shown");

        // ---- The sheet teaches three steps, keys every mark, and answers Why? from the hint.
        Expect(help.Contains("BuildHelpPages"), "the help page is built");
        Expect(help.Contains("GameLocalization.Text(\"help_title\")"), "the sheet has its title");
        foreach (string key in new[]
        {
            "help_turn", "help_join", "help_reach", "help_key", "help_spring", "help_garden",
            "help_rooted", "help_open", "help_clue", "help_tap", "help_water", "help_why",
            "why_edge", "why_neighbour", "why_join", "help_none",
        })
            Expect(help.Contains("\"" + key + "\""), "the help sheet uses " + key + " as a Core key");
        Expect(help.Contains("HintReason.KindOf(puzzle, world.Rotations, tile)"), "Why? asks the hint for its shape");
        Expect(help.Contains("MosseloraArt.PaperTile(card, 9)") && help.Contains("MosseloraTheme.TileEdge"),
            "the open end is shown on the board's own tile");
        Expect(help.Contains("HintReason.Points(puzzle, world.Rotations, tile)"), "Why? points at the hint's squares");
        Expect(help.Contains("kind == HintKind.Edge ? \"why_edge\""), "the edge reason is explained");
        Expect(help.Contains("kind == HintKind.Neighbour ? \"why_neighbour\" : \"why_join\""), "the other reasons are explained");
        Expect(help.Contains("int tile = world.HintTile;"), "Why? explains the last hint, not a new one");
        Expect(help.Contains("helpReturnFocus"), "the sheet remembers where the player was");
        Expect(help.Contains("lastHelpToken"), "the sheet knows the \"?\" that opened it");
        Expect(help.Contains("hiddenHelpToken.SetActive(false)"), "the \"?\" gives its place to the close X");
        Expect(help.Contains("hiddenHelpToken.SetActive(true)"), "closing puts the \"?\" back");
        Expect(help.Contains("SetSelectedGameObject(back)"), "closing returns focus to the same control");
        Expect(help.Contains("private void RetireHelp"), "the sheet closes cleanly");

        // ---- One tap closes, and the back gesture closes only the help page on top.
        Expect(help.Contains("SheetClose(helpContent, \"Close help\", CloseHelp)"), "the sheet has one close control");
        int helpBack = menu.IndexOf("if (helpSheet != null) CloseHelp();", StringComparison.Ordinal);
        Expect(helpBack >= 0, "the back gesture closes help first");
        Expect(helpBack >= 0 && menu.Substring(helpBack).Contains("else if (handSheet != null) DeclineHand();"),
            "help sits above the other sheets");

        // ---- The play screen stays picture-first: no help copy is pasted onto the board.
        Expect(!puzzle.Contains("help_"), "the board does not show the help copy");
        Expect(!puzzle.Contains("GameLocalization.Text(\"help\")"), "the board does not show the help caption");

        // ---- Every named sheet has an edge, including this one.
        string edge = File.ReadAllText(Path.Combine(root, "Assets", "Scripts", "Core", "SheetEdge.cs"));
        Expect(edge.Contains("case \"Help\""), "the help sheet has its edge");

        // ---- A news toast never covers the token: clearance starts at the safe area, not at 96 pt.
        string art = File.ReadAllText(Path.Combine(unity, "MosseloraArt.cs"));
        Expect(art.Contains("Screen.safeArea.yMax") && art.Contains("EvergroveApp.HelpSize"),
            "a toast keeps clear of the help token on every safe area");
        Expect(hub.Contains("OpenHelp, 12f + 104f + 8f"), "the garden's \"?\" sits beside the seed purse");

        // ---- The English master and every locale carry exactly the same keys, with values.
        var keys = new HashSet<string>(GameLocalization.Keys, StringComparer.Ordinal);
        Expect(keys.Count == GameLocalization.Keys.Count, "Core keys are unique");
        foreach (string key in keys)
        {
            string value = GameLocalization.Source(key);
            Expect(!string.IsNullOrWhiteSpace(value), "English value for " + key);
            Expect(!value.StartsWith("[missing:", StringComparison.Ordinal), "English key exists for " + key);
        }

        string locales = Path.Combine(root, "Assets", "Resources", "Evergrove", "Locales");
        string[] files = Directory.GetFiles(locales, "*.json").OrderBy(f => f, StringComparer.Ordinal).ToArray();
        Expect(files.Length >= 29, "at least the 29 reviewed draft catalogs are shipped (found " + files.Length + ")");
        foreach (string file in files)
        {
            string code = Path.GetFileNameWithoutExtension(file);
            using JsonDocument document = JsonDocument.Parse(File.ReadAllText(file));
            JsonElement rootElement = document.RootElement;
            Expect(rootElement.GetProperty("code").GetString() == code, code + " bundle names itself");
            var seen = new HashSet<string>(StringComparer.Ordinal);
            int entries = 0;
            foreach (JsonElement entry in rootElement.GetProperty("entries").EnumerateArray())
            {
                string key = entry.GetProperty("key").GetString();
                string value = entry.GetProperty("value").GetString();
                Expect(seen.Add(key), code + " has no duplicate " + key);
                Expect(keys.Contains(key), code + " has no unknown key " + key);
                Expect(!string.IsNullOrWhiteSpace(value), code + " has a value for " + key);
                entries++;
            }
            Expect(entries == keys.Count, code + " has every key (found " + entries + " of " + keys.Count + ")");
        }

        Console.WriteLine("Help sheet: " + keys.Count + " keys across " + files.Length +
            " locale catalogs; three steps, seven board marks, Why? from HintReason.");
        return assertions;
    }

    private static string EvergroveRoot()
    {
        string[] starts = { Directory.GetCurrentDirectory(), AppContext.BaseDirectory };
        foreach (string start in starts)
        {
            DirectoryInfo current = new DirectoryInfo(start);
            while (current != null)
            {
                string nested = Path.Combine(current.FullName, "games", "evergrove");
                if (Directory.Exists(Path.Combine(nested, "Assets", "Scripts", "Core"))) return nested;
                if (Directory.Exists(Path.Combine(current.FullName, "Assets", "Scripts", "Core"))) return current.FullName;
                current = current.Parent;
            }
        }
        throw new Exception("Could not find games/evergrove from " + Directory.GetCurrentDirectory());
    }
}
