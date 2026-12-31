# TanStack Router and Start

- Trace path and search params through `validateSearch`, loader dependencies, direct URL loads, and back navigation.
- Verify authorization and input validation inside every `createServerFn` handler independently of `beforeLoad` route guards. Check that universal loaders never leak server-only code or secrets to the client.
- Check loader + query cache interactions for duplicate fetches, stale data after mutations, and avoid editing generated `routeTree.gen.ts`.
