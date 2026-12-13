# den — cat care design exploration

Three interactive, static HTML/CSS/JavaScript prototypes for choosing an iOS 27 design direction. This is a design study, not the production app.

## Run

```sh
python3 -m http.server 4173 --bind 127.0.0.1
```

Open http://localhost:4173. No installation or build step is required.

## Product decisions

- Cat names, birthdays, photos and weight units belong in onboarding/settings. Sample profiles: Kaddu, 3 June 2026; Imli, 3 July 2026; kilograms.
- Cat-only households; multiple caregivers have equal care-editing access. Reminder preferences are individual.
- Feeding means observed eating, not merely putting food down or scheduled feeder dispensing.
- Editable routines group care steps, with explicit confirmation of supplements/medications and a route to exceptions.
- Maximum three reminder deliveries per occurrence per opted-in caregiver, including snoozed reminders.
- Clear routine voice actions save immediately and show a receipt with Undo and Review. Ambiguous observations and future care changes require review.
- Unknown-cat observations remain household observations; no invented diagnoses, consumed quantities, units or recovery.
- Health tracking includes short daily check-ins, photographs, weight and an eventual vet summary.

## Exploration scope

Playroom: warm, expressive, tactile. Still: white, editorial, restrained. Companion: quiet structure with playful moments. The same care requirements are explored through distinct interaction architectures: Playroom starts with cats and care tiles; Still uses a shared chronological journal and inline observations; Companion focuses on one next action and an anchored capture bar. Check-ins use a colourful stepper, a compact form, and a guided list respectively. Design variations are proposals, not approved specifications.

The prototype uses scripted voice examples, local sample state and simulated widget/notification surfaces. It does not record audio, run AI, send notifications, integrate a feeder, persist health data, or connect iCloud. Attached image previews remain in the browser session. Refresh resets sample state.

## Intended next step

Choose or combine a visual direction, refine interaction details, then validate native speech interpretation, widget actions, notification handling and multi-account sync on physical iPhones before building the production app.

## Reference interpretation

Bump is provisionally interpreted as Bump by amo (friends-on-a-map); the exact app is awaiting the user’s link. Playroom borrows its identity-first entry pattern, not location tracking. How We Feel informs expressive check-ins, Family tactile actions and readable receipts, Threads the shared journal, Hinge focused prompts, Arc Search the anchored capture entry, and Apple Fitness the hierarchy of immediate action versus deeper history. These are interpretations rather than screen copies.

## Concept comparison

`design/directions.png` is the initial visual study; `design/interaction-directions.png` explores the revised interaction architectures. Neither is an approved final specification. The code deliberately corrects generated dates, removes invented health claims and pre-completed checkmarks, uses simple monograms, and keeps useful controls consistent. Palette families, typography contrast, primary hierarchy, spacing, and action placement were checked against browser screenshots.

## Validation

Checked in the Codex in-app browser at 1360×1360 and 390×844: rendering and page identity, no horizontal overflow, no console warnings/errors, per-cat meal recording, routine completion → review → undo, unknown-cat stool capture, guided check-in, routine editing, unit selection and weight review, and the three-nudge preview limit. Native notifications, speech, sync, medical interpretation and physical-device behavior are not implemented or tested here.

## Refined direction (current default)

Selected from user feedback: Companion's next-action hierarchy, Playroom's quick care buttons, and Playroom's colourful step-by-step health check-in. The earlier studies remain available through **Compare original directions**.

- One primary care task; completing it reveals the next task.
- Cat avatars open profiles. Cat/box selection happens inside a quick action, not through a competing global filter.
- Food, litter and weight logs use short contextual sheets. Food logging does not imply supplements were given.
- Partial routine completion shows what remains per cat and disables already-recorded steps on the next pass.
- Clear saved actions expose Review and Undo. New weight logs update the cat profile with unit conversion.
- Native Liquid Glass is planned for the floating navigation and capture layer, using native tab bars/button styles and `GlassEffectContainer` for grouped custom elements where appropriate. Content and clinical observations remain solid and readable. The CSS blur is only a browser approximation, with reduced-transparency/contrast fallbacks; native optical behavior and haptics require device validation.
- Onboarding, photo identity, reminder timing, medication-specific review, concurrent caregiver edits, real voice accuracy, larger text, and interrupted/offline recovery still need dedicated native design passes.

Refinement verified in the in-app browser: routine progression and undo, single-cat meal logging, empty weight validation and profile update, partial-care completion without re-recording earlier steps, all three check-in questions, and no horizontal overflow at 390 px. No app console warnings/errors were observed.
