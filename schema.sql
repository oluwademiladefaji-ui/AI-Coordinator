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
