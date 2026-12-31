# SQLx

- Check parameter binding (never string interpolation), expected row counts (`fetch_one` vs `fetch_optional`), and missing-row handling. Trace authorization and tenant scope into every query.
- Verify related writes share one transaction and roll back atomically on failure. Flag N+1 queries inside loops, unbounded `fetch_all` lists, and redundant connection pools.
- Check schema changes against append-only migrations and any checked-in offline `.sqlx/` metadata required by CI.
