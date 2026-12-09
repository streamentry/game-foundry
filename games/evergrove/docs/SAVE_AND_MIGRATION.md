# Evergrove — save contract, corruption handling and historical compatibility

**Source of truth:** [WorldModel.cs](../Assets/Scripts/Core/WorldModel.cs), [SaveJournal.cs](../Assets/Scripts/Core/SaveJournal.cs) and [WorldStore.cs](../Assets/Scripts/Unity/WorldStore.cs). **Current snapshot schema: v4**. Filename `evergrove-world-v2.json` intentionally persists for compatibility.

## 1. What is saved

```json
{
  "version": 4,
  "mode": "living",
  "round": 1,
  "solved": false,
  "rotations": [1, 2, 3, 4, 1, 2, 3, 4, 1],
  "previous": [],
  "choices": [0],
  "hintsUsed": 0,
  "boardVariant": 1,
  "lastSolvedVariant": 0,
  "hintStep": 0,
  "hintTile": -1
}
```

**The JSON above illustrates the field shape only, NOT a validated example board**; rotation values must match the selected chapter's cell count, pipe orientation domains and protected tile constraint or `TryRestore` rejects it. Never paste that illustrative object into a real saved-game fixture.

| Field | Meaning | Important invariant |
| --- | --- | --- |
| `version` | Snapshot schema version | Current **4**; v1/v2/v3 migrations recognized |
| `mode` | `living`, `puzzle` or `matched` | Strict match; `matched` requires v4 |
| `round` | Zero-based index of current chapter | 0..12; 12 means completed |
| `solved` | Current puzzle completed | Must equal independent `PipeRules.IsComplete` validation |
| `rotations` | Current puzzle orientation per tile | Length = current board cells (9/16), range and anchor valid; empty at completion |
| `previous` | Newest undo step (legacy mirror) | Equals the last `history` entry when history is non-empty; empty at completion. Older binaries read only this field |
| `history` | Optional, additive (EG-111; absent in older JSON reads as `[]`). Undo stack of up to **10** prior rotation boards for the current chapter, oldest first, flat | Length is a whole multiple of the board's cell count and ≤ 10 × cells; every entry is a valid orientation set; `[]` at completion. Absent `history` with a non-empty `previous` derives a one-step history. Only allowed in version 4 |
| `choices` | Ordered `ShadeTree=0, Bridge=1, Flowers=2` | Living: one choice per advanced chapter, length = round; PuzzleOnly: empty |
| `hintsUsed` | Number of actual helped tile corrections | First two clue stages do not increment it; nonnegative and bounded |
| `hintStep` | 0 idle; 1 row notice; 2 tile focus | Both preview stages preserve tile rotations and are saved |
| `hintTile` | Target tile index, -1 at idle | Must be currently wrong and not anchored whenever stage is 1 or 2 |
| `boardVariant` | Active puzzle geometry from prior choice | 0 base/legacy; 1 tree; 2 bridge; 3 flowers; 0 on first and completed chapter |
| `lastSolvedVariant` | Variant of previous completed board | Restores exact board on `ReconsiderLatestChoice` |
| `variantSchedule` | Optional, additive (v4; absent in older JSON reads as `[]`) | `matched` only: exactly 11 ints, each 1..3, the variants of boards 2..12. Must be `[]` in `living` and `puzzle` saves. `boardVariant` and `lastSolvedVariant` must equal the schedule entries for the current chapter |

**Critical distinction:** `round` indexes 0..11 active content; player-facing UI shows 1..12. Completed `round=12` has no grid or active puzzle, but the history stays.

## 2. Example valid state transitions (conceptual)

```text
New Living game: round=0, variant=0, choices=[]
Solve first stream: round=0, solved=true, variant=0, choices=[]
Preview tree, compare flowers, or close: same solved state; no save write
Confirm tree: round=1, solved=false, variant=1, lastSolvedVariant=0, choices=[0]
Solve second stream: round=1, solved=true, variant=1, choices=[0]
Choose flowers: round=2, solved=false, variant=3, lastSolvedVariant=1, choices=[0,2]
Reconsider on memory interlude:
  round=1, solved=true, variant=1, choices=[0] (same prior puzzle)
Choose bridge instead:
  round=2, solved=false, variant=2, choices=[0,1]
Final Living choice:
  round=12, solved=false, variant=0, rotations=[], choices.length=12
```

Reconsider also drops the reconsidered thing's `together` and `helped`/`helpedFrom` entries (vision run 20261128-1001), so no mark survives on an index beyond `choices` (which `ReadHelped` rejects on load).

PuzzleOnly advances after a win without a choice and always uses `boardVariant=0`. The on-screen memory interlude is **not** represented by an extra persisted enum: a kill/restart will resume chapter state, not necessarily replay the interlude.

**Choice previews (2026-11-26)** are also transient. `VillageChoicePreview` evaluates a detached copy; it is never the object sent to `WorldStore.Save`. Only an explicit confirmation mutates the live world and requests a save. Closing, comparing, Undo, reset or replacing the world must not commit an old preview. After a relaunch, the last saved solved board remains available for a fresh choice. The v4 schema and all migrations are unchanged.

## 3. Historical migrations and file path

| Original format | Load behavior | Non-negotiable |
| --- | --- | --- |
| v1 six-chapter PlayerPrefs prototype | Imports from `evergrove:unity:world:v1` if no valid JSON primary or backup; finished chapter 6 becomes the new 4×4 chapter 7, preserving six choices | Legacy key deleted only when new file saved successfully |
| v2 twelve-chapter local JSON | Reads active board **unchanged** as variant 0; after next committed Living choice, subsequent board uses new branch variant | No retroactive rotation of an in-progress puzzle |
| v3 historical JSON | Active ecological board is preserved exactly, with staged hint reset to idle | No retroactive reorientation |
| v4 current JSON | Persists current board, last choice, hint stage and target | Reject inconsistent, anchored or already-solved hint targets |
| Unknown/faulty data | Validated primary → `.bak` → `.tmp` fallback; if all existing slots fail validation, play is in-memory only until explicit reset | Never overwrite unreadable user files automatically; platform recovery remains unverified |

The save file lives under `Application.persistentDataPath/evergrove-world-v2.json`. `.bak` contains a previously valid primary and `.tmp` is a staged candidate, which can be recovered if both main slots are unusable. The schema is **v4**; renaming the historic filename without migration would orphan existing progress.

## 4. Progressive hint durability and visible save failures

`WorldModel.AdvanceGentleHint()` persists `hintStep` and `hintTile` in schema v4. Step 1 identifies a row; step 2 focuses an unanchored, incorrect tile; step 3 aligns that tile, increases `hintsUsed` and resets the staged hint. Player rotation, Undo, Restart and chapter advancement clear the hint. Migrating v1/v2/v3 retains the active board and resets staged help to idle. The Unity UI now shows a localized warning when `WorldStore.Save` returns false; this does **not** make all device writes crash-atomic or guarantee recovery.

## 5. Write, recovery and failure sequence

The recovery design uses [SaveJournal.cs](../Assets/Scripts/Core/SaveJournal.cs):

1. Reject invalid v4 JSON and refuse any write while `WorldStore.RecoveryBlocked` is set.
2. Write a complete `.tmp` candidate and revalidate it before publishing anything.
3. If the existing primary is valid, copy it to `.bak` and confirm the backup matches before replacing primary. **If neither primary nor backup validates but `.tmp` does, copy `.tmp` to backup before writing a new stage.** Never rotate corrupt bytes over the last valid copy.
4. Publish the validated stage to primary and revalidate it. Keep `.tmp` if publishing fails; delete it only after success.
5. On load, prefer valid primary, then valid backup, then valid `.tmp`. Do **not** copy recovered backup bytes over the primary during loading.
6. If files exist but none can be validated, leave them untouched; show the localized save warning, block future writes, and require an explicit two-step reset. The Unity UI now pins the warning **outside** scrollable content, reserves a safe-area viewport strip and updates it immediately on both failed and successful writes, rather than hiding the warning offscreen or leaving it visible after recovery. The pure-C# journal also rejects such a commit even if a caller bypasses the Unity guard. `WorldStore.Clear()` returns success/failure and UI does not claim success after a partial deletion.

**Visible reset edge case:** if a broken newer save is present but an older valid PlayerPrefs game imports at chapter 2 or later, the blocked-reset option is now available at **any** chapter, rather than only chapter one. Whether this is comprehensible and operable on an actual phone is still unverified.

**Limitations:** This is best-effort fault recovery, not proven mobile flash durability. `File.Copy` / `File.WriteAllText` cannot guarantee atomicity or a fully durable fsync across power loss. Recovered backup may omit the most recent move. A distinct in-game notice for recovered-but-older progress remains to be designed and verified. Saves are not encrypted or synchronized.

**Test scope:** [SaveJournalTests.cs](../Tests/SaveJournalTests.cs) adds pure-C# backup and staged recovery, 100 deterministic interruption/truncation simulations and 100 stage-only-last-valid recovery simulations. These are **not** 100 actual Android/iOS force-closes, filesystem permission/disk-full tests or `SAVE-001/002` verification; two-device testing remains mandatory.

Historical iOS Simulator recovery checks are recorded in [save-recovery QA](qa/ios-simulator-2026-11-23/save-recovery/README.md). They do not verify the 2026-11-26 preview changes or physical flash durability. The clipboard import repair below does not change this save journal.

## 6. Invariants and extra QA

The loader checks: recognized version, mode, chapter bounds, arrays present, choice history length, per-choice enumerations, current/previous orientations, solved/unsolved truth and variant consistency with the most recent chapter choice. This is basic **data integrity**, not malicious tamper resistance.

Manual fault-injection matrix:

| Scenario | Expected behavior / evidence |
| --- | --- |
| Kill after rotating tile | Resume same board variant and orientation, or identify a genuine write failure |
| Kill while inspecting an unconfirmed choice | Resume the saved solved board; no choice or next chapter has been added |
| Compare or close a preview; then Undo | Live state is unchanged until Undo; the stale preview cannot apply afterwards |
| Confirm an imported garden while a preview was open | Imported world wins; no selection from the replaced world can be committed |
| Kill immediately after confirming a tree | Choice exists once; next chapter variant 1 is stable |
| Kill during “memory moment” | History still saved; modal may not reappear (documented limitation) |
| Corrupt primary but valid backup | Recover backup without poisoning it; log potential loss of the most recent update; dedicated in-game recovered-progress notice remains pending |
| Corrupt all save slots | No automatic overwrite: block saving, retain unreadable files, warn visibly and require explicit reset |
| Simulate disk full/permission denied | Save failure surfaces in UI; verify actual behavior on phone and record failed attempts |
| Upgrade v1 completed prototype | Six choices preserved; unlocked chapter 7 is playable |
| Upgrade v2 mid-chapter | Exact in-progress base board remains unchanged until next choice |
| Reconsider variant 2 | Reopen prior solved variant board, not the unrotated source |
| PuzzleOnly after full run | Completed at round=12 without fabricated village choices |
| Change language | Must not mutate `WorldSnapshot` or `LocalPlaytest`, and vice versa |
| Use anchored tile | Mutator rejects tap; solver and restored snapshot honor fixed orientation |

## 7. Evolution policy

1. Only introduce a new `WorldSnapshot` version when a real schema/rule change requires it.
2. Keep explicit migration cases for every shipped historical version, including an old *partially solved* board.
3. Generate a unique test for new puzzle variants before persisting them.
4. Add round-trip, corruption, undo, reconsider, backup and power-loss regression tests; inspect platform storage behavior.
5. Document forward/backward compatibility of game upgrades and rollback; older binaries may **not** recognize v4 saves.
6. Never silently turn an old garden into a new topology merely because the code became more expressive.

## 8. Settings vs progress

World data persists to `Application.persistentDataPath`. Separate PlayerPrefs hold language override `evergrove:language-choice:v1`, sound preference, 2D/2.5D view, optional motion and the unconnected Cloudflare demo capability. Deleting/recreating a world should not be described as revoking that demo token or erasing all OS preferences. For privacy disclosures, note local-only world state and opt-in clipboard report separately.

## 9. Player-exportable garden file (format v1)

**Source of truth:** [GardenTransfer.cs](../Assets/Scripts/Core/GardenTransfer.cs), tested in [GardenTransferTests.cs](../Tests/GardenTransferTests.cs). The core only builds and parses text; it never reads the clock. The caller supplies `exportedAtUtc`.

### Envelope

```json
{"format":"mosselora-garden","formatVersion":1,"exportedAtUtc":"2026-11-23T09:00:00Z","checksumSha256":"<64 lowercase hex>","snapshot":{ ...WorldSnapshot... }}
```

| Field | Meaning |
| --- | --- |
| `format` | Must be exactly `mosselora-garden`. |
| `formatVersion` | Envelope version. Current **1**. Integer only. |
| `exportedAtUtc` | Caller-supplied timestamp string, at most 64 characters. Informational; not covered by the checksum. |
| `checksumSha256` | Lowercase SHA-256 hex of the UTF-8 bytes of the canonical `snapshot` text. |
| `snapshot` | The existing `WorldSnapshot` schema, field order identical to Unity `JsonUtility.ToJson`. |

The canonical snapshot text is produced by hand-written string building, so the same bytes come out in Unity and in the .NET 8 test project. Import parses the envelope with a strict minimal reader (no duplicate keys, no trailing content, depth limit 16).

### Import

`GardenTransfer.TryImport(text, out world, out error)` returns one of:

| Error | Cause |
| --- | --- |
| `Empty` | Null, empty or whitespace-only input. |
| `TooLarge` | More than **1 MB** (1,048,576 UTF-8 bytes). |
| `Malformed` | Not JSON, not an object, duplicate key, or missing `exportedAtUtc`/`checksumSha256`. |
| `WrongFormat` | Missing or different `format`; `formatVersion` missing, non-integer or below 1. |
| `UnsupportedFutureVersion` | `formatVersion` greater than 1. |
| `ChecksumMismatch` | Recomputed checksum differs from the stored one. |
| `InvalidSnapshot` | Snapshot missing, wrong JSON type, non-integer number, unknown key, or failing `WorldModel.TryRestore`. |

**Every snapshot field travels (fixed 2026-11-29, vision run 20261129-0801).** `riverReplays` (river stretches earned by replays after the story, checklist 41) was missing from the file's key list, writer and reader, so export → restore silently dropped those stretches. It is now written when non-zero (after `replaysPaid`) and read on import; a file without it imports with 0, and a zero-replay file is byte-identical to before. An older build rejects a file that carries `riverReplays` as `InvalidSnapshot` (unknown key), the existing "newer saves may not open in older versions" rule. `GardenFileFieldsTests` fails if any future `WorldSnapshot` field is left out of the key list or reader, and `GardenFileMemoryTests` checks that 51 worlds say the same things (journal, neighbours, wishes, postcard, almanac, memory shelf, river reaches) after export → import.

**A frozen file from 2026-11-29 must keep opening (vision run 20261129-1201).** `GoldenGardenFileTests` holds a 905-character garden file exported that day from a finished garden (choices, a reconsidered choice, together marks, nursery purchases, three river replays, the name "Kettle Lane"). Every build must import it with the same facts and re-export it byte for byte, and a one-character change must fail the checksum. If a format change is intended, the test fails and the change becomes a recorded decision here, with the old file still importing. `MigratedTruthTests` also restores 15 v1/v2/v3 saves (some advanced 1–3 chapters afterwards) and finds no journal, neighbour, postcard or almanac line naming anything the save doesn't hold (520 lines).

**What a garden file does not carry (vision run 20261209-2031).** Fourteen kinds of per-garden memory (thirteen at vision run 20261209-2031) live in device `PlayerPrefs`, not in the save or the garden file, so a garden restored on another device loses them: replay counts (and with them the map crown, I292, and grown size, I300), lifted mossy stones, season tales seen, wish thank-yous, neighbour milestone gifts, last-seen and first-seen days, return-hour counts, anniversary letters, night visitors seen, the dusk lantern read, the last water stream dealt to a replay, and which letters were read (`evergrove:letters-mark:<garden>`, vision run 20261210-0101; before it, a device-wide read count `evergrove:letters-read`, now only read as a fallback). `DeviceMemoryTests` lists each with what a restore loses, and fails if a new per-garden key appears or a listed one disappears. Moving any of them into the file is a save-schema decision for the founder; none was moved.

The player's copy (`GardenTransfer.ExportForPeople`) starts with one plain-language header line, `Mosselora garden file: [name, ]N stream(s) restored. Keep all of this text to bring the garden back.`, followed by the unchanged envelope; the header is outside the checksummed envelope and the format version stays 1. Import skips any text before the first `{` when that prefix is at most 300 characters and contains no `}`, and otherwise reports `Malformed` as before.

Gardens exported before EG-111 have no `history` key. Their checksum covers the pre-history text, so import also accepts that exact form when the parsed snapshot has no history; a snapshot carrying `history` must match the current text.

Errors are checked in that order. Import always goes through `WorldModel.TryRestore`, so every snapshot version that `TryRestore` accepts (v1, v2, v3, v4) imports and migrates to the current version on the next export.

**Copied garden-file whitespace repair (2026-11-26):** `GardenTransfer.Parser.TryParse` now skips standard JSON whitespace before parsing the opening object. A pasted garden-file envelope may begin or end with spaces, tabs, carriage returns or line feeds without losing the recorded choices, board rotations, focused hint or undo history. The new regression compares the re-exported imported state with the original. Checksum mismatches and trailing non-whitespace content remain rejected. (A leading non-breaking space was rejected until the chat-app repair below.) This changes clipboard garden-file import only; `SaveJournal` and primary/backup/staged recovery are unchanged.

**Chat-app paste repair (vision run 20261201-0001).** `TryImport` first imports the text exactly as before. Only if that fails with `Malformed` or `ChecksumMismatch` does it try repaired copies: copy A turns curly double quotes (U+201C/U+201D) into `"`, CRLF and lone CR into LF, U+00A0 and U+202F into spaces, and removes U+200B, U+200C, U+200D, U+2060 and U+FEFF; copy B also turns curly single quotes (U+2018/U+2019) into `'`, for a name with a straight apostrophe that an app curled. Each copy must still pass the checksum, so a repair can only bring back the exact garden that was exported; when no copy passes, the original error is reported. A name that really contains a curly quote keeps it (copy A leaves single quotes alone), and a curled file with any edited character is still refused. `PastedGardenFileTests` covers nine manglings restored and seven refusals. Whether real messaging apps alter garden files at all is **not measured**. The format version stays 1 and `SaveJournal` is unchanged.

### Versioning and compatibility promise

- Envelope `formatVersion` changes only when the envelope itself changes. A new reader must keep accepting every older envelope version.
- Snapshot versions follow the save-contract rules in sections 1 to 7. A snapshot that `TryRestore` rejects is never silently repaired.
- Older binaries that do not know a future `formatVersion` must refuse the file with `UnsupportedFutureVersion` rather than guessing.

### What the checksum does and does NOT do

- **Does:** detect accidental corruption, such as a truncated copy, a bit flip or a partial paste, of the snapshot text.
- **Does NOT:** provide tamper-proofing, authentication or anti-cheat. The algorithm is public, so anyone can edit a garden and recompute the checksum. A checksum-valid snapshot is still checked by `TryRestore`, so forged progress must also satisfy the puzzle rules, but it is not prevented.
- **Does NOT cover** `exportedAtUtc` or any other envelope field. Editing the timestamp still imports.

### Player UI (clipboard, unverified on device)

Settings contains a **Garden file** card (below the puzzle, never on the primary path):

- **Copy garden file** writes `GardenTransfer.ExportForPeople(world, UTC timestamp)` to `GUIUtility.systemCopyBuffer`, then shows "Garden file copied. Keep it somewhere safe."
- **Restore from garden file** reads the system clipboard and runs `TryImport`. A failure shows one plain-language message per error (empty, not a garden file, newer version, damaged, too large). Nothing is replaced on failure.
- A valid file is parsed into memory and waits for a second tap, **Confirm garden restore** ("This replaces your current garden."). Only then does the app replace the world and save it through `SaveWorld()` and `WorldStore`. Restore is hidden while an unreadable save blocks writes. The confirm card also lists both gardens from real save fields (`GardenCompare.Lines`: name, streams restored, things planted and bought, days played), plus "The file's garden is smaller than this phone's." when the file has fewer streams or things, or "The file matches this phone's garden: same name, streams, things and days." when both have at least one stream and all four facts agree (`GardenCompare.SameLine`, vision run 20261128-1801; equal facts do not prove identical gardens, so the line names only what it compared). English only.

The clipboard is the only transport. There is no file picker, share sheet, cloud sync or account. Ownership is not tamper-proof (see above). The dev-only QA tour step 14 copies, changes the garden, restores and asserts an exact match.

**Still unverified:** the macOS Development tour run is desktop evidence only. Clipboard behavior, large-text layout, VoiceOver/TalkBack reading order, paste from other apps, and iOS/Android clipboard permissions have not been checked on a device. The player-facing wording is machine-drafted and awaits native review.

### Evidence

The core test suite adds deterministic checks for round trips at start, mid-puzzle, hint focus, each chapter boundary, the completed 12-chapter run and PuzzleOnly. It also covers every error case, tampering, future versions, historical snapshot versions, the 1 MB boundary, and continued play after import matching the original. These are **pure C# tests only**, not Unity JsonUtility, device or file-system evidence.
