# backend

Placeholder for the **Phase 2+** localization API service (planned stack: **FastAPI** or **Rust Axum**).

No server code exists in Phase 1. Future responsibilities:

- Ingest labeled Wi-Fi survey CSVs matching the schema in [`../data/README.md`](../data/README.md).
- Serve Strongest-AP lookup and optional k-NN fingerprint positioning endpoints for `mobile/` and `web/`.
- Keep raw campus Wi-Fi dumps out of version control and load them from secure storage/runtime paths.
