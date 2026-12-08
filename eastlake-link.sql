-- Vista Hiring Tracker: Eastlake application link (no sign-in)
-- Run once in Supabase SQL Editor. Safe to run again.
-- Lets anyone with the link send ONE kind of record: a new candidate marked as an Eastlake applicant.
-- Nobody can read any data through it.

create or replace function public.submit_eastlake_interest(p jsonb)
returns text
language plpgsql security definer set search_path = public as $$
declare
  ms    bigint := floor(extract(epoch from clock_timestamp()) * 1000)::bigint;
  cid   text := 'el' || to_hex(ms) || substr(md5(random()::text), 1, 4);
  nm    text := left(trim(coalesce(p->>'name', '')), 80);
  ph    text := regexp_replace(coalesce(p->>'phone', ''), '\D', '', 'g');
  em    text := left(trim(coalesce(p->>'email', '')), 120);
  cur   boolean := coalesce((p->>'current')::boolean, false);
  cst   text := left(trim(coalesce(p->>'currentStore', '')), 40);
  cpos  text := left(trim(coalesce(p->>'currentPos', '')), 60);
  dept  text := left(trim(coalesce(p->>'dept', '')), 60);
  lead  boolean := coalesce((p->>'lead')::boolean, false);
  typ   text := left(coalesce(p->>'type', ''), 20);
  shf   text := left(coalesce(p->>'shift', ''), 40);
  dys   jsonb := case when jsonb_typeof(p->'days') = 'array' then p->'days' else '[]'::jsonb end;
  yrs   text := left(trim(coalesce(p->>'years', '')), 40);
  nt    text := left(trim(coalesce(p->>'note', '')), 500);
  lng   text := case when p->>'lang' = 'es' then 'Spanish' else 'English' end;
  dup   text;
  summary text;
begin
  if coalesce(p->>'website', '') <> '' then return 'ok'; end if;  -- bot trap
  if nm = '' then raise exception 'Enter your name'; end if;
  if length(ph) = 11 and left(ph, 1) = '1' then ph := substr(ph, 2); end if;
  if length(ph) <> 10 then raise exception 'Enter a 10-digit phone number'; end if;
  if dept = '' then raise exception 'Pick a department'; end if;
  if jsonb_array_length(dys) > 7 then dys := '[]'::jsonb; end if;
  if (select count(*) from public.candidates where data->>'source' = 'eastlake'
        and coalesce(case when data->>'createdAt' ~ '^\d+$' then (data->>'createdAt')::bigint end, 0) > ms - 3600000) >= 60 then
    raise exception 'Too many applications right now. Try again in an hour.';
  end if;
  -- same phone in the last 7 days: keep the first one
  select id into dup from public.candidates where data->>'source' = 'eastlake'
    and data->>'phone' = ph
    and coalesce(case when data->>'createdAt' ~ '^\d+$' then (data->>'createdAt')::bigint end, 0) > ms - 7*86400000 limit 1;
  if dup is not null then return dup; end if;

  summary := 'Eastlake link: ' ||
    case when cur then 'Works at Vista now' || case when cst <> '' then ' (' || cst || case when cpos <> '' then ', ' || cpos else '' end || ')' else '' end
         else 'Not a current employee' end ||
    ' · wants ' || dept || case when lead then ' · interested in a lead role' else '' end ||
    case when yrs <> '' then ' · ' || yrs else '' end || case when nt <> '' then ' · "' || nt || '"' else '' end;

  insert into public.candidates (id, data) values (cid, jsonb_build_object(
    'name', nm, 'phone', ph, 'email', em,
    'position', dept, 'hireFor', dept, 'store', 'Eastlake', 'storeRaw', 'Eastlake',
    'employmentType', typ, 'shift', shf, 'availDays', dys,
    'jobTitle', case when cur and cpos <> '' then cpos || ' · Vista ' || cst else '' end,
    'referralSource', 'Eastlake link', 'source', 'eastlake', 'formLanguage', lng,
    'eastlake', jsonb_build_object('current', cur, 'currentStore', cst, 'currentPos', cpos, 'lead', lead, 'years', yrs),
    'stage', 'new', 'interviewer', 'Miguel', 'createdAt', ms, 'updatedAt', ms,
    'history', jsonb_build_array(jsonb_build_object('stage', 'new', 'at', ms)),
    'notesLog', jsonb_build_array(jsonb_build_object('id', 'n' || to_hex(ms), 'text', summary, 'at', ms, 'by', 'Eastlake link'))));
  return cid;
end $$;
revoke all on function public.submit_eastlake_interest(jsonb) from public;
grant execute on function public.submit_eastlake_interest(jsonb) to anon, authenticated;
