-- Akun uji untuk mengecek portal per peran dan per divisi secara manual.
-- Semua akun hanya bekerja di periode CONTOH, jadi tidak menyentuh data resmi 2026_2027.
--
-- Langkah:
-- 1. Pastikan data contoh terpasang (contoh-isi.sql) dan migration 20261201003900 sudah dijalankan.
-- 2. Buat pengguna di Supabase Dashboard > Authentication > Users > Add user > Create new user,
--    centang "Auto Confirm User", dan isi kata sandi sendiri. Satu email untuk setiap baris daftar di bawah.
--    Satu kotak Gmail bisa dipakai untuk semuanya dengan alamat plus, misalnya nama+ketua@gmail.com.
-- 3. Isi daftar (email dan peran), lalu jalankan skrip ini sebagai owner database di SQL Editor.
--    Peran yang tidak diisi dilewati; skrip aman dijalankan ulang.
-- 4. Selesai menguji: jalankan uji-akun-nonaktifkan.sql, lalu hapus penggunanya di Dashboard.
--    contoh-hapus.sql juga mencabut penugasan dan izin mereka bersama seluruh periode CONTOH.
--
-- Izin di bawah adalah perkiraan untuk keperluan uji, BUKAN aturan resmi KPI. Ubah daftar izin di sini
-- kalau ingin mencoba susunan lain. Izin diberikan lewat keputusan F01 yang ditandatangani pejabat contoh
-- (Ketua atau Sekretaris CONTOH) dan dilaksanakan admin sistem, sama seperti akun sungguhan.
begin;
do $$
declare
  daftar jsonb := '[]';
  -- contoh isi:
  -- '[{"email":"nama+ketua@gmail.com","peran":"KETUA"},
  --   {"email":"nama+sekretaris@gmail.com","peran":"SEKRETARIS"},
  --   {"email":"nama+bendahara@gmail.com","peran":"BENDAHARA"},
  --   {"email":"nama+koord-iod@gmail.com","peran":"KOORDINATOR_IOD"},{"email":"nama+anggota-iod@gmail.com","peran":"ANGGOTA_IOD"},
  --   {"email":"nama+koord-ra@gmail.com","peran":"KOORDINATOR_RA"},{"email":"nama+anggota-ra@gmail.com","peran":"ANGGOTA_RA"},
  --   {"email":"nama+koord-pe@gmail.com","peran":"KOORDINATOR_PE"},{"email":"nama+anggota-pe@gmail.com","peran":"ANGGOTA_PE"},
  --   {"email":"nama+koord-mp@gmail.com","peran":"KOORDINATOR_MP"},{"email":"nama+anggota-mp@gmail.com","peran":"ANGGOTA_MP"}]'

  divisi jsonb := '{"IOD":"Intelijen & Operasional (CONTOH)","RA":"Riset & Analisis (CONTOH)","PE":"Pencegahan & Edukasi (CONTOH)","MP":"Media & Publikasi (CONTOH)"}';
  dasar text[] := array['WORKSPACE_READ','NOTIFICATION_READ','TASK_READ','TASK_CREATE','TASK_SUBMIT','MEETING_READ','KNOWLEDGE_READ','HANDOVER_READ','HANDOVER_ACCEPT'];
  semua text[] := array['WORKSPACE_READ','NOTIFICATION_READ','TASK_READ','TASK_CREATE','TASK_SUBMIT','TASK_REVIEW',
    'MEETING_READ','MEETING_MANAGE','FINANCE_READ','FINANCE_MANAGE','FINANCE_APPROVE_FINAL','EVALUATION_READ','EVALUATION_WRITE',
    'KNOWLEDGE_READ','KNOWLEDGE_WRITE','KNOWLEDGE_REVIEW','HANDOVER_READ','HANDOVER_ACCEPT','CONTENT_DRAFT_WRITE','CONTENT_REVIEW',
    'CONTENT_PUBLISH','ASSET_READ','ASPIRATION_TRIAGE','CASE_READ','CASE_MANAGE','CASE_REVIEW'];
  koordinator text[] := array['TASK_REVIEW','MEETING_MANAGE','EVALUATION_READ','EVALUATION_WRITE','KNOWLEDGE_WRITE','KNOWLEDGE_REVIEW','ASSET_READ'];
  izin_divisi jsonb := '{
    "KOORDINATOR_IOD":["CASE_READ","CASE_MANAGE","ASPIRATION_TRIAGE"], "ANGGOTA_IOD":["CASE_READ"],
    "KOORDINATOR_RA":["CASE_READ","CASE_REVIEW"],                       "ANGGOTA_RA":["CASE_READ","KNOWLEDGE_WRITE"],
    "KOORDINATOR_PE":["CONTENT_DRAFT_WRITE","CONTENT_REVIEW"],          "ANGGOTA_PE":["KNOWLEDGE_WRITE","CONTENT_DRAFT_WRITE"],
    "KOORDINATOR_MP":["CONTENT_DRAFT_WRITE","CONTENT_REVIEW","CONTENT_PUBLISH"], "ANGGOTA_MP":["KNOWLEDGE_WRITE","CONTENT_DRAFT_WRITE","ASSET_READ"]}';
  k uuid := 'c0a00000-0000-4000-8000-000000000001'; -- Ketua CONTOH, pejabat pemberi keputusan
  s uuid := 'c0a00000-0000-4000-8000-000000000002'; -- Sekretaris CONTOH, pejabat kedua
  oid uuid; pid uuid; admin_acc uuid; pengurus_role uuid; expiry timestamptz; starts timestamptz := now() - interval '5 minutes';
  entry jsonb; peran text; kode text; unit uuid; jabatan uuid; jabatan_kode text; jabatan_nama text;
  auth_id uuid; verified_email text; akun uuid; izin text[]; perm text; authority uuid; approver uuid; decision uuid;
  sah text[] := array['KETUA','SEKRETARIS','BENDAHARA','KOORDINATOR_IOD','ANGGOTA_IOD','KOORDINATOR_RA','ANGGOTA_RA','KOORDINATOR_PE','ANGGOTA_PE','KOORDINATOR_MP','ANGGOTA_MP'];
begin
  if jsonb_typeof(daftar) <> 'array' or jsonb_array_length(daftar) = 0 then raise exception 'Isi daftar email dan peran terlebih dahulu'; end if;
  select id into strict oid from org.organizations where code = 'KPI_PPMI_MESIR';
  select id, (ends_on + 1)::timestamptz into pid, expiry from org.periods where organization_id = oid and code = 'CONTOH';
  if pid is null then raise exception 'Periode CONTOH belum ada. Jalankan contoh-isi.sql dulu.'; end if;
  select a.id into admin_acc from identity.accounts a join identity.system_administrators sa on sa.account_id = a.id
    where a.email = 'kpippmimesirofficial@gmail.com' and sa.revoked_at is null;
  if admin_acc is null then raise exception 'Admin sistem kpippmimesirofficial@gmail.com belum aktif'; end if;
  insert into identity.roles(code, name, is_system_role) values ('PENGURUS', 'PENGURUS', true) on conflict (code) do nothing;
  select id into pengurus_role from identity.roles where code = 'PENGURUS';

  for entry in select * from jsonb_array_elements(daftar) loop
    peran := upper(trim(entry->>'peran'));
    if not (peran = any(sah)) then raise exception 'Peran % tidak dikenal. Pilihan: %', entry->>'peran', array_to_string(sah, ', '); end if;

    -- Unit dan jabatan di periode CONTOH.
    unit := null; kode := split_part(peran, '_', 2);
    if kode <> '' then
      insert into org.divisions(organization_id, code, name) values (oid, 'CONTOH_' || kode, divisi->>kode)
        on conflict (organization_id, code) do nothing;
      select id into unit from org.divisions where organization_id = oid and code = 'CONTOH_' || kode;
      jabatan_kode := 'CONTOH_' || kode || '_' || split_part(peran, '_', 1);
      jabatan_nama := initcap(lower(split_part(peran, '_', 1))) || ' ' || replace(divisi->>kode, ' (CONTOH)', '') || ' (CONTOH)';
    else
      jabatan_kode := 'CONTOH_' || peran;
      jabatan_nama := initcap(lower(peran)) || ' (CONTOH)';
    end if;
    select id into jabatan from org.positions where organization_id = oid and code = jabatan_kode;
    if jabatan is null then
      insert into org.positions(organization_id, code, name, division_id) values (oid, jabatan_kode, jabatan_nama, unit) returning id into jabatan;
    end if;

    -- Akun portal untuk pengguna Auth yang sudah dibuat di Dashboard.
    select id, lower(email) into auth_id, verified_email from auth.users
      where lower(email) = lower(trim(entry->>'email')) and email_confirmed_at is not null;
    if auth_id is null then raise exception 'Pengguna Auth % belum dibuat atau belum dikonfirmasi', entry->>'email'; end if;
    akun := null;
    insert into identity.accounts(auth_user_id, email, display_name, status)
      values (auth_id, verified_email, 'Uji ' || jabatan_nama, 'ACTIVE')
      on conflict (email) do update set display_name = excluded.display_name, status = 'ACTIVE', deactivated_at = null
      where identity.accounts.auth_user_id = excluded.auth_user_id
      returning id into akun;
    if akun is null then raise exception 'Email % sudah dipakai akun lain di portal; pakai email uji yang baru', verified_email; end if;
    insert into identity.account_roles(account_id, role_id) select akun, pengurus_role
      where not exists (select 1 from identity.account_roles r where r.account_id = akun and r.role_id = pengurus_role and (r.ends_at is null or r.ends_at > now()));
    update auth.users set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"kpi_access":true,"kpi_role":"PENGURUS","kpi_uji":true}'::jsonb
      where id = auth_id and coalesce(raw_app_meta_data->>'kpi_role', '') <> 'ADMIN_SISTEM';
    if not exists (select 1 from org.assignments where account_id = akun and period_id = pid) then
      insert into org.assignments(account_id, position_id, period_id, starts_on, ends_on, decision_reference)
        values (akun, jabatan, pid, current_date, expiry::date - 1, 'UJI: penugasan akun uji di periode CONTOH');
    end if;

    -- Ketua dan Sekretaris uji juga memegang mandat, supaya alur keputusan F01 bisa dicoba.
    if peran in ('KETUA', 'SEKRETARIS') and not exists (select 1 from governance.access_authorities where account_id = akun and period_id = pid and revoked_at is null) then
      insert into governance.access_authorities(account_id, organization_id, period_id, classifications, permissions, mandate_reference, starts_at, expires_at)
        values (akun, oid, pid, array['INTERNAL','TERBATAS','RAHASIA'], semua, 'UJI: mandat akun uji', starts, expiry);
    end if;

    izin := case
      when peran in ('KETUA', 'SEKRETARIS') then semua
      when peran = 'BENDAHARA' then dasar || array['FINANCE_READ','FINANCE_MANAGE','EVALUATION_READ','ASSET_READ']
      when peran like 'KOORDINATOR_%' then dasar || koordinator || array(select jsonb_array_elements_text(izin_divisi->peran))
      else dasar || array(select jsonb_array_elements_text(izin_divisi->peran)) end;
    approver := case when peran = 'KETUA' then s else k end;
    select id into authority from governance.access_authorities where period_id = pid and account_id = approver and revoked_at is null limit 1;
    if authority is null then raise exception 'Mandat pejabat CONTOH tidak ditemukan; pasang ulang contoh-isi.sql'; end if;
    foreach perm in array (select array_agg(distinct x) from unnest(izin) x) loop
      continue when exists (select 1 from identity.permission_grants where account_id = akun and period_id = pid and permission = perm and revoked_at is null);
      insert into governance.access_decisions(authority_id, recipient_account_id, organization_id, period_id, permission, classification, form_reference, mandate_reference,
        purpose, information_scope, decision_reference, approved_by_account_id, approved_at, starts_at, expires_at, review_due_at, implemented_by_account_id, implemented_at)
        values (authority, akun, oid, pid, perm, 'TERBATAS', 'F01-UJI', 'UJI: mandat pejabat CONTOH', 'Akun uji untuk mengecek portal', 'Seluruh data periode CONTOH',
          'UJI: keputusan akun uji', approver, starts, starts, expiry, now() + interval '30 days', admin_acc, now())
        returning id into decision;
      insert into identity.permission_grants(account_id, organization_id, period_id, permission, reason, decision_id, starts_at, expires_at, granted_by_account_id)
        values (akun, oid, pid, perm, 'UJI: izin akun uji', decision, starts, expiry, admin_acc);
    end loop;

    insert into audit.audit_events(action, module, entity_type, entity_id, result, request_id, metadata)
      values ('TEST_ACCOUNT_PREPARED', 'identity', 'account', akun, 'SUCCESS', 'manual:' || gen_random_uuid(),
        jsonb_build_object('role', peran, 'period', 'CONTOH', 'purpose', 'Uji manual per peran dan divisi'));
  end loop;
end $$;
select a.email, a.display_name, pos.name as jabatan, d.name as divisi, count(g.id) as jumlah_izin
from identity.accounts a
join org.assignments asg on asg.account_id = a.id
join org.periods p on p.id = asg.period_id and p.code = 'CONTOH'
join org.positions pos on pos.id = asg.position_id
left join org.divisions d on d.id = pos.division_id
left join identity.permission_grants g on g.account_id = a.id and g.period_id = p.id and g.revoked_at is null
where a.email not like '%@contoh.invalid'
group by a.email, a.display_name, pos.name, d.name
order by d.name nulls first, pos.name;
commit;
