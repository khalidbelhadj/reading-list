# Settings switches snapped back (native apps, local stack)

**Symptom.** Flipping a switch in Settings (Mac or iPhone) took, then flipped
back a moment later. Nothing in the app logged an error.

**Cause.** The local copy of production data stored `user_settings.data` as a
legacy array: `["{...the old blob as a JSON string...}"]`. Two server bugs met
it:

- `parseSettings` fell back to the defaults for anything that was not an
  object, so every read returned defaults.
- `updateSettings` merged with `data || patch`. On a jsonb array, `||`
  appends, so each change became one more array element and was never read.

The native app pushed the change (the outbox emptied, the push said ok), then
the next pull brought the defaults back. Production rows were all objects
(checked read-only on 2026-12-14), so this only showed on the local stack,
but the web app would have had the same problem on such a row.

**Fix.** `parseSettings` folds the legacy array in order (string blob, then
each appended patch; later wins). `updateSettings` reads, merges and writes
the whole object under `FOR UPDATE`, which also repairs the row.

**Generalises.** A jsonb `||` merge is only a merge when both sides are
objects. When copying production data, check the shape of jsonb columns.
