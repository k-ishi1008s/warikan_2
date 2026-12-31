begin;
set local lock_timeout = '5s';

create schema waliga_private;
revoke all on schema waliga_private from public;
grant usage on schema waliga_private to anon, authenticated;

-- 既存のIDと同じ型を使う。元テーブルへの書き込みは行わない。
create table waliga_private.settlements as
  select s.id as session_id, m.id as from_member_id, m.id as to_member_id
  from public.sessions s cross join public.members m with no data;

alter table waliga_private.settlements
  alter column session_id set not null,
  alter column from_member_id set not null,
  alter column to_member_id set not null,
  add column id bigint generated always as identity primary key,
  add column amount_jpy bigint not null check (amount_jpy between 1 and 9007199254740991),
  add column created_at timestamptz not null default now(),
  add column cancelled_at timestamptz,
  add check (from_member_id <> to_member_id),
  add foreign key (session_id) references public.sessions(id) on delete cascade;
create index settlements_session_idx on waliga_private.settlements (session_id, id);
alter table waliga_private.settlements enable row level security;
revoke all on waliga_private.settlements from public, anon, authenticated;

-- waliga_private は Data API の公開対象に含めない。
grant select, insert (session_id, from_member_id, to_member_id, amount_jpy),
  update (cancelled_at) on waliga_private.settlements to anon, authenticated;
create policy settlement_access on waliga_private.settlements
  for all to anon, authenticated
  using (session_id in (
    select s.id from public.sessions s
    where s.token::text = nullif(nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-session-token', '')
  ));

-- 読み取り・完了・取り消しの共通窓口。共有リンクのトークンを毎回照合する。
create function public.session_settlements(
  p_session text, p_revision bigint default null,
  p_payment jsonb default null, p_undo bigint default null
) returns jsonb
language plpgsql security invoker set search_path = ''
as $$
declare
  sid public.sessions.id%type;
  sender public.members.id%type;
  recipient public.members.id%type;
  yen bigint;
  revision bigint;
  payments jsonb;
  token_header text := nullif(current_setting('request.headers', true),'')::jsonb ->> 'x-session-token';
begin
  select s.id into sid from public.sessions s
    where s.id::text = p_session and s.token::text = nullif(token_header, '');
  if not found then
    raise exception 'Invalid session' using errcode = '42501';
  end if;

  if p_payment is not null or p_undo is not null then
    -- 同じ表示から複数端末が同時に登録しても、一方だけを受け付ける。
    perform pg_advisory_xact_lock(hashtextextended('settlements:' || p_session, 0));
    select count(*) + count(cancelled_at) into revision
      from waliga_private.settlements where session_id = sid;
    if p_revision is distinct from revision then
      raise exception 'Settlement changed' using errcode = 'PT409';
    end if;
    if p_undo is not null then
      update waliga_private.settlements set cancelled_at = now()
        where session_id = sid and id = p_undo and cancelled_at is null;
      if not found or p_payment is not null then
        raise exception 'Invalid cancellation';
      end if;
    else
      select m.id into strict sender from public.members m
        where m.session_id = sid and m.id::text = (p_payment ->> 'from');
      select m.id into strict recipient from public.members m
        where m.session_id = sid and m.id::text = (p_payment ->> 'to');
      yen := (p_payment ->> 'amount')::bigint;

      -- 確認中に出費が変更された場合は、古い金額での登録を防ぐ。
      if (p_payment -> 'expenses') is distinct from (
        select coalesce(jsonb_object_agg(e.id, jsonb_build_array(
          e.payer_member_id, e.amount_jpy, e.beneficiaries)), '{}'::jsonb)
        from public.expenses e where e.session_id = sid
      ) then
        raise exception 'Expenses changed' using errcode = 'PT409';
      end if;

      insert into waliga_private.settlements(session_id, from_member_id, to_member_id, amount_jpy)
        values (sid, sender, recipient, yen);
    end if;
  end if;

  select count(*) + count(cancelled_at),
    coalesce(jsonb_agg(jsonb_build_object('id', id, 'from', from_member_id,
      'to', to_member_id, 'amount', amount_jpy, 'created_at', created_at)
      order by id desc) filter (where cancelled_at is null), '[]'::jsonb)
    into revision, payments from waliga_private.settlements where session_id = sid;
  return jsonb_build_object('revision', revision, 'payments', payments);
end;
$$;

revoke all on function public.session_settlements(text, bigint, jsonb, bigint) from public;
grant execute on function public.session_settlements(text, bigint, jsonb, bigint) to anon, authenticated;
notify pgrst, 'reload schema';
commit;

select 'waliga_setup_ok' as result;
