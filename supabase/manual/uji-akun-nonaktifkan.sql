-- Matikan akun uji yang dibuat uji-akun-per-divisi.sql. Data contoh dan akun pengurus resmi tidak tersentuh.
-- Setelah ini hapus pengguna Auth-nya di Supabase Dashboard > Authentication > Users.
begin;
do $$
declare uji uuid[];
begin
  select coalesce(array_agg(a.id), '{}') into uji from identity.accounts a join auth.users u on u.id = a.auth_user_id
    where u.raw_app_meta_data->>'kpi_uji' = 'true';
  update identity.permission_grants set revoked_at = now() where account_id = any(uji) and revoked_at is null;
  update governance.access_authorities set revoked_at = now() where account_id = any(uji) and revoked_at is null;
  update org.assignments set ends_on = current_date where account_id = any(uji) and (ends_on is null or ends_on > current_date);
  update identity.account_roles set ends_at = now() where account_id = any(uji) and (ends_at is null or ends_at > now());
  update identity.accounts set status = 'SUSPENDED', deactivated_at = now() where id = any(uji);
  update auth.users set raw_app_meta_data = raw_app_meta_data - 'kpi_access' - 'kpi_role' where raw_app_meta_data->>'kpi_uji' = 'true';
  insert into audit.audit_events(action, module, entity_type, entity_id, result, request_id, metadata)
    select 'TEST_ACCOUNT_DEACTIVATED', 'identity', 'account', x, 'SUCCESS', 'manual:' || gen_random_uuid(), '{"purpose":"Uji manual selesai"}'::jsonb from unnest(uji) x;
  raise notice '% akun uji dinonaktifkan', cardinality(uji);
end $$;
commit;
