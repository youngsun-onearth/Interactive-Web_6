-- Read-only verification after running guestbook.sql in the same project.
-- Every boolean column should be true. No visitor messages are returned.
with target as (
  select to_regclass('public.guestbook_entries') as table_oid
)
select
  table_oid is not null as table_exists,
  coalesce((select relrowsecurity from pg_class where oid = table_oid), false) as rls_enabled,
  (select count(*) = 4 from information_schema.columns
    where table_schema = 'public' and table_name = 'guestbook_entries'
      and (column_name, data_type) in (
        ('id', 'uuid'), ('name', 'text'), ('message', 'text'),
        ('created_at', 'timestamp with time zone')
      )) as columns_ready,
  coalesce(has_table_privilege('anon', table_oid, 'SELECT'), false) as public_read_allowed,
  coalesce(has_column_privilege('anon', table_oid, 'id', 'INSERT')
    and has_column_privilege('anon', table_oid, 'name', 'INSERT')
    and has_column_privilege('anon', table_oid, 'message', 'INSERT'), false) as public_write_allowed,
  coalesce(not has_column_privilege('anon', table_oid, 'created_at', 'INSERT'), false) as timestamp_protected,
  coalesce(not has_any_column_privilege('anon', table_oid, 'UPDATE')
    and not has_table_privilege('anon', table_oid, 'DELETE'), false) as public_edit_delete_blocked,
  exists (select 1 from pg_policies
    where schemaname = 'public' and tablename = 'guestbook_entries'
      and policyname = 'guestbook_public_read' and cmd = 'SELECT'
      and 'anon' = any(roles) and qual = 'true') as read_policy_ready,
  exists (select 1 from pg_policies
    where schemaname = 'public' and tablename = 'guestbook_entries'
      and policyname = 'guestbook_public_insert' and cmd = 'INSERT'
      and 'anon' = any(roles) and with_check = 'true') as write_policy_ready,
  exists (select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public'
      and tablename = 'guestbook_entries') as realtime_ready
from target;
