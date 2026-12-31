# React

- Trace every state value to its single owner. Challenge duplicated state that can be derived during render or read from existing router/query caches, while preserving drafts, resets, and intentional snapshots.
- For every proposed effect, identify the external resource, dependencies, and cleanup. Flag stale async responses, duplicate subscriptions, and state synchronization better handled in event handlers or render.
- Check component identity and keys for unintended state resets or stale state across route or item switches.
- Trace pending, error, empty, and retry states across reachable user flows, including double-submission and race conditions.
- Check server-side module state for cross-request leakage and HTML sinks for untrusted input. Reject memoization or render-optimization complexity without a concrete hot-path bottleneck.
