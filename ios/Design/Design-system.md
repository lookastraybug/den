# den design system

This system gives den the warmth of a family product without making health and care information feel toy-like. It borrows three interaction principles from Family — gradual disclosure, spatial continuity, and selective delight — while keeping den’s own quiet, domestic character.

The implementation source of truth is `Den/Views/DesignSystem.swift`. The visual reference is `Design/family-inspired-system-concept.png`.

## Principles

1. **One clear next action.** The Today screen can contain context, but only one surface should carry the strongest action at a time.
2. **Reveal complexity in place.** Quick logs and care completion begin as contextual sheets so the person does not lose their place.
3. **Continuity over spectacle.** Motion should explain where content came from or where it went. It should never delay care logging.
4. **Delight is selective.** Cat identity, completion, and rare milestones may be expressive. Routine labels, health observations, and medication data stay quiet.
5. **Unknown stays unknown.** Visual confidence must never imply medical certainty or unrecorded care.

## Color

Colors are semantic and adaptive; feature views should not introduce raw RGB values.

| Role | Light appearance | Use |
| --- | --- | --- |
| `babyPink` | `#F7B5CC` | Primary action surfaces and selected emphasis |
| `babyPinkEdge` | `#FF8FB8` | Native-glass tint edge and subtle highlights only |
| `accent` | `#6E2645` | Legible active text, icons, selection marks |
| `accentSoft` | `#FDE8F0` | Selected rows, icon wells, quiet pink fields |
| `background` | `#FBF9F2` | App canvas |
| `surface` | near-white | Standard content surface |
| `surfaceRaised` | white | One dominant contextual tray |
| `care` | soft sage | General everyday care |
| `peach` | warm peach | Food and first cat identity |
| `lavender` | quiet lilac | Weight and second cat identity |
| `rose` | muted coral | Health follow-up, never as an alarm color |

Baby pink is the brand surface, not the text color. Deep berry exists to maintain contrast on pale pink and warm-white backgrounds. Large saturated pink fields and gradients are out of system.

Category color is consistent wherever care appears: food and appointments use peach; litter and grooming use sage; weight and medication use lilac; notes use soft pink; and check-ins use muted coral. Each pastel has its own quieter, darker ink—category icons do not all inherit the brand berry.

## Typography

Gabarito is bundled under the SIL Open Font License and is only the display voice. SF remains the interface voice because it is compact, familiar, and reliable with Dynamic Type.

| Token | Face | Base size | Use |
| --- | --- | --- | --- |
| `denDisplay` | Gabarito Bold | 30 pt | One narrative headline per screen |
| `denTitle` | Gabarito SemiBold | 21 pt | A major contextual tray or focused-flow title |
| `denSection` | SF Semibold | 19 pt | Section headings |
| `denBodyStrong` | SF Semibold | 16 pt | Card titles and important row values |
| `denLabel` | SF Semibold | 15 pt | Buttons and compact controls |
| `denBody` | SF Regular | 15 pt | Explanations and ordinary values |
| `denCaption` | SF Medium | 12 pt | Dates, metadata, status, and helper text |
| `denButtonCompact` | SF Semibold / Subheadline | 15 pt | Compact buttons and action tiles |
| `denButton` | SF Semibold / Body | 17 pt | Standard and large buttons |

Rules:

- Do not use Gabarito for navigation, form labels, buttons, captions, or dense records.
- In the pull-down daily briefing, the greeting and narrative form one display statement and both use `denDisplay`; only the date stays at body size.
- Do not make every title bold. Hierarchy comes from face, size, spacing, and color together.
- All tokens scale relative to a Dynamic Type text style.
- Button labels never use caption typography. Compact actions use the semantic Subheadline style; standard and primary actions use Body. Both scale on the complete Dynamic Type curve.
- Fixed-height system accessories may cap Dynamic Type, but their accessibility labels must remain complete.

## Layout and vertical rhythm

Horizontal spacing and component dimensions may use the full 4 pt spacing scale. Vertical composition uses only four relationships:

| `DenRhythm` token | Gap | Relationship |
| --- | --- | --- |
| `detail` | 4 pt | Label to value, title to metadata |
| `related` | 8 pt | Closely related controls or rows |
| `group` | 16 pt | Distinct groups inside one card or section |
| `section` | 24 pt | Major sections on a scrolling screen |

Zero spacing is allowed only for intentionally joined rows with their own separators. Feature screens must not introduce intermediate vertical values such as 5, 6, 10, 12, 14, 18, 20, or 22 pt.

- Page gutters are 20 pt on compact iPhone layouts.
- Corner radii are 12, 18, 24, and 30 pt. Use the smallest radius that still belongs to the component family.
- Standard controls keep at least a 44 pt hit area; focused-flow completion actions use a 50 pt visual height.
- Prefer one raised tray to a stack of elevated cards. Lists and records remain open or lightly bordered.

## Surfaces and components

### `DenCard`

Default content container with a semantic fill, hairline border, and no elevation. Use for identity, choices, summaries, and grouped review content.

### `DenTray`

Routine cards have no visible edit icon. Long-press opens a native context menu with “Edit routine,” also exposed as an accessibility action. The section’s visible Edit plan action provides another route. The footer pairs Mark as done with a circular X action labeled “Skip today.” Skip affects only the current occurrence, preserves recorded steps, and can be reversed through Undo or Reopen routine.

Raised contextual surface for the single next task. On Today, place it beneath a `denSection` heading labeled “Routine” with the `related` 8 pt gap, immediately after cat status and before the “What happened?” quick-log section. Its fixed anatomy is: status and time, icon with a concise title and one metadata line, a full-width task disclosure, then an end-to-end footer with a primary action that flexes to fill all remaining width and compact circular Edit on its trailing side. The disclosure stays anchored while joined task rows reveal directly beneath it, making the same target easy to use for closing. Use a rotating chevron, a clipped fade-and-slide reveal, selection feedback, and reduced-motion support. Each read-only row uses its semantic care-category glyph; only recorded rows gain a trailing checkmark. Never use open circles for read-only task lists because they imply radio or selection controls. Do not add explanatory footer copy or a nested card when the state label already communicates the situation.

### Primary actions

The primary `DenButton` uses the native iOS 27 `.glassProminent` button style with a solid `babyPink` tint. Liquid Glass owns highlight, optical depth, and pressed behavior. Do not add a custom gradient, glow, inner capsule, or double outline.

### `DenButton` and `DenIconButton`

Buttons use two independent decisions: hierarchy and size. Hierarchy communicates importance; size reflects context.

| Hierarchy | Treatment | Use |
| --- | --- | --- |
| `primary` | Baby-pink prominent glass | The one action that advances the current task |
| `secondary` | Standard glass | A visible alternative, edit, filter, or adjacent utility |
| `quiet` | Text only | Low-emphasis navigation or reversible utility |
| `destructive` | Red standard glass | Explicit removal inside a focused flow |

| Size | Minimum height | Use |
| --- | --- | --- |
| `compact` | 44 pt visual and hit area; 15 pt Subheadline Semibold | Dense card and tray actions |
| `regular` | 48 pt; 17 pt Body Semibold | Cards, trays, and ordinary inline actions |
| `large` | 52 pt; 17 pt Body Semibold | Bottom action bars and full-screen task completion |

Buttons are intrinsic-width by default. Use `expands: true` only in a bottom action bar, onboarding step, or another focused flow where a full-width final action is intentional. Icon-only actions use `DenIconButton` and always carry a spoken label.

Button labels may wrap to two centered lines when Dynamic Type or localization requires it. Never scale button text down to preserve a fixed height or truncate the action’s meaning; allow the control to grow vertically instead.

Button icons inherit the hierarchy’s foreground color. Inside a contextual tray, a primary button may pair with one compact circular secondary icon action on its trailing side. At standard Dynamic Type sizes, the circle and labeled button must share the same optical height; account for the native glass style’s internal padding instead of sizing only the glyph. At accessibility sizes, preserve primary-label width before enforcing optical parity. The icon action always keeps at least a 44 pt target while the primary button expands across all remaining row width. Do not add a second labeled glass button or give the secondary action equal width.

Icons may appear before or after a button label. Use trailing chevrons only for disclosure state; ordinary actions keep their icon leading.

### `DenStatusBadge`

A short state label for contextual trays and compact summaries. Use plain language such as “Up next” or “Not recorded yet.” The badge describes recorded state and must never imply that care was missed.

### `DenActionTile`

Compact quick action with one semantic `DenIcon` and one short label. The color communicates category, not priority. Four actions may share one row at standard text sizes and collapse to two columns at accessibility sizes.

### `DenIcon` and `DenGlyph`

Feature code asks for a semantic icon such as `meal`, `litter`, or `checkIn`; `IconLibrary.swift` owns the underlying artwork. The visual style is friendly rather than cartoonish:

- Category icons are rounded, mostly filled, 22 pt pictograms with hierarchical depth.
- Utility and navigation icons are quieter, medium-weight, and monochrome.
- Category color comes from the semantic palette; icons do not introduce unrelated colors.
- Use the custom litter-tray pictogram because the system tray symbols read as inboxes.
- Use direct SF Symbol names only inside native controls that require `systemImage`, or for genuinely one-off system utilities.

The direction takes the warmth and weight range of Phosphor while retaining SF Symbols as the rendering foundation. This preserves Dynamic Type alignment, localization, symbol effects, and platform familiarity without adding a large icon package to the app.

### `DenChoiceCard` and `SelectionRow`

Choice cards support visual, low-density questions. Selection rows support care steps and form choices. Selected state uses `accentSoft` plus a deep-berry mark; color is never the only signal.

### `CareSymbol` and `CatAvatar`

`CareSymbol` places a semantic `DenGlyph` in the category’s pastel icon well. Cat avatars provide identity and warmth, but never replace the cat’s text name or accessibility label.

Today’s “At a glance” is one shared card with at most two visual status items initially. The care signal is the visual headline: use an uncontained semantic icon, a short status such as “Check-in due” or “Last meal,” and one supporting value. Cat identity belongs in a small avatar-and-name footer. Prefer an active concern over meal history. A pending concern item starts its check-in, a followed concern opens its details, and a meal item opens the cat profile. The shared card is the only container: items remain open on its surface and use whitespace to separate columns. Do not add tile backgrounds, icon wells, nested concern cards, parallel quick actions, or extra metadata. The floating pending-check-in accessory is replaced by this card; saved receipts retain the accessory.

Today groups the whole day under “Today’s care.” Show the next pending routine as the primary tray, later pending routines as compact timed rows, and completed or skipped routines as quiet status rows. This is a plan-status view, distinct from History’s chronological record. Do not repeat the routines in a second day-plan list. Keep a quiet Edit plan action in the section header. In the primary tray, “Review N items” reveals the same preselected item and cat controls used for partial completion. “Mark as done” saves those selections immediately; when the disclosure stays closed, it saves every remaining item. Do not open a second completion sheet from this primary action. A Done row opens a correction flow where recorded items start unselected; the person explicitly selects mistaken confirmations and uses “Unmark” to reopen only those items. Avoid vague phrases such as “View care” or formal phrases such as “Record completed care.”

### `SheetActionBar`

Anchors the decision at the bottom of a focused sheet. It uses native material and a subtle top separator; the main button remains visible as content scrolls.

### Tab navigation

Today, Cats, and History are ordinary destinations and remain grouped in the main Liquid Glass tab bar. Today uses the calendar symbol, Cats uses the cat symbol, and History uses the clock so each destination communicates a distinct concept. Voice is the app’s singular capture action: keep it in the trailing bottom-bar position and assign it the native `TabRole.prominent` role so the system renders it as a separated Liquid Glass item. Only one tab may use this role. Do not recreate this treatment with an overlay, custom blur, or manually positioned floating button.

Today does not include a recent-records feed. The cat snapshot provides immediate last-activity context, while the History tab owns the chronological record.

## Motion and feedback

- `quick`: 240 ms spring for press and selection feedback.
- `standard`: 380 ms spring for ordinary state changes.
- `reveal`: 520 ms spring for contextual expansion.
- Respect Reduce Motion; use cross-fades or immediate state changes when enabled.
- Use haptics for successful saves and meaningful selection, not every navigation tap.
- A control already present in both states should persist or transform rather than duplicate.

## Accessibility and content

- Preserve Dynamic Type and test the largest accessibility size.
- Maintain 44 pt minimum hit areas and visible selected states.
- Deep berry is used instead of white on baby pink where contrast requires it.
- Labels remain code-native; decorative raster text is prohibited.
- Medication, supplement, eating, and observation states must remain explicit and separate.
- “Not recorded” must not be phrased or styled as “not done.”

## Adoption

The foundations and component families are applied to Today, quick logs, onboarding headings, the guided check-in, care completion, health, medication, visit, document, and receipt headings. New feature work should compose these primitives before adding a new component or token.

## Adding food and medication

Begin new food and medication flows with one short heading, a primary scan action, and a quiet manual-entry alternative. Medication may also offer a secondary prescription action. Never open with the complete data-entry form. Food review shows the name and cat selection; variety, date, change type and notes live in an optional disclosure with a visible summary. Medication separates medicine/dose from scheduling, keeps prescribed instructions visible, and tucks supporting metadata into disclosures. Each step has one primary action; Back preserves the draft. Existing medication edits open directly at the medicine/dose step.


## Editing completion

Completed routine rows use 82% opacity for a subtle visual fade; they remain fully interactive. Keep pending care at full emphasis.

Done rows open “Edit completion.” Partially completed trays also expose a quiet completed-count action to reach the same sheet. Checked always means done; unchecked means not recorded. Start from the saved state, allow individual cat/action changes and Clear all, and commit with one “Save changes” action. Show a compact count of additions and removals above Save. Toggling back to the original state disables Save and removes the discard warning. Corrections preserve unchanged timestamps and save all changes atomically. Skipped routines offer “Reopen routine” while retaining any partial completion. Anchor the sheet to its original day, even across midnight.

This editing pattern replaces the earlier select-to-unmark correction flow. Completed choices are editable in this sheet; use ordinary selection marks without a second removal-selection meaning.

## Everyday care forms

Lead with the decision, not instructions. Routine completion groups by care action, with named avatar choices for each cat beneath it. All remaining cat/action pairs start selected so completing the common case takes one tap; people can uncheck anything they did not complete. Meal and supplement confirmations remain independent, and already recorded choices remain visibly labeled and disabled. Household routines retain simple action rows. Save is one anchored “Mark as done” action, with the number of selected confirmations.

Use `DenCatChoice` for compact cat selection in routine completion and quick logs. It combines the photo, name, and an explicit selection mark in a minimum 44 pt target; at accessibility text sizes the grid becomes one column. Routine-specific spoken labels include the care action. Do not repeat a warning beneath every choice.

Quick meal logs foreground cats and meal type. Label scanning, diet-change navigation, time, notes, and attachments live in Details. Keep the routine association visible and make clear that a meal updates eating only. Unknown-cat observations remain an explicit choice. Preserve richer dose instructions and clinical context in medication forms; visual simplification must not remove information needed to record a dose accurately.

## Pull-down daily briefing

Today uses two independent layers. The foreground page begins with a cat-status section and contains all care actions. The greeting and narrative live behind the page on a persistent dark briefing surface, using `briefingBackground`, `briefingPrimary`, `briefingSecondary`, and `briefingAccent` in both light and dark appearance. Give the greeting and connective narrative text the same warm-white primary color; keep only the date secondary. Use the fixed pale-pink briefing accent for emphasized care facts, links, and the dismiss control. No greeting, divider, or drag handle is shown in the closed state.

A downward drag beginning at the top moves the whole foreground page with the finger. A committed pull settles open with the rounded page edge and cat card still visible below. Small pulls return closed. An upward drag on the foreground page, or the briefing’s accessible dismiss button, returns the page. Scrolling the dark briefing itself remains independent so long summaries and accessibility text can be read completely. Ordinary scrolling from further down the care page must not open the briefing. Respect Reduce Motion, keep hidden summary links inaccessible, and expose Show daily summary as a VoiceOver action on cat status.

One or two status items share the card in a two-column grid. For larger households, prioritize pending check-ins and offer All N cats to expand in place, with a count of hidden cats needing check-ins. Accessibility text switches to one column; names and values wrap without shrinking. With no cats, show setup guidance and Add a cat.

Today has no top navigation title or settings toolbar. Settings remains accessible from Cats. The moving foreground is sized to the full screen, including the top and bottom safe areas: its top edge begins at the physical screen edge, and its fill continues behind the native bottom accessory and tab bar throughout the reveal. Content respects status-bar and bottom-control insets when closed; the open page uses only its ordinary top content padding. The dark briefing remains inset below the status bar. Do not clip the foreground at the safe-area boundary or switch the bottom chrome onto the dark backdrop.

The pulled-down page uses a continuous top-corner curve aligned with the inset cat-status card: the card radius plus its page inset, capped by the display’s hardware radius. Resolve the hardware cap from the stationary full-screen container, including safe areas, and retain the resulting radius during the drag; do not recalculate concentricity from the translated page.

Keep a full `section` gap between the pulled-down page edge and the cat-status card. The extra breathing room should follow the page throughout the reveal while the closed state continues to include the status-bar inset.
