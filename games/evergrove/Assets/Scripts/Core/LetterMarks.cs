using System.Globalization;
using System.Text;

namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261210-0101, ideas 2 and 5: which letters are new. A read letter is remembered by a
    /// fingerprint of the newest letters seen, not by a count, so a letter that arrives after the 20-letter
    /// cap is still new, and a garden never inherits another garden's count. Pure.
    /// </summary>
    public static class LetterMarks
    {
        /// <summary>How many of the newest letters one mark remembers.</summary>
        public const int Window = 3;

        private const ulong FnvOffset = 14695981039346656037UL;
        private const ulong FnvPrime = 1099511628211UL;

        /// <summary>Fingerprint of the newest letters, or "" when there are none.</summary>
        /// <param name="letters">Family letter texts, oldest first, newest last.</param>
        /// <param name="from">Sender of each letter, aligned with <paramref name="letters"/>.</param>
        public static string Mark(string[] letters, string[] from)
        {
            int n = letters == null ? 0 : letters.Length;
            if (n == 0) return "";
            return MarkAt(letters, from, n - 1);
        }

        /// <summary>
        /// How many letters are unread. With no mark yet (an older build, or a garden never opened), the
        /// legacy count applies. With a mark, the newest letter the mark matches is found and everything
        /// after it is unread.
        /// </summary>
        /// <param name="legacyReadCount">The old device-wide read count, used only when <paramref name="mark"/> is empty.</param>
        public static int Unread(string[] letters, string[] from, string mark, int legacyReadCount)
        {
            int n = letters == null ? 0 : letters.Length;
            if (n == 0) return 0;
            if (string.IsNullOrEmpty(mark))
            {
                if (legacyReadCount < 0) legacyReadCount = 0;
                // A count larger than this garden's list cannot belong to it.
                if (legacyReadCount > n) return n;
                return n - legacyReadCount;
            }
            for (int p = n - 1; p >= 0; p--)
            {
                if (MarkAt(letters, from, p) == mark) return n - 1 - p;
            }
            return n;
        }

        /// <summary>How many letters have been read: the list length minus <see cref="Unread"/>.</summary>
        public static int ReadCount(string[] letters, string[] from, string mark, int legacyReadCount)
        {
            int n = letters == null ? 0 : letters.Length;
            return n - Unread(letters, from, mark, legacyReadCount);
        }

        /// <summary>Same as <see cref="Mark"/>, as if the list ended at index <paramref name="end"/>.</summary>
        private static string MarkAt(string[] letters, string[] from, int end)
        {
            int start = end - Window + 1;
            if (start < 0) start = 0;
            var text = new StringBuilder();
            text.Append((end - start + 1).ToString(CultureInfo.InvariantCulture));
            for (int i = start; i <= end; i++)
            {
                text.Append('\u0002');
                text.Append(SenderAt(from, i));
                text.Append('\u0001');
                text.Append(letters[i] ?? "");
            }
            return Hash(text.ToString());
        }

        private static string SenderAt(string[] from, int index)
        {
            if (from == null || index >= from.Length) return "";
            return from[index] ?? "";
        }

        /// <summary>64-bit FNV-1a over the UTF-16 chars, as 16 lowercase hex digits.</summary>
        private static string Hash(string text)
        {
            ulong hash = FnvOffset;
            unchecked
            {
                for (int i = 0; i < text.Length; i++)
                {
                    hash ^= text[i];
                    hash *= FnvPrime;
                }
            }
            return hash.ToString("x16", CultureInfo.InvariantCulture);
        }
    }
}
