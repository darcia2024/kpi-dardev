begin;
-- The access context lists division codes only, so the portal showed "Divisi IOD" instead of the division's name.
-- Division names are organisation structure, not confidential; only divisions of organisations the account
-- already belongs to (or administers) are listed.
alter function public.kpi_access_context() rename to kpi_access_context_before_division_names;
revoke all on function public.kpi_access_context_before_division_names() from public,anon,authenticated,service_role;
create function public.kpi_access_context() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb:=public.kpi_access_context_before_division_names();
begin
 if result is null then return null; end if;
 return result||jsonb_build_object('divisions',(select coalesce(jsonb_agg(jsonb_build_object('organizationCode',o.code,'code',d.code,'name',d.name) order by o.code,d.name),'[]'::jsonb)
  from org.divisions d join org.organizations o on o.id=d.organization_id
  where o.code in (select s->>'organizationCode' from jsonb_array_elements(
   coalesce(result->'memberships','[]'::jsonb)||coalesce(result->'grants','[]'::jsonb)||coalesce(result->'managedScopes','[]'::jsonb)||coalesce(result->'superAdminScopes','[]'::jsonb)) s)));
end $$;
revoke all on function public.kpi_access_context() from public,anon;
grant execute on function public.kpi_access_context() to authenticated,service_role;
notify pgrst,'reload schema';
commit;
