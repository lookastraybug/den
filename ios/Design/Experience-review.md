# den: experience reset

## What the app is for

A caregiver opens den with a question, not a desire to maintain a database. The three main questions are: “Has this already happened?”, “What needs me now?”, and “What changed?”. The experience should leave the person more certain, with less to remember. Delight comes from recognizable cats, considerate defaults and a satisfying, reversible action—not from celebrating the completion of chores.

## Diagnosis

The first build translated the prototype’s components but lost its intent. A large task card made the app feel demanding. The last meal was buried. A future task appeared as the next thing to do without a clear planned state. Quick logs and routines recorded separate versions of the same event. Supplement selection was dangerously implicit. The health flow was visually playful but lacked observation context and a review. Generic Forms and equally prominent cards obscured the hierarchy. “Prepare for vet” was actually an export command. Sharing is still absent, so the app must not imply shared certainty.

## Design rules and their consequences

1. **Evidence before requests.** Show each cat’s most recent eating record and its time. “Not recorded” never means “not fed.” Future care says “Planned,” and older unfinished care says “Not recorded,” not “failed.”
2. **One event, every entry point.** A meal linked to a routine completes only its eating steps for selected cats. Supplements remain separate. Matching is explicit when uncertain; logging an extra meal must stay possible. Completed events must not be silently re-recorded.
3. **Quick means few decisions, not assumed facts.** Default time to now, disclose notes/photos/time corrections, keep cat selection obvious, and show recent related evidence before Save. Partial care starts unselected.
4. **A save is a promise.** Confirm the whole operation, show its content, allow undo of the whole operation, and keep prior care intact. Editing or cancelling must not manufacture care.
5. **Warmth belongs around facts.** Expressive cat identity and distinct check-in options sit on a calm, high-contrast background. Health uncertainty remains plain language. No guilt, streaks, care scores, invented recovery or diagnostic color scales.
6. **One purpose per screen.** Today is for orientation and action; Cats for continuity; History for retrieval. A detail screen is a readable receipt first, not an editor pretending to be a receipt.
7. **Progressive disclosure, with an escape.** A check-in asks one question at a time; “Didn’t observe” is a real answer. Capture prioritizes words before metadata. Optional fields remain available without dominating the task. Dirty drafts require a deliberate exit.
8. **Glass explains hierarchy.** Native navigation, toolbars and persistent actions use Liquid Glass. Records, charts, status and observation options are solid content. Avoid nested glass panels. System text styles, VoiceOver labels, large hit targets, reduced motion and scrollable layouts are requirements.

## Screen and flow decisions

| Surface | Problem | Revised role and behavior |
| --- | --- | --- |
| Onboarding | Long form; CTA below fold; setup assumes the user’s household | Separate cat details from a review of suggested care; always-visible Continue; routines editable before first save. Generic public presets need a later product pass. |
| Today | One oversized future task; last care hidden | Per-cat last meal, direct log actions, clearly timed next care, health follow-up, compact day agenda. No claim that a missing log means missing care. |
| Care tray | All switches initially selected | Explicit per-cat steps; already saved steps stay read-only; clear selected count; Save pinned. Supplements never implied by eating. |
| Meal/litter/weight | Generic metadata form and duplicate routine state | Select targets, show last related record, connect known steps to an explicitly chosen plan, then Save. Time, note and photos disclosed. Weight batch has one receipt/undo. |
| Check-in | Four identical symbols; weak cat/issue context; no review | Keep Playroom’s single-question structure; distinct symbols, named cat and observation context, quiet unknown choice, stable Continue, final review and optional photo/note. |
| Capture | Two competing workflows, opaque “Organize” action | Editable words first; say whether the next action reviews or saves. Fallback is a direct note, not a broken AI screen. Keep original words. Repeated recording must not erase typed context. |
| Cats | A birthday directory | Identity plus active concern, recent weight with date, and clear path to check-in. Profile edit is separate from health follow-up. |
| Cat detail | Weight dominates even during illness | Active concern and its latest observations first; weight, records and documents below. “No new observation” does not mean “better.” |
| History | Undifferentiated list | Group by day; cat and kind filters; household observations visible explicitly; show meaningful preview and author/time. |
| Record review | Automatically enters editing; destructive action too prominent | Readable evidence first, explicit Edit, save only corrections, deliberate removal. Batch receipt reviews all changed records. |
| Vet preparation | Export mislabeled as preparation | Preview a selected cat’s record with onset context, appetite/stool observations, weight and documents before Share. Unknown-cat observations stay labeled. |
| Care-plan editor | Raw administrative fields | “Who / What / When,” meaningful step type, one-time vet dates, preview included steps. Reminder preferences explained where configured. |
| Settings | Tasks mixed with infrastructure | Household and device preferences. Clear local-only status until sharing is implemented; no fictitious partner activity. |
| Widgets/notifications | Shortcut links presented as quick logging | Design eventual actions around the same event model. Display last known status + freshness and name the exact action. Direct writes and shared status remain unimplemented. |

## Important next design work

Multi-caregiver conflict states, offline freshness, medication-specific administration details, more than one active issue, public onboarding, physical voice recognition, and app-wide correction history require dedicated follow-up. They are not solved by visual refinement and must remain visible release criteria.

## Validation scenarios

- Check before feeding: identify the latest meal and its author without opening history.
- Log eating: selected cats’ meal evidence updates; associated food steps complete; supplements do not.
- Re-open a care tray: recorded steps are visible and cannot be duplicated; new steps begin unselected.
- Finish a two-cat weigh-in: both appear; one Undo removes both.
- It is midnight: breakfast is visibly planned for morning; no overdue styling or false urgency.
- Unknown stool: preserve household uncertainty; do not attach it to a cat without observation.
- Interrupted check-in: deliberate draft handling; no partial record masquerading as a completed check-in.
- Prepare for vet: review the actual information before sharing it.
- Large text and dark mode: important actions remain reachable and labels remain legible.

## Platform references

Apple’s Materials guidance separates Liquid Glass controls from underlying content: https://developer.apple.com/design/human-interface-guidelines/materials

Apple’s Meet Liquid Glass session cautions against stacking glass surfaces: https://developer.apple.com/videos/play/wwdc2025/219/

## Implemented in this pass

Today’s evidence-first hierarchy; distinct planned/unrecorded states; care plan access; typed known-step meal/litter reconciliation; explicit supplement selection; atomic receipts and undo; short log sheets with disclosed metadata; check-in context, distinct choices, review/photos and persistent drafts; readable records with explicit editing; grouped/filterable history; vet-note preview; setup separated into cats and care-plan review; approximate/unknown onset and retained follow-up changes; dark-mode and Dynamic Type adjustments.

A full issue timeline, editable AI cards, correction of cat identity/completion keys without recreating a record, a curated vet packet, public onboarding and shared/offline conflict states remain future work. The screen map above is the intended design, not a claim that every part has shipped.

## Verification of the implemented pass

- Clean iOS 27 build; 13 automated tests pass.
- Simulator: meal → both last-ate facts → two eating steps recorded / four supplement steps unselected → Undo restores the original state.
- Simulator: check-in → keep draft → reopen at the same question → relaunch → review retains answers and original observation time → save returns to the global receipt → Undo removes the test record.
- Visual inspection: Today at normal and maximum accessibility text size; dark appearance; focused meal sheet; check-in choices and final review. Restored the Simulator to its original light appearance and standard text size afterward.
- The final design is a hypothesis checked against task scenarios, not a claim of user-tested usability. Real partner coordination, phone voice capture, screen-reader traversal of every flow, public onboarding and other device sizes still need validation.
