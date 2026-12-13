# den · native iOS app

Open `Den.xcodeproj`, select the **Den** scheme, and run on an iOS 27 simulator with Xcode 27. For an iPhone, select your Apple development team for the app and widget targets first. Regenerate the project after target changes with `xcodegen generate --spec ios/project.yml` from the repository root.

## Current design pass

- A documented design system now centralizes semantic color, a compact type scale, spacing, radii, elevation, motion, cards, trays, choices, rows, and native-glass actions. Calm baby pink is the primary action surface; deep berry is reserved for contrast. Gabarito supplies only the display voice while SF remains the interface face.
- Native SwiftUI Today, Cats, History, and Voice tabs; system Liquid Glass tab bar, toolbar controls, and primary actions. Voice opens as a full tab page like the other destinations, while external capture shortcuts can still open a sheet; the bottom accessory appears only for saved-update review and undo.
- Editable onboarding, cats, units, and daily/weekly/one-off routines.
- Today leads with a compact daily briefing: a time-aware greeting, confirmed meal evidence and up to three named care priorities in complete sentences. It describes only unfinished steps for the relevant cats, names medication and health concerns, and separates missing confirmations from upcoming care with times. The date header is removed; compact cat shortcuts retain the latest meal time and explicitly date older meals.
- Explicit per-cat care selection; eating and supplements are independent. Meal and litter logs can update explicitly selected known routine steps.
- Batch receipts and undo, retaining prior care. Partial completion opens with no new steps selected.
- Guided check-ins with distinct choices, a review, photos, and saved drafts; exact, approximate or unknown issue onset, with stopped follow-up preserved in history.
- Day-grouped history with filters, readable records before editing, time/weight/note corrections, and a vet-note preview before sharing.
- Local persistent care history, weight charts, observational health check-ins, photos and imported documents, and text export for vet preparation.
- Local notifications with up to three nudges per occurrence. Medication reminders open a review screen. Late completion retains the intended occurrence and records the actual completion time.
- On-device speech capture and Foundation Models structured interpretation, with a typed-note fallback when unavailable. Interpreted observations require review; a small set of unambiguous meal phrases saves directly with undo. Other interpreted food/litter statements remain observations until occurrence matching can be reliably reviewed.
- Home/Lock Screen widget shortcuts opening the relevant log flow, plus an App Shortcut to capture an update.

## Current boundaries

The daily briefing is generated locally using rules, so it updates immediately after logging, correction or undo and rolls over with the day. It does not require Apple Intelligence. [The copy system](Design/Daily-briefing-copy.md) defines the voice, sentence patterns, priority rules and edge cases. It distinguishes missing confirmations, skipped care and recorded meals; as-needed medicines are not presented as scheduled doses. Check-in times appear only when reminders are enabled. A three-mention limit and a 44-word target keep busy days compact, with a “More care below” cue for omitted details. The existing Foundation Models integrations remain limited to capture and label interpretation. Twenty-one tests cover the briefing and its supporting record behavior (51 tests total).

This is a first native implementation, not a release-ready shared household app. Records are local to the device. CloudKit household invitations, equal-access collaboration, cross-device conflict handling, and caregiver attribution still need implementation. Widget buttons currently open the app; they do not yet record directly or display shared status. Reminder scheduling uses a rolling seven-day window, refreshed when the app opens or care changes; longer unattended scheduling needs further work. Daily health-check-in reminders are configurable in Settings. Partner notification preferences await shared households.

Speech and Foundation Models integration must be validated on a supported physical iPhone with the on-device model available. Simulator checks cannot establish recognition or extraction quality. Voice parsing preserves original words and never changes medication instructions or diagnoses a condition. Public onboarding still needs generic defaults instead of this household’s prefilled setup. The app icon and final accessibility/device-size polish remain release work.

## Verification

The `DenTests` target covers persistence, duplicate routine completion, partial completion and undo, day boundaries, late notification timestamps, unknown-cat observations, corrupt-file preservation, weight conversion, missing check-ins and repeat scheduling.

Sixteen data-integrity tests pass, including legacy health migration, separate concern timelines, and duplicate medication doses. Additional checks cover eating-only reconciliation, supplement-only care not claiming eating, and whole-batch undo. The simulator smoke check verified a both-cat meal updates last-ate evidence and only two eating steps, a reopened tray leaves four supplement steps unselected, and Undo restores the prior state. Today was inspected at the largest accessibility text size and in dark mode; the capture control uses a shorter label and bounded type size in its fixed-height system accessory, with a complete accessibility label. Content remains scalable. This is not a full VoiceOver or multi-device accessibility certification.

See `Design/Experience-review.md` for the screen-by-screen critique, design rationale, implemented scope and remaining work. No real care events should be inferred from simulator test records.

Local JSON lives in the app container’s Application Support/den directory. Attachments stay in that directory. Local writes are atomic and use file protection; unreadable storage is preserved instead of overwritten.

## iPhone testing and OTA updates

The iPhone 16 uses an Apple Personal Team. Set its ID in `DEN_TEAM_ID` and the iPhone's device ID in `DEN_DEVICE_ID`. In Xcode 27, open **Device Hub**, click **+**, and choose **Pair Nearby Device…** to pair it wirelessly; the older **Connect via network/IP address** menu is no longer part of this workflow. Alternatively, pair it using USB in Device Hub. Developer Mode must be enabled, and both devices must be on the same IPv6-enabled Wi-Fi network. Once Device Hub shows the phone under Available, it can receive development builds over Wi-Fi while unlocked. From the repository root, run:

```sh
./ios/scripts/install-on-iphone.sh
```

The script regenerates the project, signs the app and widget, installs over the existing `app.den.care` app by USB or local Wi-Fi, and launches it. It never uninstalls the app; keeping the identifier preserves the local care database through updates. Override `DEN_DEVICE_ID` and `DEN_TEAM_ID` for another device/team. Use `--check` to test reachability without building and `--no-launch` to install without opening the app. Back up important care records before relying on a development build.

Codex's project rule treats changes to shipped Swift code, app resources, the widget, entitlements, dependencies, or Xcode project configuration as significant. After relevant checks pass, it runs the installer before handing the work back. Documentation-only, test-only, web-prototype, and unfinished changes do not trigger a device update. If the phone is offline, Codex reports that delivery is pending instead of claiming it was installed.

Free Personal Team provisioning expires after seven days: rebuild/reinstall using the script to renew. This is local-network OTA from this Mac, not internet-wide distribution. Automatic delivery when the Mac and phone are on different networks requires TestFlight and a paid Apple Developer Program membership. CloudKit household sharing also requires paid capabilities. This build does not offer a pretend partner invitation.

The new care flows are under Today → Care plan and each cat’s profile: independent health concerns with linked check-ins and observations, medication courses with given/skipped logging and dose history, vet visits/vaccinations with questions and outcomes, and categorized documents with preview and sharing. Medication and visit reminders open their details for review. Local reminder requests are bounded by iOS’s pending-request limit; the earliest 60 are queued.

Device installation verified on 18 September 2026. The signed app and widget pass codesign verification, the profile includes the connected iPhone 16, and this profile expires on 25 September 2026 at 08:09 IST. First launch requires trusting the development profile in iPhone Settings → General → VPN & Device Management. The initial automatic launch was blocked pending that device-side trust.

Wireless delivery was rechecked on 19 September 2026 with Xcode 27 and iOS 27. A fresh USB pairing is healthy, Developer Mode and developer services are available, and USB build/install/launch succeeds, but CoreDevice returns to `unavailable` as soon as the cable is removed. The Mac and phone can reach each other on the same IPv4/IPv6 network, so the remaining failure is Xcode 27 Device Hub's wireless pairing/tunnel rather than the build or signing setup. Until Device Hub successfully completes **Pair Nearby Device…**, use the same installer over USB; do not claim an OTA delivery succeeded.

## Label and prescription scanning

Medication setup now offers camera scanning, Photos, and PDF/image import. Apple Vision reads text on device; Foundation Models organizes products and accepts the source images too when the system model advertises vision support. Multiple prescription medicines are offered individually for review. Name, strength and form remain editable; prescription directions and dose amount/unit only prefill when grounded in the recognized source text. Medicine packaging never supplies a patient-specific default dose. The dose unit picker adapts to the medicine form, while the schedule remains an explicit user choice.

Meal logging can scan a food label into its details. A separate **Food & diet** flow (Care plan or each cat’s profile) records dated introductions, switches, transitions and stops, including previous food and notes. These records persist in food history and general History, support correction/undo, and never claim that a cat ate or complete feeding steps.

Images are processed locally, limited to 25 MB and six PDF/camera pages. The reviewed fields and recognized source text are saved; scan originals are not retained as document attachments. If Apple Intelligence is unavailable, extraction fails, or a document is too long, readable OCR text remains available for manual entry. Blurry or unreadable scans show a retry/manual-entry message.

Verified: 26 tests pass, including printed-label OCR, unsupported input, decimal/strength safeguards, legacy course decoding, and diet history persistence/undo without eating claims. Simulator review covers the medication/prescription capture entry and food flows. Physical-camera quality, handwriting and Foundation Models extraction accuracy still need validation on an Apple Intelligence-capable iPhone.
