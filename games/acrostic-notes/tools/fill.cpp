// Exact letter fill for one full acrostic, by simulated annealing.
// stdin: line 1 = 26 letter counts; line 2 = seed n; then n lines "k w1 w2 ... wk" (candidate words per clue).
// stdout: n words, or nothing when no exact fill was found.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <iostream>
#include <random>
#include <string>
#include <unordered_map>
#include <vector>

int main() {
    std::array<int, 26> need{};
    for (int &v : need) std::cin >> v;
    unsigned seed;
    int n;
    std::cin >> seed >> n;
    struct Word { std::string text; std::array<int, 26> c{}; double bias; };
    std::vector<std::vector<Word>> pool(n);
    std::array<double, 26> supply{};
    for (auto &p : pool) {
        int k;
        std::cin >> k;
        p.resize(k);
        for (auto &w : p) {
            std::cin >> w.text >> w.bias;
            for (char ch : w.text) { w.c[ch - 'A']++; supply[ch - 'A']++; }
        }
    }
    std::array<double, 26> weight{};
    for (int i = 0; i < 26; i++) weight[i] = 1.0 + std::min(3.0, 60.0 / (1.0 + supply[i] / n));
    std::mt19937_64 rng(seed);
    std::array<unsigned long long, 26> mix{};
    for (auto &m : mix) m = rng() | 1;
    auto hash = [&](const std::array<int, 26> &c) {
        unsigned long long h = 0;
        for (int i = 0; i < 26; i++) h += mix[i] * (unsigned long long)c[i];
        return h;
    };
    std::vector<std::vector<unsigned long long>> keys(n);
    std::vector<std::unordered_multimap<unsigned long long, int>> at(n);
    for (int k = 0; k < n; k++)
        for (int x = 0; x < (int)pool[k].size(); x++) {
            keys[k].push_back(hash(pool[k][x].c));
            at[k].emplace(keys[k][x], x);
        }
    auto uniform = [&]() { return (rng() >> 11) * (1.0 / 9007199254740992.0); };
    for (int restart = 0; restart < 60; restart++) {
        std::vector<int> pick(n);
        std::array<int, 26> diff{};
        for (int i = 0; i < 26; i++) diff[i] = -need[i];
        for (int k = 0; k < n; k++) {
            pick[k] = rng() % pool[k].size();
            for (int i = 0; i < 26; i++) diff[i] += pool[k][pick[k]].c[i];
        }
        const long steps = 600000;
        long tried = 0;
        double heat = 2.5;
        const double cool = std::pow(0.25 / heat, 1.0 / steps);
        for (long step = 0; step < steps; step++, heat *= cool) {
            int k = rng() % n;
            int x = rng() % pool[k].size();
            const Word &from = pool[k][pick[k]], &to = pool[k][x];
            double delta = to.bias - from.bias;
            for (int i = 0; i < 26; i++) {
                int d = to.c[i] - from.c[i];
                if (d) delta += weight[i] * (std::abs(diff[i] + d) - std::abs(diff[i]));
            }
            if (delta > 0 && uniform() >= std::exp(-delta / heat)) continue;
            bool taken = false;
            for (int j = 0; j < n; j++)
                if (j != k && pool[j][pick[j]].text == to.text) { taken = true; break; }
            if (taken) continue;
            for (int i = 0; i < 26; i++) diff[i] += to.c[i] - from.c[i];
            pick[k] = x;
            int off = 0;
            for (int d : diff) off += std::abs(d);
            if (off && off <= 6 && step - tried > 300) {
                // Exchange any two words at once for an exact fit.
                tried = step;
                for (int i = 0; i < n && off; i++)
                    for (int j = i + 1; j < n && off; j++) {
                        std::array<int, 26> rest{};
                        bool possible = true;
                        for (int l = 0; l < 26 && possible; l++) {
                            rest[l] = pool[i][pick[i]].c[l] + pool[j][pick[j]].c[l] - diff[l];
                            possible = rest[l] >= 0;
                        }
                        if (!possible) continue;
                        const unsigned long long whole = hash(rest);
                        for (int a = 0; a < (int)pool[i].size() && off; a++) {
                            auto found = at[j].equal_range(whole - keys[i][a]);
                            for (auto it = found.first; it != found.second && off; ++it) {
                                const std::string &u = pool[i][a].text, &v = pool[j][it->second].text;
                                bool clash = u == v;
                                for (int m = 0; m < n && !clash; m++)
                                    clash = m != i && m != j && (pool[m][pick[m]].text == u || pool[m][pick[m]].text == v);
                                bool exact = !clash;
                                for (int l = 0; l < 26 && exact; l++)
                                    exact = pool[i][a].c[l] + pool[j][it->second].c[l] == rest[l];
                                if (exact) {
                                    pick[i] = a;
                                    pick[j] = it->second;
                                    diff.fill(0);
                                    off = 0;
                                }
                            }
                        }
                    }
            }
            if (!off) {
                for (int j = 0; j < n; j++) std::printf("%s\n", pool[j][pick[j]].text.c_str());
                return 0;
            }
        }
    }
    return 0;
}
