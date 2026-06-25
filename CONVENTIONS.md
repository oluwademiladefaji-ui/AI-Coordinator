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

-- AI Project Coordinator — MVP Schema
-- This is the single source of truth for data shape.
-- Any agent (Codex, Antigravity) touching the DB must read this file first
-- and must NOT invent new tables/columns without updating this file.

CREATE TABLE teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('pm', 'member')),
    whatsapp_number TEXT UNIQUE,       -- E.164 format, e.g. +2348012345678
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE projects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'paused', 'completed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
    assignee_id UUID REFERENCES members(id),
    title TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'not_started'
        CHECK (status IN ('not_started', 'in_progress', 'blocked', 'done')),
    due_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Every inbound/outbound WhatsApp message, logged.
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    member_id UUID REFERENCES members(id),
    task_id UUID REFERENCES tasks(id),       -- nullable: not every message ties to a task
    direction TEXT NOT NULL CHECK (direction IN ('inbound', 'outbound')),
    body TEXT NOT NULL,
    -- raw interpretation result from the AI, kept for debugging/audit. Nullable.
    interpreted_status TEXT CHECK (interpreted_status IN ('not_started', 'in_progress', 'blocked', 'done', NULL)),
    interpreted_confidence REAL,             -- 0.0–1.0, NULL if not applicable
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Append-only event log. Every meaningful state change writes one row here.
-- This is what powers the dashboard's activity feed and is the audit trail.
CREATE TABLE events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
    type TEXT NOT NULL,        -- e.g. 'task_created', 'task_status_changed', 'message_received'
    payload JSONB NOT NULL DEFAULT '{}',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes for the lookups the MVP actually does
CREATE INDEX idx_tasks_assignee ON tasks(assignee_id);
CREATE INDEX idx_tasks_project ON tasks(project_id);
CREATE INDEX idx_messages_member ON messages(member_id);
CREATE INDEX idx_events_team ON events(team_id);
