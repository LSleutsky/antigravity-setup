# Rust

- Trace boundary parsing and fallible calls. Flag reachable inputs that can panic, silently drop errors, or leave partial state.
- Challenge unnecessary clones, heap allocations, and intermediate collections while accounting for ownership, lifetimes, evaluation order, and error propagation.
- Challenge new traits, generics, and type-level abstractions: verify multiple concrete implementations or a real test/public-API seam exist, and check required crate features.
- For `unsafe` code, identify the exact safety invariant and verify every caller upholds it; prefer a safe design when constraints allow.
- Trace shared state (`Arc`, locks, channels) across acquisition order, failure, and shutdown. Prove a feasible interleaving before claiming a race or deadlock.
