# Next.js (App Router)

- Trace data across Server and Client Component boundaries. Check serialized props, client bundle leaks, and cache keys (`'use cache'`, `revalidateTag`) for user- or tenant-specific data.
- Verify authentication, authorization, and input validation inside every Server Action and Route Handler, including direct invocation outside the UI.
- Challenge duplicate client fetches, caches, and client state when Server Components or existing loaders already own the data. Verify caching and invalidation semantics against the installed Next.js version.
