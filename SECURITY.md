# Security Policy

## Supported Versions

Security fixes and dependency updates are maintained for the latest stable minor release:

| Version | Supported |
| ------- | --------- |
| 1.0.x   | Yes       |
| < 1.0.0 | No        |

## Reporting a Vulnerability

We take the security of **Mengaji** and its users seriously. **Please do not open a public GitHub issue for security vulnerabilities.**

Instead, please report security issues privately using one of the following channels:

1. **GitHub Private Vulnerability Reporting (Preferred):** Navigate to the **Security** tab of this repository and select **Report a vulnerability**.
2. **Direct Contact:** Reach out to the maintainer via the developer contact listed on the [Google Play Store listing](https://play.google.com/store/apps/details?id=com.zantech.mengaji) or via GitHub profile [@fauzanabdulhakim](https://github.com/fauzanabdulhakim).

### What to Include in Your Report

To help us triage and remediate the issue quickly, please include:

- A clear description of the vulnerability and its potential impact.
- Affected components (Flutter mobile app, offline dataset installer, Google Drive backup, or self-hosted `backend/` gateway).
- Step-by-step reproduction instructions or a minimal proof of concept.
- Suggested remediation or patch, if available.

### Response Timeline

- **Acknowledgment:** Within 48 hours of receipt.
- **Initial Assessment:** Within 5 business days.
- **Fix & Disclosure:** Coordinated responsibly once a verified fix is released.

## Security Practices for Contributors

- **Never commit secrets:** Do not commit `android/key.properties`, `.jks`/`.keystore` files, `google-services.json`, `GoogleService-Info.plist`, `.env` files, or API keys.
- **Archive safety:** Any changes touching offline dataset extraction (`DatasetInstaller`) must preserve Zip-Slip path traversal validation and pass `test/data/services/zip_slip_security_test.dart`.
- **Transport security:** All network requests must use HTTPS by default.
