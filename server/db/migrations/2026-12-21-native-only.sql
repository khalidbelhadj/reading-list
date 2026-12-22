-- The web app, its search index and its PDF previews are gone: the Mac and
-- iPhone apps are the product and the server is their API. This drops what
-- only the web used. Run once per database, after deploying the server that
-- no longer reads these, then re-apply db/setup.sql:
--
--   bun run db:sql db/migrations/2026-12-21-native-only.sql [--env=prod]
--   bun run db:setup [--env=prod]
--
-- Idempotent. Settings keys the apps do not know (Mental maths history) are
-- left in the blob on purpose; only the Electron-only key goes.

BEGIN;

-- The search index (item_content, chunks) built by the browser worker.
DROP TABLE IF EXISTS public.chunks;
DROP TABLE IF EXISTS public.item_content;
DROP EXTENSION IF EXISTS vector;

-- Base64 PDF first-page renders for the web list's preview rows.
ALTER TABLE public.items DROP COLUMN IF EXISTS preview_image_url;

-- "Show open browser tabs" was an Electron setting.
UPDATE public.user_settings
SET data = data - 'showOpenTabs'
WHERE jsonb_typeof(data) = 'object' AND data ? 'showOpenTabs';

COMMIT;
