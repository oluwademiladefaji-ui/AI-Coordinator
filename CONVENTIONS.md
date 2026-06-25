Read this before writing any code. Both the web app and the WhatsApp backend
must follow these rules so they can talk to the same database without drift.

## Source of truth

- `schema.sql` in the repo root defines every table. Do not add columns or
tables without editing that file first, in its own commit/step.

- Status enums are EXACTLY: `not_started`, `in_progress`, `blocked`, `done`.
Never invent synonyms like `pending` or `complete`.

## Stack (MVP — do not deviate without good reason)

- DB: Postgres (Supabase free tier is fine — gives you DB + auth + a free URL)

- Backend: Node.js + Express (or Next.js API routes if the web app is Next)

- Web app: Next.js + Tailwind

- WhatsApp: Twilio Sandbox (sandbox number, no Meta business verification yet)

- AI calls: Anthropic API (claude-sonnet-4-6) or OpenAI, one provider only —
pick one and don't mix providers in the MVP.

## API shape

- All task updates go through one function: `updateTaskStatus(taskId, newStatus, source)`
where `source` is `'whatsapp'` or `'dashboard'`. Both the bot and the UI must
call this same function — never write to the `tasks` table directly from
two different places.

- Every call to `updateTaskStatus` must also insert a row into `events`.

## WhatsApp message interpretation

- Only interpret status against the assignee's SINGLE most recent
non-done task. Do not attempt multi-task disambiguation in the MVP.

- If the AI's confidence is below 0.7, do NOT auto-update the task.
Instead log the message with `interpreted_confidence` and send back
a clarifying WhatsApp reply (e.g. "Just to confirm — is 'Landing page'
done, or still in progress?").

- Every inbound message gets a row in `messages`, even if interpretation fails.

## What NOT to build yet

Do not implement, even if asked by a stray prompt mid-session:

- Multi-channel abstraction (Slack/Teams/Email adapters)

- AI "memory" / historical pattern learning

- Autonomous timeline/deadline changes

- Reporting engine beyond a simple task list

- Team or project creation UI (seed these directly in the DB for now)

## File/folder layout

/web        — Next.js dashboard
/bot        — Twilio webhook handler + AI interpretation logic
/schema.sql — DB schema (shared, read-only reference for both)
/CONVENTIONS.md — this file
