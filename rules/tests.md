# Tests

- Check that planned verification tests real invariants and failure modes, not mocked mirrors of the implementation. Identify what assertion would catch a real regression.
- Flag plans that weaken existing assertions, silently rewrite snapshots, or delete coverage without proving the behavior is covered elsewhere.
- Check async boundaries, timers, transactions, and cleanup so tests prove the real post-condition rather than timing luck.
- For UI flows, test through real user-visible behavior and preserve coverage of distinct failure paths when consolidating redundant test layers.
