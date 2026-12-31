-- 既存の精算とメンバーの表示設定はそのままに、途中離脱だけを管理する。
set local lock_timeout = '5s';

create table waliga_private.departures as
  select s.id as session_id, m.id as member_id
  from public.sessions s cross join public.members m with no data;
alter table waliga_private.departures
  add primary key (session_id, member_id),
  add foreign key (session_id) references public.sessions(id) on delete cascade,
  add column away boolean not null default true,
  add column version bigint not null default 1;
alter table waliga_private.departures enable row level security;
revoke all on waliga_private.departures from public, anon, authenticated;
grant select, insert (session_id, member_id), update (away, version)
  on waliga_private.departures to anon, authenticated;
create policy departure_access on waliga_private.departures
  for all to anon, authenticated
  using (session_id in (
    select id from public.sessions
    where token = (select nullif(nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-session-token', ''))
  ))
  with check (session_id in (
    select id from public.sessions
    where token = (select nullif(nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-session-token', ''))
  ));

-- 旧版と同じロックと送金履歴を使う。出費の登録と離脱の順序もここで確定する。
create function public.midway_settlements(
  p_session text, p_revision bigint default null, p_batch jsonb default null,
  p_undo bigint default null, p_rejoin bigint default null, p_expense jsonb default null
) returns jsonb
language plpgsql security invoker set search_path = ''
as $$
declare
  sid public.sessions.id%type;
  ledger jsonb;
  away_ids jsonb;
  changes bigint;
  actions int := num_nonnulls(p_batch, p_undo, p_rejoin, p_expense);
  routes jsonb;
  bill public.expenses%rowtype;
begin
  select s.id into sid from public.sessions s
    where s.id::text = p_session
      and s.token = nullif(nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-session-token', '');
  if not found then
    raise exception 'Invalid session' using errcode = '42501';
  end if;

  if actions = 0 then
    perform pg_advisory_xact_lock_shared(hashtextextended('settlements:' || p_session, 0));
  elsif actions = 1 then
    perform pg_advisory_xact_lock(hashtextextended('settlements:' || p_session, 0));
  else
    raise exception 'Conflicting actions' using errcode = '22023';
  end if;

  ledger := public.session_settlements(p_session);
  if actions = 1 then
    select coalesce(sum(version), 0) into changes
      from waliga_private.departures where session_id = sid;
    if p_revision is distinct from (ledger->>'revision')::bigint + changes then
      raise exception 'Settlement changed' using errcode = 'PT409';
    end if;
  end if;

  if p_undo is not null then
    -- 取り消すのはその送金だけ。再参加の操作とは分ける。
    ledger := public.session_settlements(p_session, (ledger->>'revision')::bigint, null, p_undo);
  elsif p_rejoin is not null then
    update waliga_private.departures set away = false, version = version + 1
      where session_id = sid and member_id = p_rejoin and away;
    if not found then raise exception 'Departure changed' using errcode = 'PT409'; end if;
  elsif p_expense is not null then
    -- 離脱中でも利用者が明示的に選んだ今回の立て替えには参加できる。
    bill := jsonb_populate_record(null::public.expenses, p_expense);
    if bill.payer_member_id is null or coalesce(bill.amount_jpy,0) <= 0
       or coalesce(cardinality(bill.beneficiaries),0) = 0
       or not exists (select 1 from public.members where id = bill.payer_member_id and session_id = sid and active)
       or cardinality(bill.beneficiaries) <> (select count(*) from public.members
             where session_id = sid and active and id = any(bill.beneficiaries)) then
      raise exception 'Invalid expense' using errcode = '22023';
    end if;
    insert into public.expenses(session_id, payer_member_id, amount_jpy, beneficiaries, memo)
      values (sid, bill.payer_member_id, bill.amount_jpy, bill.beneficiaries, bill.memo);
  elsif p_batch is not null then
    if jsonb_typeof(p_batch->'payments') is distinct from 'array'
       or jsonb_array_length(p_batch->'payments') not between 1 and 100 then
      raise exception 'Invalid payment list' using errcode = '22023';
    end if;
    if (p_batch->'expenses') is distinct from (
      select coalesce(jsonb_object_agg(e.id, jsonb_build_array(
        e.payer_member_id, e.amount_jpy, e.beneficiaries)), '{}'::jsonb)
      from public.expenses e where e.session_id = sid
    ) then
      raise exception 'Expenses changed' using errcode = 'PT409';
    end if;

    -- settlement.js と同じ端数処理。支払・受取それぞれを残高順に並べ、
    -- 累積金額の区間が重なる分だけを送金する。選んだ人の全経路を検証する。
    with bills as (
      select e.*, cardinality(e.beneficiaries) as n from public.expenses e
      where e.session_id = sid and cardinality(e.beneficiaries) > 0
    ), entries(member, delta) as (
      select payer_member_id, amount_jpy from bills
      union all
      select m, -(amount_jpy / n + (row_number() over (partition by id order by m) <= amount_jpy % n)::int)
      from bills cross join lateral unnest(beneficiaries) as person(m)
      union all
      select from_member_id, amount_jpy from waliga_private.settlements
        where session_id = sid and cancelled_at is null
      union all
      select to_member_id, -amount_jpy from waliga_private.settlements
        where session_id = sid and cancelled_at is null
    ), balances as (
      select member, sum(delta) as net from entries group by member having sum(delta) <> 0
    ), ranges as (
      select member, net, sum(abs(net)) over (partition by sign(net) order by abs(net) desc, member) as hi
      from balances
    ), expected as (
      select a.member as sender, b.member as recipient,
        least(a.hi,b.hi) - greatest(a.hi + a.net,b.hi - b.net) as yen
      from ranges a cross join ranges b
      where a.net < 0 and b.net > 0 and a.member in (
        select (p->>'from')::bigint from jsonb_array_elements(p_batch->'payments') as request(p)
      )
    )
    select jsonb_agg(jsonb_build_object('from',sender,'to',recipient,'amount',yen) order by sender,recipient)
      into routes from expected where yen > 0;

    if routes is null or routes is distinct from (
      select jsonb_agg(p order by (p->>'from')::bigint, (p->>'to')::bigint)
        from jsonb_array_elements(p_batch->'payments') as request(p)
    ) then
      raise exception 'Payment routes changed' using errcode = 'PT409';
    end if;

    insert into waliga_private.settlements(session_id, from_member_id, to_member_id, amount_jpy)
      select sid, a.id, b.id, r.amount from jsonb_to_recordset(routes) r("from" bigint,"to" bigint,amount bigint)
      join public.members a on a.id = r."from" and a.session_id = sid
      join public.members b on b.id = r."to" and b.session_id = sid;
    get diagnostics changes = row_count;
    if changes <> jsonb_array_length(routes) then
      raise exception 'Member changed' using errcode = 'PT409';
    end if;

    insert into waliga_private.departures as d (session_id, member_id)
      select distinct sid, (p->>'from')::bigint from jsonb_array_elements(routes) as request(p)
      on conflict (session_id, member_id) do update
        set away = true, version = d.version + 1 where not d.away;
    ledger := public.session_settlements(p_session);
  end if;

  select coalesce(sum(version), 0),
    coalesce(jsonb_agg(member_id order by member_id) filter (where away), '[]'::jsonb)
    into changes, away_ids from waliga_private.departures where session_id = sid;
  return ledger || jsonb_build_object('revision',(ledger->>'revision')::bigint + changes, 'departed',away_ids);
end;
$$;

revoke all on function public.midway_settlements(text,bigint,jsonb,bigint,bigint,jsonb) from public;
grant execute on function public.midway_settlements(text,bigint,jsonb,bigint,bigint,jsonb) to anon, authenticated;
notify pgrst, 'reload schema';
