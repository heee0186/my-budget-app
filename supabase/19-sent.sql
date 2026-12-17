-- 카드값 화면 '보낼 돈'에서 옮긴 통장 체크 (달마다)
alter table gagyebu.plan_months add column if not exists sent int[] not null default '{}';
