-- 17. 가계부 v2: 항목(쇼핑·식비·기타), 가게별 분류 규칙, 항목 예산, 카드 꼬리표·실적
create table if not exists gagyebu.categories (
  id serial primary key, name text not null, sort int not null default 0, active boolean not null default true,
  created_at timestamptz not null default now());
create table if not exists gagyebu.category_rules (
  merchant_key text primary key, category_id int not null references gagyebu.categories(id) on delete cascade,
  updated_at timestamptz not null default now());
create table if not exists gagyebu.category_budgets (
  category_id int not null references gagyebu.categories(id) on delete cascade, bill_month int not null, amount int not null,
  updated_at timestamptz not null default now(), primary key (category_id, bill_month));
alter table gagyebu.payments add column if not exists category_id int references gagyebu.categories(id) on delete set null;
alter table gagyebu.cards add column if not exists tag text;
alter table gagyebu.cards add column if not exists goal int;

do $$ declare t text; begin
  foreach t in array array['categories','category_rules','category_budgets'] loop
    execute format('alter table gagyebu.%I enable row level security', t);
    execute format('drop policy if exists "owner all" on gagyebu.%I', t);
    execute format('create policy "owner all" on gagyebu.%I for all to authenticated using (gagyebu.is_owner()) with check (gagyebu.is_owner())', t);
    execute format('grant select, insert, update, delete on gagyebu.%I to authenticated', t);
  end loop;
end $$;
grant usage on sequence gagyebu.categories_id_seq to authenticated;

insert into gagyebu.categories (name, sort)
select * from (values ('쇼핑', 1), ('식비', 2), ('기타', 3)) v(name, sort)
where not exists (select 1 from gagyebu.categories);
-- '빼기': 항목 계산에서 빼는 결제 (보험·통신요금 등). 목록에는 안 보이고 결제 칩에만 나와요
insert into gagyebu.categories (name, sort, active) select '빼기', 99, false
where not exists (select 1 from gagyebu.categories where name = '빼기');

update gagyebu.cards set tag = '주유', goal = 300000 where id = 'nh';
update gagyebu.cards set tag = '해외' where id = 'samsung';
