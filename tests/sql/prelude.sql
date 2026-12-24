-- Minimal stand-in for Supabase's auth schema and roles, for local tests only.
do $$ begin if not exists (select 1 from pg_roles where rolname = 'anon') then
 create role anon nologin; create role authenticated nologin; create role service_role nologin; end if; end $$;
create schema auth;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable
 as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
grant usage on schema public to anon, authenticated;
