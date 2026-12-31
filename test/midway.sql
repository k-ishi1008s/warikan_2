-- 2人の途中精算・差額・再参加・競合を検証し、作成した行をすべて巻き戻す。
-- 既存のSupabaseスキーマと全マイグレーションを適用したDBで実行する。
do $$
declare
  event_id uuid := gen_random_uuid();
  test_token text := gen_random_uuid()::text;
  a bigint;
  b bigint;
  c bigint;
  bill_id bigint;
  batch jsonb;
  ledger jsonb;
  payment_id bigint;
begin
  begin
    insert into public.sessions (id, token, title) values (event_id, test_token, 'midway-rollback-check');
    insert into public.members (session_id, name, active) values (event_id, 'A', true) returning id into a;
    insert into public.members (session_id, name, active) values (event_id, 'B', true) returning id into b;
    insert into public.members (session_id, name, active) values (event_id, 'C', true) returning id into c;
    insert into public.expenses (session_id, payer_member_id, amount_jpy, beneficiaries)
      values (event_id, c, 9000, array[a,b,c]) returning id into bill_id;
    batch := jsonb_build_object(
      'expenses', jsonb_build_object(bill_id, jsonb_build_array(c, 9000, array[a,b,c])),
      'payments', jsonb_build_array(
        jsonb_build_object('from',a,'to',c,'amount',3000),
        jsonb_build_object('from',b,'to',c,'amount',3000)
      )
    );

    set local role anon;
    perform set_config('request.headers', '{}', true);
    begin
      perform public.midway_settlements(event_id::text);
      raise exception 'Missing token was accepted';
    exception when sqlstate '42501' then
      if sqlerrm <> 'Invalid session' then raise; end if;
    end;
    perform set_config('request.headers', jsonb_build_object('x-session-token', test_token)::text, true);
    begin
      perform public.midway_settlements(event_id::text, 0, jsonb_set(batch,'{payments,1,amount}','4000'));
      raise exception 'Invalid amount was accepted';
    exception when sqlstate 'PT409' then null;
    end;

    ledger := public.midway_settlements(event_id::text, 0, batch);
    if ledger->'departed' is distinct from to_jsonb(array[a,b])
      or jsonb_array_length(ledger->'payments') <> 2 then raise exception 'Unexpected batch'; end if;

    begin
      perform public.midway_settlements(event_id::text, 0, batch);
      raise exception 'Duplicate batch was accepted';
    exception when sqlstate 'PT409' then null;
    end;

    ledger := public.midway_settlements(event_id::text, (ledger->>'revision')::bigint,
      p_expense => jsonb_build_object('payer_member_id', c, 'amount_jpy', 600, 'beneficiaries', array[a,c]));
    if ledger->'departed' is distinct from to_jsonb(array[a,b])
      then raise exception 'One-off expense restored a sender'; end if;
    batch := jsonb_build_object(
      'expenses', (select jsonb_object_agg(id, jsonb_build_array(payer_member_id,amount_jpy,beneficiaries))
        from public.expenses where session_id=event_id),
      'payments', jsonb_build_array(jsonb_build_object('from',a,'to',c,'amount',300))
    );
    ledger := public.midway_settlements(event_id::text, (ledger->>'revision')::bigint, batch);
    if jsonb_array_length(ledger->'payments') <> 3 or ledger->'departed' is distinct from to_jsonb(array[a,b])
      then raise exception 'Unexpected additional payment'; end if;

    -- A の追加分だけを取り消す。A の前回の精算と B の離脱はそのまま。
    select (p->>'id')::bigint into strict payment_id from jsonb_array_elements(ledger->'payments') p
      where (p->>'from')::bigint = a and (p->>'amount')::bigint = 300;
    ledger := public.midway_settlements(event_id::text, (ledger->>'revision')::bigint, p_undo => payment_id);
    if ledger->'departed' is distinct from to_jsonb(array[b]) or jsonb_array_length(ledger->'payments') <> 2
       or exists (select from jsonb_array_elements(ledger->'payments') p where (p->>'amount')::bigint <> 3000)
      then raise exception 'Unexpected undo'; end if;
    if ledger is distinct from public.midway_settlements(event_id::text)
      then raise exception 'Undo did not persist'; end if;

    select (p->>'id')::bigint into strict payment_id from jsonb_array_elements(ledger->'payments') p
      where (p->>'from')::bigint = b;
    ledger := public.midway_settlements(event_id::text, (ledger->>'revision')::bigint, p_undo => payment_id);
    if ledger->'departed' is distinct from '[]'::jsonb or jsonb_array_length(ledger->'payments') <> 1
      then raise exception 'Second sender not restored'; end if;

    raise exception 'Rollback test rows' using errcode = 'Z1001';
  exception when sqlstate 'Z1001' then null;
  end;
  if exists (select 1 from public.sessions where id=event_id) then raise exception 'Rollback failed'; end if;
end;
$$;
