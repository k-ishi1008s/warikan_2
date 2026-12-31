-- セッションヘッダーを行ごとに取得せず、一度だけ評価する。
alter policy departure_access on waliga_private.departures
  using (session_id in (
    select id from public.sessions
    where token = nullif(nullif((select current_setting('request.headers', true)), '')::jsonb ->> 'x-session-token', '')
  ))
  with check (session_id in (
    select id from public.sessions
    where token = nullif(nullif((select current_setting('request.headers', true)), '')::jsonb ->> 'x-session-token', '')
  ));
