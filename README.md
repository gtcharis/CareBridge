# CareBridge HIS — Cumulative CFML Batch 11 Overlay

Includes the cumulative Batch 08 (Pharmacy & Inventory), Batch 09 (Billing & Finance), Batch 10 (Referrals & Transfers), and Batch 11 (Reports & Audit) implementation files.

Overlay `legacy/wwwroot/` into the existing CareBridge project and copy the documentation files into `documentation/`. Restart the `carebridge-coldfusion` container. No SQL migration is required for Batch 11.

See `documentation/CFML_IMPLEMENTATION_BATCH_11.md` for scope and verification. This package is not a full project backup and has not been runtime-tested against your local instance.
