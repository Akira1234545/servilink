begin;

create table public.request_quotes (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests on delete cascade,
  labor numeric(10,2) not null check (labor >= 0),
  materials numeric(10,2) not null check (materials >= 0),
  scope text not null check (char_length(btrim(scope)) between 1 and 1500),
  duration text not null check (char_length(btrim(duration)) between 1 and 120),
  valid_until timestamptz not null,
  response text not null default 'offered'
    check (response in ('offered', 'superseded', 'accepted', 'rejected', 'changes')),
  feedback text check (char_length(feedback) <= 1000),
  created_at timestamptz not null default now()
);
create index on public.request_quotes (request_id, created_at desc);
create unique index on public.request_quotes (request_id) where response = 'offered';
alter table public.request_quotes enable row level security;
revoke all on public.request_quotes from anon, authenticated;
grant select on public.request_quotes to authenticated;
create policy quote_read on public.request_quotes for select to authenticated
  using (exists (select 1 from public.requests where id = request_id));

create table public.request_messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1500),
  created_at timestamptz not null default now()
);
create index on public.request_messages (request_id, created_at);
alter table public.request_messages enable row level security;
revoke all on public.request_messages from anon, authenticated;
grant select, insert (request_id, body) on public.request_messages to authenticated;
create policy message_read on public.request_messages for select to authenticated
  using (exists (select 1 from public.requests where id = request_id));
create policy message_send on public.request_messages for insert to authenticated
  with check (author_id = (select auth.uid()) and
    exists (select 1 from public.requests where id = request_id and status in ('pending','accepted')));

create function public.offer_request_quote(target uuid, labor_amount numeric,
  material_amount numeric, work_scope text, estimated_duration text, expiry timestamptz)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.requests r join public.services s on s.id = r.service_id
    where r.id = target and s.professional_id = auth.uid() and r.status = 'pending'
    for update of r;
  if not found or expiry <= now() then
    raise exception 'La solicitud no admite una nueva cotización';
  end if;
  update public.request_quotes set response = 'superseded'
    where request_id = target and response = 'offered';
  insert into public.request_quotes(request_id, labor, materials, scope, duration, valid_until)
    values (target, labor_amount, material_amount, work_scope, estimated_duration, expiry);
end;
$$;
revoke all on function public.offer_request_quote(uuid,numeric,numeric,text,text,timestamptz) from public, anon;
grant execute on function public.offer_request_quote(uuid,numeric,numeric,text,text,timestamptz) to authenticated;

create function public.answer_request_quote(target uuid, answer text, note text)
returns void language plpgsql security definer set search_path = '' as $$
declare request_key uuid;
begin
  select r.id into request_key from public.requests r
    join public.request_quotes q on q.request_id = r.id
    where q.id = target and r.client_id = auth.uid() and r.status = 'pending'
    for update of r;
  if not found or answer is null or answer not in ('accepted','rejected','changes') then
    raise exception 'La cotización no admite esa respuesta';
  end if;
  update public.request_quotes set response = answer, feedback = nullif(btrim(note), '')
    where id = target and response = 'offered' and valid_until > now();
  if not found then raise exception 'La cotización ya no está vigente'; end if;
  if answer = 'accepted' then
    update public.requests set status = 'accepted' where id = request_key;
  end if;
end;
$$;
revoke all on function public.answer_request_quote(uuid,text,text) from public, anon;
grant execute on function public.answer_request_quote(uuid,text,text) to authenticated;

create function servilink_private.require_quote_acceptance() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.status = 'pending' and new.status = 'accepted'
    and exists (select 1 from public.request_quotes where request_id = old.id)
    and not exists (select 1 from public.request_quotes where request_id = old.id and response = 'accepted') then
    raise exception 'El cliente debe aceptar la cotización';
  end if;
  return new;
end;
$$;
create trigger require_quote_acceptance before update of status on public.requests
  for each row execute function servilink_private.require_quote_acceptance();

commit;
