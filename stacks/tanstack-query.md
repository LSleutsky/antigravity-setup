# TanStack Query

- Verify query keys include every input that changes the result, including user or tenant scope. Trace writes and invalidations to the narrowest affected cache entries.
- Trace overlapping mutations, optimistic updates, rollback paths, and awaited invalidation so pending and stale states stay consistent.
- Challenge duplicate local state or manual fetches when existing query cache entries already own the data. On React Native, verify `focusManager` and `onlineManager` wiring before relying on focus/reconnect refetches.
