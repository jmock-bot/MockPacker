-- Read-only capabilities inspection. No trip rows, invite codes, auth records, or mutations.
begin read only;
select jsonb_build_object(
  'migration_history_exists', to_regclass('supabase_migrations.schema_migrations') is not null,
  'invite_table_exists', to_regclass('public.trip_invites') is not null,
  'invite_code_rpc', to_regprocedure('public.trip_invite_code(uuid)') is not null,
  'chat_import_rpc', to_regprocedure('public.import_trip_chat(uuid,jsonb)') is not null,
  'invite_expiry_column', exists(select 1 from information_schema.columns where table_schema='public' and table_name='trip_members' and column_name='invite_expires_at'),
  'membership_guard', exists(select 1 from pg_trigger where tgname='members_guard_api_write' and tgrelid=to_regclass('public.trip_members') and not tgisinternal),
  'chat_sender_stamp', exists(select 1 from pg_trigger where tgname='chat_stamp_sender_insert' and tgrelid=to_regclass('public.chat_messages') and not tgisinternal),
  'owner_guard', exists(select 1 from pg_trigger where tgname='trips_guard_owner_update' and tgrelid=to_regclass('public.trips') and not tgisinternal),
  'link_checks', (select coalesce(jsonb_agg(conname order by conname),'[]'::jsonb) from pg_constraint where conname in ('packing_items_product_url_web','shipments_tracking_url_web') and conrelid in (to_regclass('public.packing_items'),to_regclass('public.shipments'))),
  'publication_tables', (select coalesce(jsonb_agg(tablename order by tablename),'[]'::jsonb) from pg_publication_tables where pubname='supabase_realtime' and schemaname='public'),
  'bucket_limits', (select coalesce(jsonb_agg(jsonb_build_object('id',id,'public',public,'file_size_limit',file_size_limit,'allowed_mime_types',allowed_mime_types)),'[]'::jsonb) from storage.buckets where id in ('trip-photos','avatars')),
  'packing_revision_column', exists(select 1 from information_schema.columns where table_schema='public' and table_name='packing_items' and column_name='revision')
) as capabilities;

-- Check every public application table's RLS state without fetching its data.
select c.relname as table_name, c.relrowsecurity as rls_enabled,
       coalesce((select count(*) from pg_policy p where p.polrelid=c.oid),0) as policy_count,
       has_table_privilege('anon', c.oid, 'SELECT') as anon_select_grant,
       has_table_privilege('authenticated', c.oid, 'SELECT') as authenticated_select_grant
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind in ('r','p') order by c.relname;

-- RPC EXECUTE grants and definer status. Trigger functions should be treated separately.
select p.proname, pg_get_function_identity_arguments(p.oid) as args, p.prosecdef as security_definer,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in (
  'trip_invite_code','redeem_trip_invite','import_trip_chat','seed_demo_trip','is_trip_member',
  'can_organize','can_contribute','trip_role_of','shares_trip_with','handle_new_user','handle_new_trip',
  'handle_new_member','members_guard_role','trips_guard_owner','new_invite_code')
order by p.proname;
rollback;
