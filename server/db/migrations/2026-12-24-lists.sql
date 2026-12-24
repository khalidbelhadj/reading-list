-- Lists: a list is an item with a kind, a colour and a place in the order,
-- so it has notes and flashcards; list_items says which items are in it
-- (docs/lists.md). Only adds, so the server and apps from before keep
-- working. Run before deploying the server that reads these, then re-apply
-- db/setup.sql (row-level security, grants and the sync trigger):
--
--   bun run db:sql db/migrations/2026-12-24-lists.sql [--env=prod]
--   bun run db:setup [--env=prod]
--
-- Idempotent.

BEGIN;

ALTER TABLE public.items
  ADD COLUMN IF NOT EXISTS kind text NOT NULL DEFAULT 'item'
    CONSTRAINT items_kind_check CHECK (kind IN ('item', 'list')),
  ADD COLUMN IF NOT EXISTS color text,
  ADD COLUMN IF NOT EXISTS position double precision;

CREATE TABLE IF NOT EXISTS public.list_items (
  user_id    uuid NOT NULL,
  list_id    text NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
  item_id    text NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (list_id, item_id),
  CONSTRAINT list_items_not_itself CHECK (list_id <> item_id)
);
CREATE INDEX IF NOT EXISTS list_items_user_idx ON public.list_items (user_id);
CREATE INDEX IF NOT EXISTS list_items_item_idx ON public.list_items (item_id);

-- Closed until db/setup.sql adds its policies: Supabase grants new tables to
-- the API roles by default.
ALTER TABLE public.list_items ENABLE ROW LEVEL SECURITY;

COMMIT;
