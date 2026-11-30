using System;
using Evergrove.Core;

/// <summary>
/// Vision run 20261201-0001: the stream census on 4x4 and 5x5 boards. The 4x4 results must agree with
/// the existing StreamCensus solver exactly; the 5x5 counts are measured here and pinned.
/// </summary>
internal static class StreamCensus5Tests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("StreamCensus5Tests failed: " + message);
    }

    private static void ExpectThrows<TException>(Action action, string message) where TException : Exception
    {
        try
        {
            action();
        }
        catch (TException)
        {
            assertions++;
            return;
        }
        Expect(false, message);
    }

    public static int Run()
    {
        // Cross-check: the 4x4 census of the new code equals the existing solver, field by field.
        StreamCensus.Census old4 = StreamCensus.Run();
        StreamCensus5.Census new4 = StreamCensus5.Run(4);
        Expect(new4.Layouts == old4.Layouts, "4x4 layouts " + new4.Layouts + " vs " + old4.Layouts);
        Expect(new4.Unique == old4.Unique, "4x4 unique " + new4.Unique + " vs " + old4.Unique);
        Expect(new4.Neighbour == old4.Neighbour, "4x4 neighbour " + new4.Neighbour + " vs " + old4.Neighbour);
        Expect(new4.OneTrial == old4.OneTrial, "4x4 one-trial " + new4.OneTrial + " vs " + old4.OneTrial);
        Expect(new4.Deeper == old4.Deeper, "4x4 deeper " + new4.Deeper + " vs " + old4.Deeper);
        Expect(new4.Unique == 276, "4x4 unique " + new4.Unique + " expected 276");
        Expect(new4.Neighbour == 276 && new4.OneTrial == 0 && new4.Deeper == 0, "4x4 depth split changed");

        string[] old4Layouts = StreamCensus.AllLayouts4x4();
        string[] new4Layouts = StreamCensus5.AllLayouts(4);
        Expect(new4Layouts.Length == old4Layouts.Length, "4x4 layout list length");
        for (int i = 0; i < old4Layouts.Length; i++)
            Expect(new4Layouts[i] == old4Layouts[i], "4x4 layout list differs at " + i + ": " + new4Layouts[i]);

        // Every 4x4 unique layout classifies the same way under both solvers.
        int crossChecked = 0;
        foreach (string layout in new4Layouts)
        {
            if (StreamCensus5.SolutionCount(layout, 4, 2) != 1) continue;
            Expect(StreamCensus5.Classify(layout, 4) == StreamCensus.Classify(layout),
                "4x4 classification differs for " + layout);
            crossChecked++;
        }
        Expect(crossChecked == 276, "cross-checked 4x4 layouts " + crossChecked + " expected 276");

        // 5x5 census, printed and pinned.
        StreamCensus5.Census first = StreamCensus5.Run(5);
        StreamCensus5.Census second = StreamCensus5.Run(5);
        Console.WriteLine("StreamCensus5 5x5: layouts " + first.Layouts + ", unique " + first.Unique +
            ", neighbour " + first.Neighbour + ", oneTrial " + first.OneTrial + ", deeper " + first.Deeper);
        Expect(first.Layouts == second.Layouts && first.Unique == second.Unique &&
               first.Neighbour == second.Neighbour && first.OneTrial == second.OneTrial &&
               first.Deeper == second.Deeper, "Run(5) must be deterministic");
        Expect(first.Layouts == StreamCensus5.AllLayouts(5).Length, "Layouts must equal the enumerated count");
        Expect(first.Unique <= first.Layouts, "Unique must not exceed Layouts");
        Expect(first.Neighbour + first.OneTrial + first.Deeper == first.Unique,
            "depth counts must partition Unique");
        Expect(first.Layouts == 4324, "measured 5x5 layouts " + first.Layouts + " expected 4324");
        Expect(first.Unique == 4324, "measured 5x5 unique " + first.Unique + " expected 4324");
        Expect(first.Neighbour == 4324, "measured 5x5 neighbour " + first.Neighbour + " expected 4324");
        Expect(first.OneTrial == 0, "measured 5x5 one-trial " + first.OneTrial + " expected 0");
        Expect(first.Deeper == 0, "measured 5x5 deeper " + first.Deeper + " expected 0");

        string[] oneTrial = StreamCensus5.LayoutsAt(5, StreamDepth.OneTrial);
        string[] deeper = StreamCensus5.LayoutsAt(5, StreamDepth.Deeper);
        Expect(oneTrial.Length == first.OneTrial, "LayoutsAt(OneTrial) must match the census count");
        Expect(deeper.Length == first.Deeper, "LayoutsAt(Deeper) must match the census count");
        string example = null;
        if (oneTrial.Length > 0) example = oneTrial[0];
        if (deeper.Length > 0 && (example == null || string.CompareOrdinal(deeper[0], example) < 0))
            example = deeper[0];
        if (example != null)
        {
            Console.WriteLine("StreamCensus5 5x5 first non-neighbour layout:");
            for (int row = 0; row < 5; row++) Console.WriteLine(example.Substring(row * 5, 5));
            Expect(StreamCensus5.SolutionCount(example, 5, 2) == 1, "example must have exactly one solution");
        }

        // Argument checks.
        ExpectThrows<ArgumentException>(() => StreamCensus5.Classify("EEEIIIIIIIIIIIIIIIIIIIII", 5),
            "Classify with zero solutions must throw ArgumentException");
        ExpectThrows<ArgumentOutOfRangeException>(() => StreamCensus5.AllLayouts(2),
            "size 2 must throw ArgumentOutOfRangeException");
        ExpectThrows<ArgumentOutOfRangeException>(() => StreamCensus5.Run(7),
            "size 7 must throw ArgumentOutOfRangeException");

        return assertions;
    }
}
