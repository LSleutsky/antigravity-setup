# Tests

- Check that planned verification tests real invariants and failure modes at the public seam, not mocked mirrors of the implementation. Identify what assertion would catch a real regression.
- Check boundary mocks for mock drift: a mock that returns, throws, or writes shapes the real dependency cannot produce proves nothing; require mocks grounded in installed types, recorded fixtures, contract tests, or local stand-ins.
- Flag plans that weaken existing assertions, silently rewrite snapshots, or delete coverage without proving the behavior is covered elsewhere. When deepening or consolidating shallow modules, replace obsolete internal unit tests with interface-level behavior tests rather than layering both.
- Check async boundaries, timers, transactions, and cleanup so tests prove the real post-condition rather than timing luck.
- For UI flows, test through real user-visible behavior and preserve coverage of distinct failure paths when consolidating redundant test layers.
