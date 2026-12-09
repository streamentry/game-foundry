using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;

/// <summary>
/// Vision run 20261209-2031, idea 2: per-garden memory kept in PlayerPrefs stays on this device. A garden
/// restored on another device (the garden file travels; PlayerPrefs does not) loses it. This gate NAMES every
/// "evergrove:...:" key built from the garden on the same line as "Garden" in the Unity scripts (Dev/ excluded),
/// so a new device-only key cannot slip in unnoticed. Each one needs a reason here, with the visible loss on a
/// restore, or it must move into the garden file.
/// </summary>
internal static class DeviceMemoryTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("DeviceMemoryTests failed: " + message);
    }

    private sealed class Entry
    {
        public Entry(string prefix, string keeps, bool visibleLoss, string loss)
        {
            Prefix = prefix;
            Keeps = keeps;
            VisibleLoss = visibleLoss;
            Loss = loss;
        }

        public string Prefix { get; }
        public string Keeps { get; }
        public bool VisibleLoss { get; }
        public string Loss { get; }
    }

    private static readonly Entry[] Allowlist =
    {
        new Entry("evergrove:replays:",
            "replay count per thing; decides the next replay board",
            true,
            "the map crown (I292) and grown size (I300) are lost and replay deepening restarts"),
        new Entry("evergrove:mossy-stone:",
            "per reach, whether the mossy stone was lifted (I320)",
            true,
            "the lifted stone can be lifted again and Fen's cutting and note arrive a second time"),
        new Entry("evergrove:season-seen:",
            "last season noted on this device",
            true,
            "the next season turn is recorded silently, so that season's tale is skipped"),
        new Entry("evergrove:season-turns:",
            "how many season turns have been noted; picks the next season tale",
            true,
            "season tales restart from the first one"),
        new Entry("evergrove:wish-thanked:",
            "per villager, whether a granted wish has been thanked by letter",
            true,
            "the thank-you letter for a granted wish arrives again"),
        new Entry("evergrove:neighbour-gifts:",
            "how many milestone neighbour gifts were given",
            true,
            "milestone cuttings and their letters are given again"),
        new Entry("evergrove:last-seen:",
            "day of the last visit; decides Mira's 'while you were away' words",
            true,
            "the first return on the new device gets no 'while you were away' words"),
        new Entry("evergrove:hours:",
            "device-only counts of the hour each day's first return happens (I419)",
            true,
            "the hour-of-return counts restart at zero, so companion lines drawn from them lose history"),
        new Entry("evergrove:first-seen:",
            "first day the garden was opened on this device; the anniversary reference (I421)",
            true,
            "the anniversary reference moves to the restore day, so Orin's anniversary letter is delayed"),
        new Entry("evergrove:anniversary:",
            "last anniversary year Orin has noted (I421)",
            true,
            "anniversary letters already given can come again for the same years"),
        new Entry("evergrove:seen:",
            "first evening each night visitor (moths, frogs) was out on this device (I327)",
            true,
            "moths and frogs drop out of the 'who visits' ink until they come again"),
        new Entry("evergrove:lantern-read:",
            "day the dusk lantern letter was read",
            true,
            "the dusk lantern letter is offered again on the same day"),
        new Entry("evergrove:last-water:",
            "last water stream dealt to a replay, so the same stream is not dealt twice (vision 20261209-2031 idea 1)",
            true,
            "a restored replay may deal the same water stream twice in a row"),
        new Entry("evergrove:letters-mark:",
            "fingerprint of the newest letters read in this garden (vision 20261210-0101 ideas 2 and 5)",
            true,
            "kept letters show as unread again until one is opened"),
    };

    private static readonly Regex KeyLiteral = new Regex("\"(evergrove:[a-z0-9\\-]+:?)\"");

    private static string FindUnityFolder()
    {
        var starts = new List<string> { Directory.GetCurrentDirectory(), AppContext.BaseDirectory };
        foreach (string start in starts)
        {
            for (DirectoryInfo dir = new DirectoryInfo(start); dir != null; dir = dir.Parent)
            {
                string gardenRoot = Path.Combine(dir.FullName, "games", "evergrove", "Assets", "Scripts", "Unity");
                if (Directory.Exists(gardenRoot)) return gardenRoot;
                string direct = Path.Combine(dir.FullName, "Assets", "Scripts", "Unity");
                if (Directory.Exists(direct)) return direct;
            }
        }
        return null;
    }

    // Prefix -> the files (relative to the Unity folder) where a garden-built key with that prefix appears.
    private static SortedDictionary<string, SortedSet<string>> ScanGardenKeys(string unityDir)
    {
        var found = new SortedDictionary<string, SortedSet<string>>(StringComparer.Ordinal);
        foreach (string file in Directory.GetFiles(unityDir, "*.cs", SearchOption.AllDirectories))
        {
            string normalized = file.Replace('\\', '/');
            if (normalized.Contains("/Dev/")) continue;
            string relative = Path.GetRelativePath(unityDir, file).Replace('\\', '/');
            foreach (string line in File.ReadAllLines(file))
            {
                // Member access ".Garden" (world.Garden, garden.Garden), not the bare identifier: a constant such
                // as GardenNumberKey = "evergrove:garden-number" is device-wide, not built from a garden.
                if (!line.Contains(".Garden")) continue;
                foreach (Match match in KeyLiteral.Matches(line))
                {
                    string prefix = match.Groups[1].Value;
                    if (!found.TryGetValue(prefix, out SortedSet<string> files))
                    {
                        files = new SortedSet<string>(StringComparer.Ordinal);
                        found[prefix] = files;
                    }
                    files.Add(relative);
                }
            }
        }
        return found;
    }

    public static int Run()
    {
        assertions = 0;
        string unityDir = FindUnityFolder();
        Expect(unityDir != null, "could not find games/evergrove/Assets/Scripts/Unity from the working or base directory");

        SortedDictionary<string, SortedSet<string>> found = ScanGardenKeys(unityDir);
        Expect(found.Count > 0, "no garden-built evergrove: keys found; the scan pattern is probably broken");

        var allowed = new Dictionary<string, Entry>(StringComparer.Ordinal);
        foreach (Entry entry in Allowlist)
        {
            Expect(!allowed.ContainsKey(entry.Prefix), "allowlist lists '" + entry.Prefix + "' twice");
            Expect(!string.IsNullOrWhiteSpace(entry.Keeps) && !string.IsNullOrWhiteSpace(entry.Loss),
                "allowlist entry '" + entry.Prefix + "' needs a reason and a visible loss in words");
            allowed[entry.Prefix] = entry;
        }

        foreach (KeyValuePair<string, SortedSet<string>> item in found)
        {
            Expect(allowed.ContainsKey(item.Key),
                "device-only per-garden key '" + item.Key + "' in " + string.Join(", ", item.Value) +
                " is not in the allowlist: add it to DeviceMemoryTests with a reason, or move the value into the garden file");
        }

        foreach (Entry entry in Allowlist)
        {
            Expect(found.ContainsKey(entry.Prefix),
                "allowlisted key '" + entry.Prefix + "' is no longer built from the garden anywhere; remove it from the allowlist");
        }

        foreach (Entry entry in Allowlist)
        {
            SortedSet<string> files;
            string fileList = found.TryGetValue(entry.Prefix, out files)
                ? string.Join(", ", files)
                : "(not yet in source; pending from idea 1)";
            Console.WriteLine(entry.Prefix + " | files: " + fileList + " | keeps: " + entry.Keeps +
                " | visible loss on restore: " + (entry.VisibleLoss ? "yes" : "no") + ", " + entry.Loss);
        }

        return assertions;
    }
}
