-- 16. 매달 받는 받을 돈(가족 폰 할부, 정기결제): 받은 달(청구월 yyyymm)을 따로 기록
alter table gagyebu.payments add column if not exists received_months integer[] not null default '{}';
alter table gagyebu.plan_items add column if not exists received_months integer[] not null default '{}';
