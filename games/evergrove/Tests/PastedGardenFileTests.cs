using System;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0001 idea 5: a garden file survives a chat app. A pasted garden file may come back
/// with curly quotes, non-breaking or narrow spaces, CRLF line endings or invisible marks. Each mangling
/// must import and re-export to the original envelope byte for byte. Edited content must still be refused.
/// </summary>
internal static class PastedGardenFileTests
{
    private const string Stamp = "2026-12-01T09:00:00Z";
    private const string PlainName = "Mira Garden";
    private const string StraightName = "Nan's Garden";
    private const string CurlyApostropheName = "Nan’s Garden";
    private const string CurlyQuoteName = "Nan “Mo” Garden";
    private static int assertions;
    private static int restored;
    private static int refused;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("PastedGardenFileTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;
        restored = 0;
        refused = 0;

        WorldModel world = Garden(PlainName);
        string pasted = GardenTransfer.ExportForPeople(world, Stamp);
        string envelope = GardenTransfer.Export(world, Stamp);

        UnmangledStillImports(pasted, envelope, PlainName);
        EmptyAndOtherErrorsUnchanged();
        ManglingsRestore(pasted, envelope, PlainName);
        ApostropheNamesRestore();
        RefusesEditedContent(pasted);
        CurlyQuoteNameIsNeverAltered(envelope);

        Console.WriteLine("PastedGardenFile: " + restored + " manglings restored, " + refused + " refused");
        return assertions;
    }

    // Two solved chapters, each with a choice, and a garden name.
    private static WorldModel Garden(string name)
    {
        WorldModel world = WorldModel.New(PlayMode.Living);
        for (int chapter = 0; chapter < 2; chapter++)
        {
            SolveChapter(world);
            Expect(world.Choose((VillageChoice)(chapter % 3)), "a chapter choice is accepted");
        }
        Expect(world.SetGardenName(name), "a valid garden name is accepted: " + name);
        return world;
    }

    private static void SolveChapter(WorldModel model)
    {
        Puzzle board = model.CurrentPuzzle;
        for (int index = 0; index < board.CellCount; index++)
        {
            int attempts = 0;
            while (model.Rotations[index] != board.Solution[index])
            {
                Expect(model.Rotate(index), "mutable tile rotates while solving");
                attempts++;
                Expect(attempts <= PipeRules.OrientationCount(board.Kinds[index]), "rotation bounded");
            }
        }
        Expect(model.Solved, "chapter solved");
    }

    private static void UnmangledStillImports(string pasted, string envelope, string name)
    {
        bool ok = GardenTransfer.TryImport(pasted, out WorldModel world, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && world != null, "an unmangled pasted file imports, error " + error);
        Expect(GardenTransfer.Export(world, Stamp) == envelope, "an unmangled pasted file re-exports exactly");
        Expect(world.GardenName == name, "an unmangled pasted file keeps the garden name");
    }

    private static void EmptyAndOtherErrorsUnchanged()
    {
        ExpectRefused("", GardenImportError.Empty, "an empty string");
        ExpectRefused("   ", GardenImportError.Empty, "a blank string");
        ExpectRefused(new string('a', GardenTransfer.MaxImportBytes + 1), GardenImportError.TooLarge, "text over the size cap");
        ExpectRefused("{\"format\":\"other\",\"formatVersion\":1,\"exportedAtUtc\":\"x\",\"checksumSha256\":\"x\",\"snapshot\":{}}",
            GardenImportError.WrongFormat, "a file of another format");
    }

    private static void ManglingsRestore(string pasted, string envelope, string name)
    {
        ExpectRestored(CurlDoubleQuotes(pasted, true), envelope, name, "alternating curly double quotes");
        ExpectRestored(CurlDoubleQuotes(pasted, false), envelope, name, "every double quote as a closing curly quote");
        ExpectRestored(pasted.Replace("\n", "\r\n"), envelope, name, "CRLF line endings");
        ExpectRestored(pasted.Replace(' ', ' '), envelope, name, "every space as a non-breaking space");
        ExpectRestored(NarrowEverySecondSpace(pasted), envelope, name, "some spaces as narrow no-break spaces");
        ExpectRestored(InvisibleMarks(pasted), envelope, name, "a zero-width space after each brace and a BOM at the start");
        ExpectRestored(EverythingAtOnce(pasted), envelope, name, "all of the above combined");
    }

    private static void ApostropheNamesRestore()
    {
        // Straight apostrophe in the name: every ' and every " is curled, so copy A keeps the curly
        // apostrophe and fails the checksum; copy B maps it back and imports.
        WorldModel straight = Garden(StraightName);
        string pastedStraight = GardenTransfer.ExportForPeople(straight, Stamp);
        string envelopeStraight = GardenTransfer.Export(straight, Stamp);
        string curledStraight = CurlDoubleQuotes(pastedStraight.Replace('\'', '’'), true);
        ExpectRestored(curledStraight, envelopeStraight, StraightName, "a straight apostrophe curled with the quotes");

        // Curly apostrophe in the name: only the double quotes are curled. Copy A must keep the name's own ’.
        WorldModel curly = Garden(CurlyApostropheName);
        string pastedCurly = GardenTransfer.ExportForPeople(curly, Stamp);
        string envelopeCurly = GardenTransfer.Export(curly, Stamp);
        ExpectRestored(CurlDoubleQuotes(pastedCurly, true), envelopeCurly, CurlyApostropheName, "a real curly apostrophe in the name");
    }

    private static void RefusesEditedContent(string pasted)
    {
        string edited = ChangeDigitAfter(pasted, "\"hintsUsed\":");
        ExpectRefused(edited, GardenImportError.ChecksumMismatch, "an edited digit with straight quotes");
        // Curled quotes plus the same edit: step 1 fails to parse, so the original error is Malformed.
        ExpectRefused(CurlDoubleQuotes(edited, true), GardenImportError.Malformed, "an edited digit with curled quotes");
    }

    private static void CurlyQuoteNameIsNeverAltered(string envelope)
    {
        WorldModel world = Garden(CurlyQuoteName);
        string pasted = GardenTransfer.ExportForPeople(world, Stamp);
        string curled = CurlDoubleQuotes(pasted, true);
        bool ok = GardenTransfer.TryImport(curled, out WorldModel imported, out GardenImportError error);
        Expect(!ok || (imported != null && imported.GardenName == CurlyQuoteName),
            "a name with curly double quotes is refused or kept exactly, error " + error);
        if (ok) restored++;
        else
        {
            Expect(imported == null, "a refused file returns no world");
            refused++;
        }
    }

    private static void ExpectRestored(string mangled, string envelope, string name, string label)
    {
        bool ok = GardenTransfer.TryImport(mangled, out WorldModel world, out GardenImportError error);
        Expect(ok && error == GardenImportError.None && world != null, label + " imports, error " + error);
        Expect(GardenTransfer.Export(world, Stamp) == envelope, label + " re-exports exactly the original garden");
        Expect(world.GardenName == name, label + " keeps the garden name");
        restored++;
    }

    private static void ExpectRefused(string text, GardenImportError expected, string label)
    {
        bool ok = GardenTransfer.TryImport(text, out WorldModel world, out GardenImportError error);
        Expect(!ok && world == null && error == expected, label + " is refused with " + expected + ", got " + error);
        refused++;
    }

    // Alternating open and close curly quotes, or every quote as a closing one.
    private static string CurlDoubleQuotes(string text, bool alternate)
    {
        var sb = new StringBuilder(text.Length);
        bool open = true;
        foreach (char c in text)
        {
            if (c != '"') { sb.Append(c); continue; }
            if (alternate)
            {
                sb.Append(open ? '“' : '”');
                open = !open;
            }
            else sb.Append('”');
        }
        return sb.ToString();
    }

    private static string NarrowEverySecondSpace(string text)
    {
        var sb = new StringBuilder(text.Length);
        int spaces = 0;
        foreach (char c in text)
        {
            if (c != ' ') { sb.Append(c); continue; }
            spaces++;
            sb.Append(spaces % 2 == 0 ? ' ' : ' ');
        }
        return sb.ToString();
    }

    private static string InvisibleMarks(string text)
    {
        return "﻿" + text.Replace("{", "{​");
    }

    private static string EverythingAtOnce(string text)
    {
        string s = CurlDoubleQuotes(text, true).Replace("\n", "\r\n");
        var sb = new StringBuilder(s.Length);
        bool narrow = false;
        foreach (char c in s)
        {
            if (c != ' ') { sb.Append(c); continue; }
            sb.Append(narrow ? ' ' : ' ');
            narrow = !narrow;
        }
        return InvisibleMarks(sb.ToString());
    }

    // Changes the first digit after the key to a different digit, keeping the JSON valid.
    private static string ChangeDigitAfter(string text, string key)
    {
        int at = text.IndexOf(key, StringComparison.Ordinal) + key.Length;
        Expect(at >= key.Length && char.IsDigit(text[at]), "the key " + key + " is followed by a digit");
        char digit = text[at] == '0' ? '1' : '0';
        return text.Substring(0, at) + digit + text.Substring(at + 1);
    }
}
