-- CarCare – Supabase Storage bucket for app files.
--
-- Applied to the CarCare Supabase project. Run once in its SQL editor when
-- setting the project up again. See docs/architecture/environments.md
-- ("Supabase file storage setup") and docs/architecture/architecture.md §8.
--
-- Access model:
--   * The app never talks to Supabase Storage directly. Every upload,
--     download and deletion goes through the `carcare-files` Edge Function,
--     which verifies the caller's Firebase ID token and allows access only
--     below users/{that uid}/ (supabase/functions/carcare-files/).
--   * The function uses the service-role key, which exists only on the
--     server and bypasses Row Level Security.
--   * The bucket is private, and this file deliberately creates NO policy
--     on storage.objects for the anon or authenticated roles: with RLS
--     enabled (the Supabase default) and no policy, nobody except the
--     service role can read, list, upload or delete objects. No public or
--     signed URLs are used.
--   * Size (10 MB, PRD NFR-16) and type (JPG, PNG, PDF) are checked by the
--     function from the content, and enforced again by the bucket limits.
--
-- Layout: carcare-files/users/{firebase uid}/vehicles/{vehicleId}/image/{random}.jpg|png

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'carcare-files',
  'carcare-files',
  false,
  10485760, -- 10 MB
  array['image/jpeg', 'image/png', 'application/pdf']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Check after applying: no policy may grant client roles access to this
-- bucket. This query must return no rows that mention 'carcare-files'.
--   select policyname, roles, cmd, qual, with_check
--   from pg_policies
--   where schemaname = 'storage' and tablename = 'objects';
