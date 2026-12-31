# Security

- Trace the caller and resource through every read and write path. Verify server-side authentication, authorization, and tenant or ownership checks, including indirect and batch access.
- Check which layer verifies sessions or tokens before use, including signature, algorithm, expiry, issuer, and audience checks.
- For cookie-authenticated mutations, check cookie scope, transport flags, and CSRF defenses. Trace secrets and PII to ensure they never leak into URLs, logs, browser storage, caches, or client payloads.
- For OAuth, trace state binding, callback validation, and PKCE. For passkeys/WebAuthn, verify challenge binding and relying-party checks in the actual verification path.
- Trace user-controlled redirects and outbound server fetches through URL parsing and redirect chains to establish reachable destinations (open redirect / SSRF).
- Verify password hashing, cryptographic randomness, constant-time secret comparison, and observable error responses against account enumeration or bypasses.
