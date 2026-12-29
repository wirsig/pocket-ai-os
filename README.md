# Pocket AI OS — Starter

Native SwiftUI starter for an iPhone-first local AI workspace.

## First build

1. Create a **private** GitHub repository named `pocket-ai-os`.
2. Upload the contents of this folder to the repository root (not the enclosing ZIP folder).
3. Open **Actions** in GitHub and run **Build unsigned iOS IPA**.
4. Download the `PocketAI-unsigned-ipa` artifact from the completed workflow.
5. Import the IPA into your signing/installation tool.

The IPA is intentionally **unsigned**. The installation/signing tool must re-sign it with a certificate/profile suitable for your device.

## What is included

- SwiftUI dashboard with Chat, Code Studio and Agent tabs.
- A placeholder local-model manager (no model is bundled yet).
- A GitHub Actions workflow that builds an unsigned IPA on a macOS runner.
- XcodeGen project configuration, so no `.xcodeproj` needs to be maintained by hand.

## Notes

- The app currently has no inference engine. The next implementation step is integrating `llama.cpp` and adding a model download/import flow.
- Model files should be stored in the app's Application Support directory, not bundled into the IPA.
- The first build needs internet access to fetch GitHub Actions dependencies. The app itself is designed to work offline once its model is installed.
- Set your own unique bundle identifier in `project.yml` before your first installation if you want to avoid collisions with another app.
