begin;

alter table public.services add column publication_state text not null default 'published'
  check (publication_state in ('draft', 'published', 'paused', 'archived'));
grant insert (publication_state), update (publication_state) on public.services to authenticated;

create schema if not exists servilink_private;
grant usage on schema servilink_private to authenticated;
create function servilink_private.is_service_customer(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.requests
    where service_id = target and client_id = auth.uid());
$$;
revoke all on function servilink_private.is_service_customer(uuid) from public;
grant execute on function servilink_private.is_service_customer(uuid) to authenticated;

drop policy services_read on public.services;
create policy services_read on public.services for select to authenticated
  using (publication_state = 'published' or professional_id = (select auth.uid())
    or servilink_private.is_service_customer(id));

drop policy requests_create on public.requests;
create policy requests_create on public.requests for insert to authenticated with check (
  client_id = (select auth.uid()) and status = 'pending' and exists (
    select 1 from public.services where id = service_id
      and publication_state = 'published' and professional_id <> (select auth.uid())
  )
);

commit;
