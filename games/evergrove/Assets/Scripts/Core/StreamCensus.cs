using System;
using System.Collections.Generic;

namespace Evergrove.Core
{
    /// <summary>How much deduction a uniquely solvable 4x4 water channel needs.</summary>
    public enum StreamDepth { Neighbour, OneTrial, Deeper }

    /// <summary>
    /// Pure census of every 4x4 Hamiltonian water channel. A layout is the 16-character
    /// string of end (E), straight (I) and corner (L) tiles in row-major order. Classification
    /// uses DeductionDepth's arc consistency: Neighbour when propagation alone settles every
    /// tile; OneTrial when tentatively fixing one orientation and propagating, repeated to a
    /// fixpoint, settles every tile; otherwise Deeper. Deterministic: no randomness, no clock.
    /// </summary>
    public static class StreamCensus
    {
        private const int Size = 4;
        private const int CellTotal = Size * Size;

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

        /// <summary>Every distinct 4x4 layout of a Hamiltonian path, sorted ordinal.</summary>
        public static string[] AllLayouts4x4()
        {
            var layouts = new HashSet<string>(StringComparer.Ordinal);
            var path = new int[CellTotal];
            var visited = new bool[CellTotal];
            for (int start = 0; start < CellTotal; start++)
            {
                path[0] = start;
                visited[start] = true;
                Extend(path, 1, visited, layouts);
                visited[start] = false;
            }
            var result = new string[layouts.Count];
            layouts.CopyTo(result);
            Array.Sort(result, StringComparer.Ordinal);
            return result;
        }

        /// <summary>Number of solutions of a layout with no anchor, counting up to stopAt.</summary>
        public static int SolutionCount(string layout, int stopAt = 2)
        {
            return PipeRules.CountSolutions(BuildPuzzle(layout), stopAt);
        }

        /// <summary>Classifies a layout that has exactly one solution.</summary>
        public static StreamDepth Classify(string layout)
        {
            Puzzle counted = BuildPuzzle(layout);
            if (PipeRules.CountSolutions(counted, 2) != 1)
                throw new ArgumentException("Layout must have exactly one solution.", nameof(layout));
            Puzzle puzzle = BuildSolvedPuzzle(layout);

            bool[][] candidates = DeductionDepth.Candidates(puzzle, false);
            if (Settled(puzzle, candidates)) return StreamDepth.Neighbour;

            ProbeToFixpoint(puzzle, candidates);
            return Settled(puzzle, candidates) ? StreamDepth.OneTrial : StreamDepth.Deeper;
        }

        public static Census Run()
        {
            string[] layouts = AllLayouts4x4();
            int unique = 0, neighbour = 0, oneTrial = 0, deeper = 0;
            foreach (string layout in layouts)
            {
                if (SolutionCount(layout, 2) != 1) continue;
                unique++;
                switch (Classify(layout))
                {
                    case StreamDepth.Neighbour: neighbour++; break;
                    case StreamDepth.OneTrial: oneTrial++; break;
                    default: deeper++; break;
                }
            }
            return new Census(layouts.Length, unique, neighbour, oneTrial, deeper);
        }

        /// <summary>Sorted unique layouts that are uniquely solvable and classified at depth.</summary>
        public static string[] LayoutsAt(StreamDepth depth)
        {
            var result = new List<string>();
            foreach (string layout in AllLayouts4x4())
            {
                if (SolutionCount(layout, 2) == 1 && Classify(layout) == depth) result.Add(layout);
            }
            return result.ToArray();
        }

        private static void Extend(int[] path, int length, bool[] visited, HashSet<string> layouts)
        {
            if (length == CellTotal)
            {
                layouts.Add(LayoutOf(path));
                return;
            }
            int last = path[length - 1];
            for (int d = 0; d < 4; d++)
            {
                int next = PipeRules.Neighbor(last, d, Size);
                if (next < 0 || visited[next]) continue;
                visited[next] = true;
                path[length] = next;
                Extend(path, length + 1, visited, layouts);
                visited[next] = false;
            }
        }

        private static string LayoutOf(int[] path)
        {
            var chars = new char[CellTotal];
            chars[path[0]] = 'E';
            chars[path[CellTotal - 1]] = 'E';
            for (int k = 1; k < CellTotal - 1; k++)
            {
                // Grid neighbours differ by +-1 (horizontal) or +-4 (vertical); equal steps mean straight.
                chars[path[k]] = path[k] - path[k - 1] == path[k + 1] - path[k] ? 'I' : 'L';
            }
            return new string(chars);
        }

        private static Puzzle BuildPuzzle(string layout)
        {
            var ones = new int[layout.Length];
            for (int i = 0; i < ones.Length; i++) ones[i] = 1;
            return new Puzzle("census", layout, ones, ones);
        }

        /// <summary>
        /// DeductionDepth checks its propagation against Solution, so the puzzle needs a real
        /// solution. The layout must be uniquely solvable; the first solution found is it.
        /// </summary>
        private static Puzzle BuildSolvedPuzzle(string layout)
        {
            Puzzle blank = BuildPuzzle(layout);
            var rotations = new int[blank.CellCount];
            if (!Descend(blank, rotations, 0))
                throw new InvalidOperationException("Layout has no solution.");
            return new Puzzle("census", layout, blank.Initial, rotations);
        }

        private static bool Descend(Puzzle puzzle, int[] rotations, int index)
        {
            if (index == puzzle.CellCount) return PipeRules.IsComplete(puzzle, rotations);
            for (int rotation = 1; rotation <= PipeRules.OrientationCount(puzzle.Kinds[index]); rotation++)
            {
                bool valid = true;
                for (int d = 0; valid && d < 4; d++)
                {
                    int j = PipeRules.Neighbor(index, d, puzzle.Size);
                    bool here = PipeRules.HasPort(puzzle.Kinds[index], rotation, d);
                    if (j < 0) valid = !here;
                    else if (j < index) valid = here == PipeRules.HasPort(puzzle.Kinds[j], rotations[j], (d + 2) % 4);
                }
                if (!valid) continue;
                rotations[index] = rotation;
                if (Descend(puzzle, rotations, index + 1)) return true;
                rotations[index] = 0;
            }
            return false;
        }

        /// <summary>
        /// One-tile probing from a given candidate state, on a copy: arc consistency, then each remaining
        /// orientation that leads to an empty tile is removed, repeated until nothing changes. Exposed so
        /// the probing step can be tested from states arc consistency alone has not settled.
        /// </summary>
        public static bool[][] Probe(Puzzle puzzle, bool[][] candidates)
        {
            if (puzzle == null) throw new ArgumentNullException(nameof(puzzle));
            if (candidates == null || candidates.Length != puzzle.CellCount)
                throw new ArgumentException("One candidate row per tile is required.", nameof(candidates));
            bool[][] result = Copy(candidates);
            if (!Propagate(puzzle, result))
                throw new InvalidOperationException("The starting candidates already contradict.");
            ProbeToFixpoint(puzzle, result);
            return result;
        }

        private static void ProbeToFixpoint(Puzzle puzzle, bool[][] candidates)
        {
            bool changed = true;
            while (changed)
            {
                changed = false;
                for (int cell = 0; cell < puzzle.CellCount; cell++)
                {
                    for (int r = 1; r < candidates[cell].Length; r++)
                    {
                        if (!candidates[cell][r] || CountTrue(candidates[cell]) <= 1) continue;
                        bool[][] trial = Copy(candidates);
                        for (int s = 1; s < trial[cell].Length; s++) trial[cell][s] = s == r;
                        if (Propagate(puzzle, trial)) continue;

                        candidates[cell][r] = false;
                        changed = true;
                        if (!Propagate(puzzle, candidates))
                            throw new InvalidOperationException("Probing emptied a tile of a uniquely solvable layout.");
                    }
                }
            }
        }

        /// <summary>Arc consistency. Returns false when some tile loses every orientation.</summary>
        private static bool Propagate(Puzzle puzzle, bool[][] candidates)
        {
            bool changed = true;
            while (changed)
            {
                changed = false;
                for (int i = 0; i < puzzle.CellCount; i++)
                {
                    for (int r = 1; r < candidates[i].Length; r++)
                    {
                        if (candidates[i][r] && !Supported(puzzle, candidates, i, r))
                        {
                            candidates[i][r] = false;
                            changed = true;
                        }
                    }
                }
            }
            for (int i = 0; i < puzzle.CellCount; i++)
            {
                if (CountTrue(candidates[i]) == 0) return false;
            }
            return true;
        }

        private static bool Supported(Puzzle puzzle, bool[][] candidates, int cell, int rotation)
        {
            for (int d = 0; d < 4; d++)
            {
                int other = PipeRules.Neighbor(cell, d, puzzle.Size);
                if (other < 0) continue;
                bool port = PipeRules.HasPort(puzzle.Kinds[cell], rotation, d);
                bool found = false;
                for (int s = 1; s < candidates[other].Length && !found; s++)
                {
                    if (candidates[other][s] &&
                        PipeRules.HasPort(puzzle.Kinds[other], s, (d + 2) % 4) == port) found = true;
                }
                if (!found) return false;
            }
            return true;
        }

        private static bool Settled(Puzzle puzzle, bool[][] candidates)
        {
            for (int i = 0; i < puzzle.CellCount; i++)
            {
                if (PipeRules.OrientationCount(puzzle.Kinds[i]) > 1 && CountTrue(candidates[i]) != 1) return false;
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
