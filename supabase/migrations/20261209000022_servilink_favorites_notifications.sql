begin;

create table public.favorite_services (
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  service_id uuid not null references public.services on delete cascade,
  primary key (user_id, service_id)
);
alter table public.favorite_services enable row level security;
revoke all on public.favorite_services from anon, authenticated;
grant select, insert (service_id), delete on public.favorite_services to authenticated;
create policy favorites_read on public.favorite_services for select to authenticated
  using (user_id = (select auth.uid()));
create policy favorites_add on public.favorite_services for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (
    select 1 from public.services where id = service_id and publication_state = 'published'
  ));
create policy favorites_remove on public.favorite_services for delete to authenticated
  using (user_id = (select auth.uid()));

create table public.request_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient uuid not null references public.profiles on delete cascade,
  request_id uuid not null references public.requests on delete cascade,
  event text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index on public.request_notifications (recipient, created_at desc);
alter table public.request_notifications enable row level security;
revoke all on public.request_notifications from anon, authenticated;
grant select, update (read_at) on public.request_notifications to authenticated;
create policy notifications_read on public.request_notifications for select to authenticated
  using (recipient = (select auth.uid()));
create policy notifications_mark on public.request_notifications for update to authenticated
  using (recipient = (select auth.uid())) with check (recipient = (select auth.uid()));

create function servilink_private.notify_request_participant() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  request_key uuid;
  client_key uuid;
  provider_key uuid;
  recipient_key uuid;
  event_key text;
begin
  if tg_table_name = 'requests' then
    request_key := new.id;
    if tg_op = 'INSERT' then
      event_key := 'request';
    elsif new.work_history is distinct from old.work_history then
      event_key := new.work_history -> -1 ->> 'action';
    elsif new.status is distinct from old.status and new.status <> 'completed' then
      event_key := new.status;
    end if;
  elsif tg_table_name = 'request_quotes' then
    request_key := new.request_id;
    if tg_op = 'INSERT' then
      event_key := 'quote';
    elsif new.response in ('rejected', 'changes') and new.response is distinct from old.response then
      event_key := 'quote_' || new.response;
    end if;
  else
    request_key := new.request_id;
    event_key := 'message';
  end if;
  if event_key is null then return new; end if;
  select r.client_id, s.professional_id into client_key, provider_key
    from public.requests r join public.services s on s.id = r.service_id where r.id = request_key;
  recipient_key := case auth.uid() when client_key then provider_key when provider_key then client_key end;
  if recipient_key is not null then
    insert into public.request_notifications (recipient, request_id, event)
      values (recipient_key, request_key, event_key);
  end if;
  return new;
end;
$$;
revoke all on function servilink_private.notify_request_participant() from public;
create trigger notify_request after insert or update of status, work_history on public.requests
  for each row execute function servilink_private.notify_request_participant();
create trigger notify_quote after insert or update of response on public.request_quotes
  for each row execute function servilink_private.notify_request_participant();
create trigger notify_message after insert on public.request_messages
  for each row execute function servilink_private.notify_request_participant();

commit;
