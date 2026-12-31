# Tokio

- Trace blocking I/O, heavy CPU work, and `std::sync::Mutex` guards across `.await` points to flag runtime starvation or deadlocks.
- Check task ownership (`JoinHandle`/`JoinSet`), bounded concurrency and channel limits, error propagation, timeouts, and graceful shutdown. For `select!` and timeouts, verify cancel safety and what work continues in the background.
- Verify retries cannot duplicate a non-idempotent side effect, and ensure libraries never build their own runtime or call `block_on`.
