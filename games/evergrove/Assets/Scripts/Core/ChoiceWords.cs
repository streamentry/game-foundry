namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261129-0401, idea 5: the words a long-press on a village choice card shows. Holding the card
    /// that is previewed says it is the one shown below, so the press answers "which one is open?" in words.
    /// Pure: a null or blank name gives an empty string. The "Shown below." sentence is English only; every other
    /// language gets the trimmed name unchanged.
    /// </summary>
    public static class ChoiceWords
    {
        private const string ShownBelow = " Shown below.";

        public static string Caption(string name, bool previewing, bool english)
        {
            if (string.IsNullOrWhiteSpace(name)) return "";
            string trimmed = name.Trim();
            if (!previewing || !english) return trimmed;
            char last = trimmed[trimmed.Length - 1];
            string stop = last == '.' || last == '!' || last == '?' ? "" : ".";
            return trimmed + stop + ShownBelow;
        }
    }
}
