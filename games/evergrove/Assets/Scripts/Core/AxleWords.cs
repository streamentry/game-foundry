namespace Evergrove.Core
{
    /// <summary>
    /// Vision run 20261129-0001, idea 5: the words a long-press on an axle end shows (not wired into play).
    /// Names the partner tile that one tap on this axle end turns with, by row and column counted from 1 at
    /// the top-left. Pure: null boards, cells off the board and cells that are not an axle end give an empty
    /// string and never throw. English only.
    /// </summary>
    public static class AxleWords
    {
        /// <summary>
        /// The caption for an axle end: "Turns with the tile in row R, column C.", where R and C locate the
        /// other axle end. Empty for a null board, a cell off the board, or a cell that is not A or B.
        /// </summary>
        public static string Caption(LinkedForkBoard board, int cell)
        {
            if (board == null || board.Board == null) return "";
            if (cell < 0 || cell >= board.Board.CellCount) return "";

            int partner;
            if (cell == board.A) partner = board.B;
            else if (cell == board.B) partner = board.A;
            else return "";

            int size = board.Board.Size;
            int row = partner / size + 1;
            int column = partner % size + 1;
            return "Turns with the tile in row " + row + ", column " + column + ".";
        }
    }
}
