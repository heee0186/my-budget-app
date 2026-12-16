-- 18. 월급날 이체표: 통장 목록, 통장별 이미 있는 돈, 그 밖에 넣을 돈, 마통 한도
--   기존 데이터는 지우지 않아요. 여러 번 실행해도 결과가 같아요.
create table if not exists gagyebu.accounts (
  id serial primary key,
  key text unique,                 -- 처음 만든 6개를 찾기 위한 이름표 (이름은 앱에서 바꿀 수 있어요)
  name text not null,
  bank text,
  sort int not null default 0,
  is_salary boolean not null default false,   -- 월급통장: 보내지 않고 '남겨두기'
  fill_amount int,                 -- 매달 채울 금액 (있으면 항목 합 대신 이 금액)
  created_at timestamptz not null default now());
create table if not exists gagyebu.account_balances (
  account_id int not null references gagyebu.accounts(id) on delete cascade,
  bill_month int not null, amount int not null default 0,
  updated_at timestamptz not null default now(), primary key (account_id, bill_month));
create table if not exists gagyebu.plan_months (
  bill_month int primary key, extra_in int not null default 0,
  updated_at timestamptz not null default now());

alter table gagyebu.plan_items add column if not exists account_id int references gagyebu.accounts(id) on delete set null;
alter table gagyebu.cards add column if not exists account_id int references gagyebu.accounts(id) on delete set null;
alter table gagyebu.loans add column if not exists limit_amount int;

do $$ declare t text; begin
  foreach t in array array['accounts','account_balances','plan_months'] loop
    execute format('alter table gagyebu.%I enable row level security', t);
    execute format('drop policy if exists "owner all" on gagyebu.%I', t);
    execute format('create policy "owner all" on gagyebu.%I for all to authenticated using (gagyebu.is_owner()) with check (gagyebu.is_owner())', t);
    execute format('grant select, insert, update, delete on gagyebu.%I to authenticated', t);
  end loop;
end $$;
grant usage on sequence gagyebu.accounts_id_seq to authenticated;

insert into gagyebu.accounts (key, name, bank, sort, is_salary, fill_amount) values
  ('salary', '월급통장', '농협', 1, true, null),
  ('fixed', '고정비통장', '농협', 2, false, null),
  ('nhcard', '농협카드통장', '농협', 3, false, null),
  ('pass', '스쳐간다 통장', '카카오뱅크', 4, false, null),
  ('kbasic', '카뱅기본통장', '카카오뱅크', 5, false, null),
  ('party', '파티통장', '카카오뱅크', 6, false, 30000)
on conflict (key) do nothing;

-- 기존 값 옮기기: 아직 통장이 안 정해진 것만
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'salary')
  where account_id is null and name = '청년적금';
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'kbasic')
  where account_id is null and name like '모임통장%';
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'party')
  where account_id is null and kind = 'subscription' and method = '카카오뱅크';
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'kbasic')
  where account_id is null and method = '카카오뱅크';
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'salary')
  where account_id is null and method = '월급 통장';
update gagyebu.plan_items set account_id = (select id from gagyebu.accounts where key = 'fixed')
  where account_id is null and method in ('계좌', '고정비 통장');
-- 롯데·농협·삼성으로 나가는 항목은 비워 둬요 (지금처럼 카드값에 포함)

update gagyebu.cards set account_id = (select id from gagyebu.accounts where key = 'pass')
  where account_id is null and id in ('lotte', 'samsung');
update gagyebu.cards set account_id = (select id from gagyebu.accounts where key = 'nhcard')
  where account_id is null and id = 'nh';

update gagyebu.loans set limit_amount = 3000000 where limit_amount is null and name = '마이너스통장';
