-- 完了を取り消した送金の支払者だけを、同じトランザクションで参加に戻す。
-- 一時参加の立て替え登録では発火しない。旧版からの取り消しも同じ扱いとする。
set local lock_timeout = '5s';

create function waliga_private.restore_sender_on_undo()
returns trigger
language plpgsql security invoker set search_path = ''
as $$
begin
  update waliga_private.departures
    set away = false, version = version + 1
    where session_id = new.session_id and member_id = new.from_member_id and away;
  return new;
end;
$$;

revoke all on function waliga_private.restore_sender_on_undo() from public, anon, authenticated;

create trigger restore_sender_on_undo
  after update of cancelled_at on waliga_private.settlements
  for each row when (old.cancelled_at is null and new.cancelled_at is not null)
  execute function waliga_private.restore_sender_on_undo();
