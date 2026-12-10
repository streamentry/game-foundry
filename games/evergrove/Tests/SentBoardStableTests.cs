using System;
using System.Text;
using Evergrove.Core;

/// <summary>
/// Vision run 20261211-0101, idea 3: a board sent to family stays the board they solved.
/// A family parcel carries only (kind, tier, seed); the relative's phone deals the board again
/// from that seed, so a later change to a generator would silently give them a different board.
/// These digests pin the water and stream-path generators for the seeds a parcel can carry.
/// </summary>
internal static class SentBoardStableTests
{
    private static int assertions;

    // FNV-1a 64-bit over the canonical strings below. Pinned from the generators as shipped
    // on 2026-12-11; a change is a decision, not a refactor (see the message in Run).
    private const ulong WaterDigest = 0x8388D560D42B577BUL;
    private const ulong StreamPathDigest = 0xD30BA55AF7585FCDUL;

    private const ulong FnvOffset = 14695981039346656037UL;
    private const ulong FnvPrime = 1099511628211UL;
    private const int SeedCount = 300;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("SentBoardStableTests failed: " + message);
    }

    public static int Run()
    {
        assertions = 0;

        string waterCanonical = WaterCanonical();
        string streamCanonical = StreamPathCanonical();
        ulong water = Fnv1a(waterCanonical);
        ulong stream = Fnv1a(streamCanonical);
        Console.WriteLine("water digest: 0x" + water.ToString("X16") + "UL");
        Console.WriteLine("stream-path digest: 0x" + stream.ToString("X16") + "UL");

        Expect(water == WaterDigest,
            "TreePuzzles changed: boards already sent to family would deal differently. If deliberate, update the digest with a decision note.");
        Expect(stream == StreamPathDigest,
            "StreamPathGame changed: meadows already sent to family would deal differently. If deliberate, update the digest with a decision note.");

        RoundTripWater();
        RoundTripStreamPath();
        return assertions;
    }

    // Sends a board through the real parcel path and reads it back the way a relative's phone does.
    private static void RoundTripWater()
    {
        WorldModel sender = WorldModel.New(PlayMode.Living);
        ParcelSendResult sent = sender.SendBoard("Anh", "Try this one", (int)PuzzleKind.Water, 1, 12345, "sb-water-1");
        Expect(sent.Ok, "a water board is sent");
        Expect(FamilyParcel.TryRead(sent.Text, out ParcelContents read, out ParcelError error) && error == ParcelError.None,
            "the sent water board parses back");
        Expect(read.Gift == ParcelGift.Board, "the parcel is a board");
        int kind = read.Kind / TreePuzzles.Tiers;
        int tier = read.Kind % TreePuzzles.Tiers;
        Expect(kind == (int)PuzzleKind.Water && tier == 1 && read.Amount == 12345,
            "the water board reads back with the same kind, tier and seed");
        Expect(WaterEntry(1, 12345, TreePuzzles.For(read.Amount, tier)) == WaterEntry(1, 12345, TreePuzzles.For(12345, 1)),
            "the relative deals the same water board from the received seed");
    }

    private static void RoundTripStreamPath()
    {
        WorldModel sender = WorldModel.New(PlayMode.Living);
        ParcelSendResult sent = sender.SendBoard("Anh", "Try this meadow", (int)PuzzleKind.StreamPath, 0, 777, "sb-stream-1");
        Expect(sent.Ok, "a stream-path board is sent");
        Expect(FamilyParcel.TryRead(sent.Text, out ParcelContents read, out ParcelError error) && error == ParcelError.None,
            "the sent stream-path board parses back");
        Expect(read.Gift == ParcelGift.Board, "the stream-path parcel is a board");
        int kind = read.Kind / TreePuzzles.Tiers;
        int tier = read.Kind % TreePuzzles.Tiers;
        Expect(kind == (int)PuzzleKind.StreamPath && tier == 0 && read.Amount == 777,
            "the stream-path board reads back with the same kind, tier and seed");
        Expect(StreamEntry(0, 777, new StreamPathGame(read.Amount, tier)) == StreamEntry(0, 777, new StreamPathGame(777, 0)),
            "the relative deals the same meadow from the received seed");
    }

    private static string WaterCanonical()
    {
        var sb = new StringBuilder();
        for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
            for (int seed = 0; seed < SeedCount; seed++)
                sb.Append(WaterEntry(tier, seed, TreePuzzles.For(seed, tier)));
        return sb.ToString();
    }

    private static string StreamPathCanonical()
    {
        var sb = new StringBuilder();
        for (int tier = 0; tier < TreePuzzles.Tiers; tier++)
            for (int seed = 0; seed < SeedCount; seed++)
                sb.Append(StreamEntry(tier, seed, new StreamPathGame(seed, tier)));
        return sb.ToString();
    }

    private static string WaterEntry(int tier, int seed, Puzzle p)
    {
        var kinds = new int[p.Kinds.Length];
        for (int i = 0; i < kinds.Length; i++) kinds[i] = (int)p.Kinds[i];
        return tier + ":" + seed + ":" + p.Size + ":" + Join(kinds) + "|" + Join(p.Initial) + "|" + Join(p.Solution) + ";";
    }

    // The public start state of a meadow: size, spring, pond, open field count and the rock cells.
    private static string StreamEntry(int tier, int seed, StreamPathGame g)
    {
        var rocks = new System.Collections.Generic.List<int>();
        for (int cell = 0; cell < g.Size * g.Size; cell++)
            if (g.IsRock(cell)) rocks.Add(cell);
        return tier + ":" + seed + ":" + g.Size + ":" + g.Spring + ":" + g.Pond + ":" + g.OpenCount + ":" + Join(rocks.ToArray()) + ";";
    }

    private static string Join(int[] values)
    {
        var sb = new StringBuilder();
        for (int i = 0; i < values.Length; i++)
        {
            if (i > 0) sb.Append(',');
            sb.Append(values[i]);
        }
        return sb.ToString();
    }

    private static ulong Fnv1a(string text)
    {
        ulong hash = FnvOffset;
        foreach (byte b in Encoding.UTF8.GetBytes(text))
        {
            hash ^= b;
            hash *= FnvPrime;
        }
        return hash;
    }
}
