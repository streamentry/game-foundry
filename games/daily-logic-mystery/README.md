# Daily Logic Mystery — The Casebook

A small collection of quiet mysteries for adults who enjoy deduction. Twelve introductory three-person cases and twelve four-person case files with original premises, named evidence groups, and cross-category clues. Each case has exactly one solution among the possible one-to-one assignments. No time pressure, advertising or accounts.

Each case is a logic grid: people by one option from each of two tables. Tap a square once to rule it out in pencil, and again to confirm it. Confirmed squares draw as violet ticks; ruled-out squares as red-pencil crosses. With Auto-cross on (the default, in the menu), a confirmed square also shows the rest of its row and column as ruled out; those derived marks are not saved. Tap a clue to strike it off once you have used it; it fades out, then sinks below the open clues, still readable and muted (instant with Reduce motion). Open clues stay in number order. The clue list is a fixed-height panel about four clue rows tall, with the next clue peeking to show it scrolls; four-clue three-person files fit without scrolling, and wrapped clues take up more of the panel. Check reports how many confirmed squares disagree with the clues, without naming them. Hint names one clue or one forced square and explains why; it never fills in an answer.

Casebook saves each case independently, including confirmed squares, pencil notes, struck clues and closed files. Today's case resumes a deterministic UTC-date four-person file from the fixed pack. Next case finds an unsolved file. Reduce motion, Auto-cross, sound, vibration, Larger text and High contrast are kept in the menu.

The content is original text, not a crime narrative or a claim of unique linguistic interpretation. Difficulty and story quality require target-player tests. No endless daily-content promise.

## Run
```bash
godot --headless --path games/daily-logic-mystery --editor --import --quit
godot --headless --path games/daily-logic-mystery --script res://tests/test_rules.gd
godot --headless --path games/daily-logic-mystery --script res://tests/test_scene.gd
godot --path games/daily-logic-mystery
```

Actual real-phone layout, accessibility, preference, retention, organic acquisition and commercial performance remain unverified. Not release approval.
