using System;

namespace Evergrove.Core
{
    /// <summary>
    /// A branch-specific board orientation after each village choice.
    /// Endpoint positions and one immutable environmental landmark depend
    /// on the prior choice. Rotation preserves the underlying connection
    /// graph and its unique solution; it does not add a new puzzle topology.
    /// This is a limited deterministic system, NOT a full ecosystem simulation.
    /// </summary>
    public static class ReactiveWatercourses
    {
        // Zero is the unchanged control / legacy board; 1..3 represent
        // tree, bridge and meadow decisions from the previous chapter.
        public static Puzzle ForChapter(int chapter, int variant)
        {
            Puzzle source = PuzzleCatalog.Get(chapter);
            if (variant == 0) return source;
            if (variant < 1 || variant > 3 || chapter == 0)
                throw new ArgumentOutOfRangeException(nameof(variant));

            int turns = variant;
            RotateBoard(source, turns, out PipeKind[] transformedKinds, out int[] initial, out int[] solution);

            int chosenTile = -1;
            int offset = (chapter * 7 + variant * 5) % source.CellCount;
            for (int step = 0; step < source.CellCount; step++)
            {
                int candidate = (offset + step) % source.CellCount;
                if (transformedKinds[candidate] != PipeKind.End)
                {
                    chosenTile = candidate;
                    break;
                }
            }
            if (chosenTile < 0) throw new InvalidOperationException("Cannot anchor an endpoint-only board.");
            initial[chosenTile] = solution[chosenTile];
            return BuildBoard(source, variant, transformedKinds, initial, solution, chosenTile);
        }

        /// <summary>
        /// Vision run 20261129-2001, idea 1: the board ForChapter would build if the pin moved to
        /// CandidateAnchor. NOT wired; ForChapter is unchanged. Same name, rule text and solution as
        /// ForChapter. Every other tile starts where it did before, so a tile that was pinned by
        /// production goes back to its rotated start when the candidate differs.
        /// </summary>
        public static Puzzle CandidateBoard(int chapter, int variant)
        {
            int anchor = CandidateAnchor(chapter, variant);
            Puzzle source = PuzzleCatalog.Get(chapter);
            RotateBoard(source, variant, out PipeKind[] transformedKinds, out int[] initial, out int[] solution);
            initial[anchor] = solution[anchor];
            return BuildBoard(source, variant, transformedKinds, initial, solution, anchor);
        }

        private static readonly string[] RuleNames = { "", "Living roots", "Bridge foundation", "Wildflower sanctuary" };

        private static Puzzle BuildBoard(Puzzle source, int variant, PipeKind[] transformedKinds,
            int[] initial, int[] solution, int anchor)
        {
            char[] layout = new char[source.CellCount];
            for (int i = 0; i < layout.Length; i++)
                layout[i] = transformedKinds[i] == PipeKind.End ? 'E' :
                    transformedKinds[i] == PipeKind.Straight ? 'I' : 'L';
            return new Puzzle(
                source.Name + " · " + RuleNames[variant],
                new string(layout),
                initial,
                solution,
                anchor,
                RuleNames[variant] + " preserve one connection. That tile cannot rotate.");
        }

        /// <summary>
        /// Vision run 20261129-1601, idea 1: a candidate anchor rule, NOT wired into ForChapter.
        /// Moving the pin would change boards inside v4 saves and the matched-control boards, so it
        /// needs a founder decision. Same walk from the same offset as ForChapter, but it also skips
        /// tiles whose rotated start already equals the rotated solution, so the pin always saves
        /// at least one tap. Returns the cell index on the rotated board.
        /// </summary>
        public static int CandidateAnchor(int chapter, int variant)
        {
            if (chapter < 1 || chapter >= PuzzleCatalog.Count)
                throw new ArgumentOutOfRangeException(nameof(chapter));
            if (variant < 1 || variant > 3)
                throw new ArgumentOutOfRangeException(nameof(variant));

            Puzzle source = PuzzleCatalog.Get(chapter);
            RotateBoard(source, variant, out PipeKind[] kinds, out int[] initial, out int[] solution);
            int offset = (chapter * 7 + variant * 5) % source.CellCount;
            for (int step = 0; step < source.CellCount; step++)
            {
                int candidate = (offset + step) % source.CellCount;
                if (kinds[candidate] != PipeKind.End && initial[candidate] != solution[candidate])
                    return candidate;
            }
            throw new InvalidOperationException("No tile on this board saves a tap when pinned.");
        }

        // Rotates the source board clockwise by `turns` quarter turns, producing kinds, start and solution
        // orientations on the rotated grid. Shared by ForChapter and CandidateAnchor.
        private static void RotateBoard(Puzzle source, int turns,
            out PipeKind[] kinds, out int[] initial, out int[] solution)
        {
            int size = source.Size;
            kinds = new PipeKind[source.CellCount];
            initial = new int[source.CellCount];
            solution = new int[source.CellCount];
            for (int i = 0; i < source.CellCount; i++)
            {
                int row = i / size, column = i % size;
                for (int turn = 0; turn < turns; turn++)
                {
                    int formerRow = row;
                    row = column;
                    column = size - 1 - formerRow;
                }
                int newIndex = row * size + column;
                kinds[newIndex] = source.Kinds[i];
                initial[newIndex] = RotatedOrientation(source.Kinds[i], source.Initial[i], turns);
                solution[newIndex] = RotatedOrientation(source.Kinds[i], source.Solution[i], turns);
            }
        }

        private static int RotatedOrientation(PipeKind kind, int orientation, int turns)
        {
            for (int candidate = 1; candidate <= PipeRules.OrientationCount(kind); candidate++)
            {
                bool matches = true;
                for (int dir = 0; dir < 4; dir++)
                {
                    int from = (dir - turns + 4) % 4;
                    if (PipeRules.HasPort(kind, orientation, from) !=
                        PipeRules.HasPort(kind, candidate, dir))
                    {
                        matches = false;
                        break;
                    }
                }
                if (matches) return candidate;
            }
            throw new InvalidOperationException("Unable to rotate an authored channel.");
        }

        public static int VariantAfterChoice(VillageChoice decision)
        {
            int variant = (int)decision + 1;
            if (variant < 1 || variant > 3)
                throw new ArgumentOutOfRangeException(nameof(decision));
            return variant;
        }
    }
}
