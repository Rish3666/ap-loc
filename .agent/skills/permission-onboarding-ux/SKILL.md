---
name: permission-onboarding-ux
description: Load when building or reviewing onboarding flows, permission explainers, and denied or permanently denied permission states.
---

# Permission Onboarding UX Checklist

- [ ] Explain **Precise location**, **Nearby Wi-Fi devices**, and **Background location** in plain language **before** invoking the system permission prompt.
- [ ] Explain *why* each permission is needed (matching campus Wi-Fi signals to buildings/floors, not GPS tracking outside campus).
- [ ] Explicitly handle **denied** (show Retry action explaining what stops working) and **permanently denied** (show calm instructions + Open Settings button).
- [ ] Keep onboarding strictly 3 focused pages: (1) What is shared, (2) Consent checkbox (required), (3) Permission explainer + Grant permissions button.
- [ ] Wire permission checks strictly through `PermissionService` (mock implementation in UI phase).
