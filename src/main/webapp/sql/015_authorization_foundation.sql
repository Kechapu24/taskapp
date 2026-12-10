-- Authorization foundation migration
-- PostgreSQL 16+
-- IMPORTANT:
-- 1. Execute only after reviewing/backing up the shared database.
-- 2. Do not run create_tables.sql; it contains destructive DROP TABLE statements.
-- 3. Existing project members are assigned 'member' by default. Existing project
--    owners cannot be inferred safely because project creator/owner is not stored.
--    Assign each existing project's Owner explicitly after reviewing project membership.

BEGIN;

-- Project-scoped roles. The earlier 011 migration may already have added this column.
ALTER TABLE project_member
    ADD COLUMN IF NOT EXISTS project_role VARCHAR(30) DEFAULT 'member';

UPDATE project_member
SET project_role = 'member'
WHERE project_role IS NULL;

ALTER TABLE project_member
    ALTER COLUMN project_role SET DEFAULT 'member',
    ALTER COLUMN project_role SET NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'chk_project_member_role'
          AND conrelid = 'project_member'::regclass
    ) THEN
        ALTER TABLE project_member
            ADD CONSTRAINT chk_project_member_role
            CHECK (project_role IN ('owner', 'admin', 'manager', 'leader', 'member'));
    END IF;
END
$$;

-- A project may have at most one Owner. The application must also ensure
-- that every active project has exactly one Owner before it is considered ready.
CREATE UNIQUE INDEX IF NOT EXISTS uq_project_member_one_owner
    ON project_member (project_id)
    WHERE project_role = 'owner';

-- Current organization-level rest state.
ALTER TABLE org_member
    ADD COLUMN IF NOT EXISTS rest_status VARCHAR(30) DEFAULT 'active',
    ADD COLUMN IF NOT EXISTS rest_start_date DATE,
    ADD COLUMN IF NOT EXISTS rest_planned_end_date DATE,
    ADD COLUMN IF NOT EXISTS rest_ended_at TIMESTAMP,
    ADD COLUMN IF NOT EXISTS rest_set_by INTEGER;

UPDATE org_member
SET rest_status = 'active'
WHERE rest_status IS NULL;

ALTER TABLE org_member
    ALTER COLUMN rest_status SET DEFAULT 'active',
    ALTER COLUMN rest_status SET NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'chk_org_member_rest_status'
          AND conrelid = 'org_member'::regclass
    ) THEN
        ALTER TABLE org_member
            ADD CONSTRAINT chk_org_member_rest_status
            CHECK (rest_status IN ('active', 'resting', 'pending_confirmation'));
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'chk_org_member_rest_dates'
          AND conrelid = 'org_member'::regclass
    ) THEN
        ALTER TABLE org_member
            ADD CONSTRAINT chk_org_member_rest_dates
            CHECK (
                (
                    rest_status = 'active'
                    AND rest_start_date IS NULL
                    AND rest_planned_end_date IS NULL
                    AND rest_ended_at IS NULL
                )
                OR
                (
                    rest_status IN ('resting', 'pending_confirmation')
                    AND rest_start_date IS NOT NULL
                    AND rest_planned_end_date IS NOT NULL
                    AND rest_planned_end_date >= rest_start_date
                    AND rest_ended_at IS NULL
                )
            );
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'fk_org_member_rest_set_by'
          AND conrelid = 'org_member'::regclass
    ) THEN
        ALTER TABLE org_member
            ADD CONSTRAINT fk_org_member_rest_set_by
            FOREIGN KEY (rest_set_by)
            REFERENCES users(user_id)
            ON DELETE SET NULL;
    END IF;
END
$$;

-- Append-only rest history.
-- No foreign keys are intentionally added for org_id/user_id/operator_user_id:
-- historical records must remain available even if membership is later removed.
CREATE TABLE IF NOT EXISTS org_member_rest_history (
    history_id BIGSERIAL PRIMARY KEY,
    org_id INTEGER NOT NULL,
    user_id INTEGER NOT NULL,
    action_type VARCHAR(20) NOT NULL,
    previous_start_date DATE,
    new_start_date DATE,
    previous_end_date DATE,
    new_end_date DATE,
    operator_user_id INTEGER NOT NULL,
    operated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_org_member_rest_history_action
        CHECK (action_type IN ('SET', 'EXTEND', 'END'))
);

CREATE INDEX IF NOT EXISTS idx_org_member_rest_history_target
    ON org_member_rest_history (org_id, user_id, operated_at DESC);

COMMIT;
