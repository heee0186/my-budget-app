-- 14. 화면 오류 기록 (폰에서만 나는 오류를 찾으려고)
create table if not exists gagyebu.client_errors (
  id bigserial primary key, at timestamptz not null default now(),
  msg text, stack text, ua text, where_ text);
alter table gagyebu.client_errors enable row level security;
create policy client_errors_owner_ins on gagyebu.client_errors for insert to authenticated with check (gagyebu.is_owner());
create policy client_errors_owner_sel on gagyebu.client_errors for select to authenticated using (gagyebu.is_owner());
grant insert, select on gagyebu.client_errors to authenticated;
grant usage on sequence gagyebu.client_errors_id_seq to authenticated;
