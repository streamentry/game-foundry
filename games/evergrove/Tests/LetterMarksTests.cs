using System;
using Evergrove.Core;

/// <summary>
/// Which family letters are new: a read mark survives the 20-letter cap, a garden never inherits another
/// garden's count, and identical neighbouring letters can under-count by design.
/// </summary>
internal static class LetterMarksTests
{
    private static int assertions;

    private static void Expect(bool ok, string message)
    {
        assertions++;
        if (!ok) throw new Exception("LetterMarksTests failed: " + message);
    }

    private const int Cap = WorldModel.MaxLetters;

    /// <summary>A family letter list, oldest first, newest last. Immutable: each arrival returns a new list.</summary>
    private sealed class Inbox
    {
        public readonly string[] Texts;
        public readonly string[] Senders;

        public Inbox(string[] texts, string[] senders)
        {
            Texts = texts;
            Senders = senders;
        }
    }

    private static Inbox Empty()
    {
        return new Inbox(new string[0], new string[0]);
    }

    /// <summary>A letter arrives as the newest; when the list is full the oldest falls off.</summary>
    private static Inbox Arrive(Inbox box, string sender, string text)
    {
        int keep = Math.Min(box.Texts.Length, Cap - 1);
        int drop = box.Texts.Length - keep;
        string[] texts = new string[keep + 1];
        string[] senders = new string[keep + 1];
        for (int i = 0; i < keep; i++)
        {
            texts[i] = box.Texts[drop + i];
            senders[i] = box.Senders[drop + i];
        }
        texts[keep] = text;
        senders[keep] = sender;
        return new Inbox(texts, senders);
    }

    private static string SenderFor(int i)
    {
        return i % 2 == 0 ? "Nana" : "Leo";
    }

    /// <summary>Letters 1 to count, arriving in order.</summary>
    private static Inbox Letters(int count)
    {
        Inbox box = Empty();
        for (int i = 1; i <= count; i++) box = Arrive(box, SenderFor(i), "Letter " + i);
        return box;
    }

    private static string MarkOf(Inbox box)
    {
        return LetterMarks.Mark(box.Texts, box.Senders);
    }

    private static int UnreadOf(Inbox box, string mark, int legacy)
    {
        return LetterMarks.Unread(box.Texts, box.Senders, mark, legacy);
    }

    private static void EmptyList()
    {
        Inbox empty = Empty();
        Expect(UnreadOf(empty, "", 0) == 0, "empty list with no mark has 0 unread");
        Expect(UnreadOf(empty, "0123456789abcdef", 0) == 0, "empty list with a mark has 0 unread");
        Expect(LetterMarks.Unread(null, null, "0123456789abcdef", 0) == 0, "null list has 0 unread");
        Expect(MarkOf(empty) == "", "empty list has an empty mark");
        Expect(LetterMarks.Mark(null, null) == "", "null list has an empty mark");
    }

    private static void LegacyCountWithoutMark()
    {
        Inbox three = Letters(3);
        Expect(UnreadOf(three, "", 0) == 3, "3 letters, no mark, legacy 0 is 3 unread");
        Expect(UnreadOf(three, "", 3) == 0, "3 letters, no mark, legacy 3 is 0 unread");
        Expect(UnreadOf(three, "", 2) == 1, "3 letters, no mark, legacy 2 is 1 unread");
        Expect(UnreadOf(three, "", -4) == 3, "a negative legacy count is treated as 0");
        Expect(LetterMarks.ReadCount(three.Texts, three.Senders, "", 2) == 2, "ReadCount follows the legacy count");
    }

    private static void LegacyCountFromAnotherGarden()
    {
        Inbox three = Letters(3);
        // A count larger than this garden's list cannot belong to it.
        Expect(UnreadOf(three, "", 7) == 3, "legacy 7 on a 3-letter garden is 3 unread");
        Expect(LetterMarks.ReadCount(three.Texts, three.Senders, "", 7) == 0, "legacy 7 on a 3-letter garden reads 0");
    }

    private static void MarkedThenTwoArrive()
    {
        Inbox five = Letters(5);
        string mark = MarkOf(five);
        Inbox seven = Arrive(Arrive(five, "Nana", "Letter 6"), "Leo", "Letter 7");
        Expect(UnreadOf(seven, mark, 0) == 2, "mark at 5, then 2 arrive, is 2 unread");
        Expect(LetterMarks.ReadCount(seven.Texts, seven.Senders, mark, 0) == 5, "mark at 5, then 2 arrive, reads 5");
    }

    private static void CapBugFixed()
    {
        Inbox full = Letters(Cap);
        string mark = MarkOf(full);
        int readCount = Cap;
        Expect(UnreadOf(full, mark, readCount) == 0, "a full list just marked has 0 unread");

        // The old rule compared a device-wide count with the list length; after the cap that fails.
        bool oldRuleSaysUnread = readCount < full.Texts.Length;
        Expect(!oldRuleSaysUnread, "the old rule 20 < 20 says nothing is new");

        Inbox after = Arrive(full, "Leo", "Letter " + (Cap + 1));
        Expect(after.Texts.Length == Cap, "the list stays at the cap");
        Expect(UnreadOf(after, mark, readCount) == 1, "a 21st letter after the cap is 1 unread");
        Expect(LetterMarks.ReadCount(after.Texts, after.Senders, mark, readCount) == Cap - 1, "the cap case reads 19");
    }

    private static void CapShiftsByK()
    {
        Inbox full = Letters(Cap);
        string mark = MarkOf(full);
        Inbox box = full;
        for (int k = 1; k <= 5; k++)
        {
            box = Arrive(box, SenderFor(Cap + k), "Letter " + (Cap + k));
            Expect(UnreadOf(box, mark, Cap) == k, "after " + k + " arrivals past the cap, " + k + " are unread");
        }
    }

    private static void MoreThanCapNewLetters()
    {
        Inbox full = Letters(Cap);
        string mark = MarkOf(full);
        Inbox box = full;
        for (int k = 1; k <= 25; k++) box = Arrive(box, SenderFor(Cap + k), "Letter " + (Cap + k));
        Expect(UnreadOf(box, mark, Cap) == Cap, "more than 20 new letters after the mark are all 20 unread");
        Expect(LetterMarks.ReadCount(box.Texts, box.Senders, mark, Cap) == 0, "more than 20 new letters read 0");
    }

    private static void MarkIsStable()
    {
        Inbox box = Letters(7);
        string first = MarkOf(box);
        string second = LetterMarks.Mark(box.Texts, box.Senders);
        Expect(first == second, "calling Mark twice on the same list gives equal marks");
        Expect(first.Length == 16, "a mark is 16 characters, got " + first.Length);
        foreach (char c in first)
        {
            bool hex = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
            Expect(hex, "a mark is lowercase hex: " + first);
        }
    }

    private static void SenderChangesMark()
    {
        Inbox fromNana = Arrive(Empty(), "Nana", "Hello");
        Inbox fromLeo = Arrive(Empty(), "Leo", "Hello");
        Expect(MarkOf(fromNana) != MarkOf(fromLeo), "same words from a different sender give a different mark");
    }

    private static void ReadAgainAfterArrivals()
    {
        Inbox box = Letters(Cap);
        string first = MarkOf(box);
        box = Arrive(Arrive(Arrive(box, "Nana", "Letter 21"), "Leo", "Letter 22"), "Nana", "Letter 23");
        Expect(UnreadOf(box, first, Cap) == 3, "3 arrivals after the first mark are 3 unread");

        string second = MarkOf(box);
        Expect(UnreadOf(box, second, Cap) == 0, "a fresh mark after new arrivals has 0 unread");
        Expect(LetterMarks.ReadCount(box.Texts, box.Senders, second, Cap) == Cap, "a fresh mark reads the whole list");
    }

    private static void UnknownMarkCountsAllUnread()
    {
        Inbox four = Letters(4);
        Expect(UnreadOf(four, "0000000000000000", 4) == 4, "a mark that matches nothing counts all letters unread");
    }

    private static void IdenticalLettersMayUndercount()
    {
        // A window of identical letters can match a newer position than the reader meant, so the count may
        // come out low by design. The result is still bounded: 0 or 1 for one new identical letter.
        Inbox box = Arrive(Arrive(Arrive(Arrive(Empty(), "Leo", "Letter 1"), "Nana", "Hello"), "Nana", "Hello"), "Nana", "Hello");
        string mark = MarkOf(box);
        Expect(UnreadOf(box, mark, 0) == 0, "a list ending in three identical letters, just marked, has 0 unread");

        Inbox more = Arrive(box, "Nana", "Hello");
        int unread = UnreadOf(more, mark, 0);
        Expect(unread >= 0 && unread <= 1, "one more identical letter is 0 or 1 unread, got " + unread);
    }

    public static int Run()
    {
        EmptyList();
        LegacyCountWithoutMark();
        LegacyCountFromAnotherGarden();
        MarkedThenTwoArrive();
        CapBugFixed();
        CapShiftsByK();
        MoreThanCapNewLetters();
        MarkIsStable();
        SenderChangesMark();
        ReadAgainAfterArrivals();
        UnknownMarkCountsAllUnread();
        IdenticalLettersMayUndercount();
        return assertions;
    }
}
