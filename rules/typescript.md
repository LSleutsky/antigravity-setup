# TypeScript

- Trace every external input (network, storage, env, IPC, URL) to runtime validation. Flag casts, non-null assertions, index accesses, or narrowed types that a reachable runtime value can violate.
- Check whether fallback defaults or optional chaining mask a broken invariant instead of handling legitimate absence.
- Challenge duplicate types, wrapper layers, and speculative generics against the single source contract. Preserve inference, narrowing, and public API compatibility.
- Check active `tsconfig.json` strictness when a design relies on compiler guarantees or introduces suppressions.
