using System;
using System.Collections.Generic;

namespace Evergrove.Core
{
    /// <summary>
    /// Pure census of every Hamiltonian water channel on a square board of size 3 to 6. A layout
    /// is the size*size string of end (E), straight (I) and corner (L) tiles in row-major order.
    /// This carries its own board model (kinds parsed from the layout, size passed in) and uses only
    /// PipeRules' size-independent port geometry (HasPort, Neighbor, OrientationCount). Classification
    /// follows StreamCensus: Neighbour when arc consistency settles every tile; OneTrial when one-tile
    /// probing to a fixpoint then settles every tile; otherwise Deeper. Deterministic: no randomness,
    /// no clock, no Unity.
    /// </summary>
    public static class StreamCensus5
    {
        private const int MinSize = 3;
        private const int MaxSize = 6;

        public readonly struct Census
        {
            public readonly int Layouts;
            public readonly int Unique;
            public readonly int Neighbour;
            public readonly int OneTrial;
            public readonly int Deeper;

            public Census(int layouts, int unique, int neighbour, int oneTrial, int deeper)
            {
                Layouts = layouts;
                Unique = unique;
                Neighbour = neighbour;
                OneTrial = oneTrial;
                Deeper = deeper;
            }
        }

        /// <summary>A parsed layout: the tile kinds in row-major order and the board width.</summary>
        private sealed class Board
        {
            public readonly PipeKind[] Kinds;
            public readonly int Size;

            public Board(PipeKind[] kinds, int size)
            {
                Kinds = kinds;
                Size = size;
            }
        }

        /// <summary>Every distinct layout of a Hamiltonian path on the size x size grid, sorted ordinal.</summary>
        public static string[] AllLayouts(int size)
        {
            ValidateSize(size);
            int cells = size * size;
            var layouts = new HashSet<string>(StringComparer.Ordinal);
            var path = new int[cells];
            var visited = new bool[cells];
            for (int start = 0; start < cells; start++)
            {
                path[0] = start;
                visited[start] = true;
                Extend(path, 1, size, visited, layouts);
                visited[start] = false;
            }
            var result = new string[layouts.Count];
            layouts.CopyTo(result);
            Array.Sort(result, StringComparer.Ordinal);
            return result;
        }

        /// <summary>Number of orientations (no anchor) that make a complete stream, counting up to stopAt.</summary>
        public static int SolutionCount(string layout, int size, int stopAt = 2)
        {
            ValidateSize(size);
            if (stopAt < 1) throw new ArgumentOutOfRangeException(nameof(stopAt));
            Board board = ParseBoard(layout, size);
            if (EndCount(board) != 2) return 0;
            var rotations = new int[board.Kinds.Length];
            int count = 0;
            Search(board, rotations, 0, stopAt, ref count);
            return count;
        }

        /// <summary>Classifies a layout that has exactly one solution.</summary>
        public static StreamDepth Classify(string layout, int size)
        {
            if (SolutionCount(layout, size, 2) != 1)
                throw new ArgumentException("Layout must have exactly one solution.", nameof(layout));
            Board board = ParseBoard(layout, size);

            bool[][] candidates = InitialCandidates(board);
            if (!Propagate(board, candidates))
                throw new InvalidOperationException("A uniquely solvable layout emptied a tile by propagation.");
            if (Settled(board, candidates)) return StreamDepth.Neighbour;

            ProbeToFixpoint(board, candidates);
            return Settled(board, candidates) ? StreamDepth.OneTrial : StreamDepth.Deeper;
        }

        public static Census Run(int size)
        {
            string[] layouts = AllLayouts(size);
            int unique = 0, neighbour = 0, oneTrial = 0, deeper = 0;
            foreach (string layout in layouts)
            {
                if (SolutionCount(layout, size, 2) != 1) continue;
                unique++;
                switch (Classify(layout, size))
                {
                    case StreamDepth.Neighbour: neighbour++; break;
                    case StreamDepth.OneTrial: oneTrial++; break;
                    default: deeper++; break;
                }
            }
            return new Census(layouts.Length, unique, neighbour, oneTrial, deeper);
        }

        /// <summary>Sorted unique layouts on the size x size grid that are classified at depth.</summary>
        public static string[] LayoutsAt(int size, StreamDepth depth)
        {
            var result = new List<string>();
            foreach (string layout in AllLayouts(size))
            {
                if (SolutionCount(layout, size, 2) == 1 && Classify(layout, size) == depth) result.Add(layout);
            }
            return result.ToArray();
        }

        private static void ValidateSize(int size)
        {
            if (size < MinSize || size > MaxSize)
                throw new ArgumentOutOfRangeException(nameof(size), "Board size must be from 3 to 6.");
        }

        private static Board ParseBoard(string layout, int size)
        {
            if (layout == null) throw new ArgumentNullException(nameof(layout));
            if (layout.Length != size * size)
                throw new ArgumentException("Layout must have size*size tiles.", nameof(layout));
            var kinds = new PipeKind[layout.Length];
            for (int i = 0; i < kinds.Length; i++)
            {
                switch (layout[i])
                {
                    case 'E': kinds[i] = PipeKind.End; break;
                    case 'I': kinds[i] = PipeKind.Straight; break;
                    case 'L': kinds[i] = PipeKind.Corner; break;
                    default: throw new ArgumentException("Unknown water channel.", nameof(layout));
                }
            }
            return new Board(kinds, size);
        }

        private static int EndCount(Board board)
        {
            int ends = 0;
            foreach (PipeKind kind in board.Kinds)
                if (kind == PipeKind.End) ends++;
            return ends;
        }

        private static void Extend(int[] path, int length, int size, bool[] visited, HashSet<string> layouts)
        {
            if (length == path.Length)
            {
                layouts.Add(LayoutOf(path, size));
                return;
            }
            int last = path[length - 1];
            for (int d = 0; d < 4; d++)
            {
                int next = PipeRules.Neighbor(last, d, size);
                if (next < 0 || visited[next]) continue;
                visited[next] = true;
                path[length] = next;
                Extend(path, length + 1, size, visited, layouts);
                visited[next] = false;
            }
        }

        private static string LayoutOf(int[] path, int size)
        {
            var chars = new char[path.Length];
            chars[path[0]] = 'E';
            chars[path[path.Length - 1]] = 'E';
            for (int k = 1; k < path.Length - 1; k++)
            {
                // Grid neighbours differ by +-1 (horizontal) or +-size (vertical); equal steps mean straight.
                chars[path[k]] = path[k] - path[k - 1] == path[k + 1] - path[k] ? 'I' : 'L';
            }
            return new string(chars);
        }

        private static void Search(Board board, int[] rotations, int index, int stopAt, ref int count)
        {
            if (count >= stopAt) return;
            if (index == board.Kinds.Length)
            {
                if (IsStream(board, rotations)) count++;
                return;
            }
            for (int rotation = 1; rotation <= PipeRules.OrientationCount(board.Kinds[index]); rotation++)
            {
                if (!FitsEarlier(board, rotations, index, rotation)) continue;
                rotations[index] = rotation;
                Search(board, rotations, index + 1, stopAt, ref count);
                rotations[index] = 0;
                if (count >= stopAt) return;
            }
        }

        /// <summary>Edge rule against the board edge and the already placed left and up neighbours.</summary>
        private static bool FitsEarlier(Board board, int[] rotations, int index, int rotation)
        {
            for (int d = 0; d < 4; d++)
            {
                int j = PipeRules.Neighbor(index, d, board.Size);
                bool here = PipeRules.HasPort(board.Kinds[index], rotation, d);
                if (j < 0)
                {
                    if (here) return false;
                }
                else if (j < index && here != PipeRules.HasPort(board.Kinds[j], rotations[j], (d + 2) % 4))
                {
                    return false;
                }
            }
            return true;
        }

        /// <summary>
        /// Every port is matched (checked during the search) and every tile is reached from the first
        /// end by following matched ports. Two ends are required, as in PipeRules.IsComplete.
        /// </summary>
        private static bool IsStream(Board board, int[] rotations)
        {
            int source = Array.IndexOf(board.Kinds, PipeKind.End);
            var seen = new bool[board.Kinds.Length];
            var pending = new Stack<int>();
            pending.Push(source);
            int reached = 0;
            while (pending.Count > 0)
            {
                int i = pending.Pop();
                if (seen[i]) continue;
                seen[i] = true;
                reached++;
                for (int d = 0; d < 4; d++)
                {
                    int j = PipeRules.Neighbor(i, d, board.Size);
                    if (j >= 0 && !seen[j] &&
                        PipeRules.HasPort(board.Kinds[i], rotations[i], d) &&
                        PipeRules.HasPort(board.Kinds[j], rotations[j], (d + 2) % 4))
                        pending.Push(j);
                }
            }
            return reached == board.Kinds.Length;
        }

        private static bool[][] InitialCandidates(Board board)
        {
            var candidates = new bool[board.Kinds.Length][];
            for (int i = 0; i < board.Kinds.Length; i++)
            {
                int orientations = PipeRules.OrientationCount(board.Kinds[i]);
                candidates[i] = new bool[orientations + 1];
                for (int r = 1; r <= orientations; r++)
                {
                    bool edgeFree = true;
                    for (int d = 0; d < 4 && edgeFree; d++)
                    {
                        if (PipeRules.Neighbor(i, d, board.Size) < 0 &&
                            PipeRules.HasPort(board.Kinds[i], r, d)) edgeFree = false;
                    }
                    candidates[i][r] = edgeFree;
                }
            }
            return candidates;
        }

        /// <summary>
        /// Probes each remaining orientation on a copy: fixing it and propagating to a contradiction
        /// removes it. Repeated to a fixpoint. Throws if a removal empties a tile.
        /// </summary>
        private static void ProbeToFixpoint(Board board, bool[][] candidates)
        {
            bool changed = true;
            while (changed)
            {
                changed = false;
                for (int cell = 0; cell < candidates.Length; cell++)
                {
                    for (int r = 1; r < candidates[cell].Length; r++)
                    {
                        if (!candidates[cell][r] || CountTrue(candidates[cell]) <= 1) continue;
                        bool[][] trial = Copy(candidates);
                        for (int s = 1; s < trial[cell].Length; s++) trial[cell][s] = s == r;
                        if (Propagate(board, trial)) continue;

                        candidates[cell][r] = false;
                        changed = true;
                        if (!Propagate(board, candidates))
                            throw new InvalidOperationException("Probing emptied a tile of a uniquely solvable layout.");
                    }
                }
            }
        }

        /// <summary>Arc consistency. Returns false when some tile loses every orientation.</summary>
        private static bool Propagate(Board board, bool[][] candidates)
        {
            bool changed = true;
            while (changed)
            {
                changed = false;
                for (int i = 0; i < candidates.Length; i++)
                {
                    for (int r = 1; r < candidates[i].Length; r++)
                    {
                        if (candidates[i][r] && !Supported(board, candidates, i, r))
                        {
                            candidates[i][r] = false;
                            changed = true;
                        }
                    }
                }
            }
            for (int i = 0; i < candidates.Length; i++)
            {
                if (CountTrue(candidates[i]) == 0) return false;
            }
            return true;
        }

        private static bool Supported(Board board, bool[][] candidates, int cell, int rotation)
        {
            for (int d = 0; d < 4; d++)
            {
                int other = PipeRules.Neighbor(cell, d, board.Size);
                if (other < 0) continue;
                bool port = PipeRules.HasPort(board.Kinds[cell], rotation, d);
                bool found = false;
                for (int s = 1; s < candidates[other].Length && !found; s++)
                {
                    if (candidates[other][s] &&
                        PipeRules.HasPort(board.Kinds[other], s, (d + 2) % 4) == port) found = true;
                }
                if (!found) return false;
            }
            return true;
        }

        private static bool Settled(Board board, bool[][] candidates)
        {
            for (int i = 0; i < candidates.Length; i++)
            {
                if (PipeRules.OrientationCount(board.Kinds[i]) > 1 && CountTrue(candidates[i]) != 1) return false;
            }
            return true;
        }

        private static bool[][] Copy(bool[][] source)
        {
            var copy = new bool[source.Length][];
            for (int i = 0; i < source.Length; i++) copy[i] = (bool[])source[i].Clone();
            return copy;
        }

        private static int CountTrue(bool[] values)
        {
            int count = 0;
            for (int r = 1; r < values.Length; r++)
            {
                if (values[r]) count++;
            }
            return count;
        }
    }
}
