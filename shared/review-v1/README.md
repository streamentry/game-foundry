# Repeat-player review gate v1

This standalone Godot harness makes no network or native calls. Run `cd shared/review-v1 && godot --headless --script test_gate.gd`. Check for script errors as well as exit status. Vendor review_gate.gd into each participating project with provenance after validating its completion event. Never load through a parent directory at runtime.

1. Use one gate per suite on the main thread. Restore once from private local storage, passing an empty dictionary only on a verified first install. Keep counts as integers. Disable the gate on corrupt data. Do not roll back the attempt budget with gameplay saves.
2. After a meaningful round is saved, call completed with the suite's persistent increasing completion count, the local calendar date converted to an integer day ordinal, and a synchronous atomic save callback. Count both wins and losses. Never replay old completion events on launch.
3. At the first natural pause call reserve with the day ordinal, a positive monotonic release ID stable across rebuilds of the same public version, a safe-idle flag and the same save callback. Consume with false on interruptions, backgrounding, new play, permissions, child or sensitive contexts, or unsupported channels. Never queue a deferred popup.
4. Only a true reservation permits one system API call. Suppression, failure and dismissal all consume the attempt. No custom prompts, filtering or incentives. Use a separate Unity implementation with equivalent test cases.

The callback must return true only after a durable atomic replacement. Keep one writer. A failed write must not invoke the native API. Native adapters, storage integration and device verification remain pending.
