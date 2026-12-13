# Daily briefing: a small narrative, grounded in care records

The card should sound like a thoughtful handover: what we know, then what comes next. It is not a status report read aloud. The greeting leads the card; there is no large date because the Today tab already establishes the day. The cat shortcuts carry exact meal times and dates. That context also lets a meal sentence say “have eaten” without repeating “today” before “today’s plan”.

## Voice and shape

- Use complete sentences, everyday words and natural connectors: “and”, “followed by”, “later”. No label-and-list introductions such as “Still to log:” or “Up next:”.
- Usually write two short sentences. Allow three when upcoming care needs a separate sentence. Aim for 25–44 words, excluding the greeting. A quiet day can be much shorter.
- Name actual care and the relevant cat. Avoid “2 routines”, “3 items” and generic productivity praise. Use “and”, not ampersands, in the paragraph.
- Start with a confirmed event when useful. Do not manufacture an upbeat opening if nothing has happened. Before breakfast, describe the plan rather than announcing missing meal records.
- Keep the same wording for the same facts. Variety comes from the situation, not random synonyms or greetings that change every refresh.
- Highlight names and care, leaving connecting prose quiet. Keep controls and extra detail out of the paragraph.

## Sentence system

The composer has four jobs: collect evidence, choose the most useful thoughts, select the appropriate sentence pattern, then fit complete thoughts into the available space.

### 1. Open with something known

One cat with a meal today: “Kaddu has eaten.”

Both household cats with meals today: “Kaddu and Imli have both eaten.”

Only one of two cats has a meal: “Kaddu has eaten.” Do not extend the claim to Imli. Her shortcut still shows her last recorded meal or “No meal logged”.

For more than two cats, use “All your cats have eaten today” only if every cat has a meal today. Otherwise, use “Some of your cats have eaten today”. The shortcuts retain individual evidence.

Yesterday’s meals do not produce an opening about eating today. Do not say a cat has not eaten merely because there is no record.

### 2. Continue with the remaining plan

Ordinary routine care and check-ins use a complete, neutral sentence:

> Kaddu and Imli have both eaten. Today’s plan still includes probiotic and immunity supplements, litter cleaning and a check-in on Kaddu’s loose stool.

“On the plan” describes the app’s state without claiming the caregiver missed an action. “Hasn’t been fed”, “needs another dose”, “you forgot”, “overdue” and “still to log” do not belong here.

Only mention unfinished steps for their actual cats. If both meals and Imli’s probiotic are complete:

> Kaddu and Imli have both eaten. All that’s left on today’s plan is Kaddu’s probiotic.

Use “All that’s left on today’s plan” only when the entire pending plan has one remaining care group and no hidden details. Selecting one highlight from a longer plan must never trigger this wording.

If one litter box is done and it is the last care group:

> All that’s left on today’s plan is cleaning litter box 2.

Retain a concern’s name, but never infer its severity or outcome. “A check-in on Kaddu’s loose stool” is a reason to check in; it does not mean the condition worsened or resolved.

### 3. Give upcoming care its own rhythm

Only future items:

> Coming up, you have Kaddu’s wet food at 8 am, followed by litter cleaning at 9 am.

A confirmed meal and later care:

> Kaddu has eaten. Coming up, you have Kaddu’s wet food at 10 pm.

Some remaining care now and something later:

> Kaddu has eaten. Today’s plan still includes litter cleaning. Later, you have Kaddu’s wet food at 10 pm.

Times come from the saved schedule and respect the device’s locale. Check-ins have a future time only if their reminder is enabled. Two occurrences of the same routine keep their times so breakfast and dinner cannot collapse into one vague food item.

### 4. Handle confirmations and endings explicitly

A medication time has passed with no record:

> Kaddu’s Medicine dose at 8 pm hasn’t been confirmed yet.

An appointment time has passed without completion:

> Kaddu’s vet visit at 3 pm hasn’t been confirmed yet.

These are statements about missing confirmation, not instructions to repeat medication or assumptions that a visit was missed. As-needed medicine is never promoted into a scheduled task.

Everything scheduled is completed:

> Kaddu and Imli have both eaten, and today’s planned care is complete.

If nothing supports a meal statement:

> Today’s planned care is complete.

A skipped routine with the rest completed:

> “Litter cleaning” was marked as skipped today. The rest of today’s planned care is complete.

If everything was skipped, omit the “rest … complete” sentence. Name skipped routines or doses instead of disguising them as completed care. While pending care remains, keep the briefing focused on that care; the detailed rows retain skipped status.

No care scheduled:

> There’s no care scheduled today.

A meal but no scheduled care:

> Kaddu has eaten. There’s no care scheduled today.

No cats set up:

> Add a cat to start planning their care.

Avoid “everyone is fine”, “nothing to worry about”, “you’re free”, and “all taken care of”. Completed records cannot establish those outcomes.

## Selection and compactness

1. Choose missing medication and visit confirmations first, then ordinary care and check-ins. Within ordinary care, keep time order. Future care is always chronological.
2. Include at most three care mentions. Group known related steps only when they are pending for exactly the same cats. Never hide a completed cat inside a shared unfinished task.
3. Give a routine at most two named step groups in the paragraph. Keep the complete routine in its detailed card. Shorten known combinations, such as wet food plus the two default supplements, to “wet food and supplements”.
4. Apply a 150-character selection budget to care mentions and a 44-word target to the composed paragraph. Remove a lower-priority thought as a whole if necessary. Preserve a single long medicine name or custom title even if it exceeds the target; do not truncate an identity into something misleading.
5. Allow at most three sentences. On a busy day with three different sentence needs, omit the meal opening because the cat shortcuts already carry that evidence.
6. If anything is omitted, show the small “More care below” cue. Do not replace the omitted material with another item count.

## Data and grammar edge cases

- **Undo/correction:** rebuild from current records, never retain a cached claim from an earlier summary.
- **Midnight:** today’s evidence and routine occurrences change together. Keep yesterday’s meal time explicitly dated in the shortcuts.
- **Partial completion:** compare cat-and-step completion keys. A meal cannot complete a supplement; a supplement cannot establish eating.
- **Multiple concerns:** each unresolved, followed concern needs its own check-in evidence. Completing one must not erase another.
- **Cancelled visits, resolved/stopped concerns and archived medicines:** exclude them from pending care.
- **Daily, weekly and one-off schedules:** include only occurrences scheduled for this day. Future-starting and ended courses stay out.
- **Custom titles:** preserve user-authored text and names. Quote custom step titles so an imperative like “Brush coat” can sit naturally inside “Today’s plan still includes …”. Never infer an action or medicine category from an unfamiliar title.
- **Duplicate descriptions:** retain scheduled times. Same words do not mean the same occurrence.
- **Large text:** allow wrapping and vertical scrolling; do not shrink or cut the paragraph to force the default height.
- **AI later:** it may rewrite approved facts within this grammar, but it must preserve cats, care identities, times, completion/skip state and uncertainty. The rule-based text remains the immediate default. No model is needed for this version.

## Acceptance check

Read each generated paragraph aloud. It should answer “what happened?” or “what’s next?” without requiring the reader to translate a count, a label, or app terminology. Test the source facts as well as the sentence: especially partial care, future versus past times, skipped items, unknown meals, midnight, undo and a busy day.

Implementation: `Den/Models/DayOverview.swift`. The scenario tests in `DenTests/DayOverviewTests.swift` are the executable counterpart to this guide. Example times above are illustrative; production formatting follows the device.
