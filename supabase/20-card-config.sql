-- 카드 설정을 코드에서 표로: 카드 색, 기준 카드(화면 제목 달·항목별 기간을 이 카드 기간으로)
alter table gagyebu.cards add column if not exists color text;
alter table gagyebu.cards add column if not exists is_ref boolean not null default false;
-- 기존 카드 값 (예전 color 값은 화면에서 안 쓰던 것이라 브랜드 색으로 덮어요. 새로 쓰는 사람은 설정에서 정해요)
update gagyebu.cards set color = case id when 'lotte' then '#da291c' when 'nh' then '#00965e' when 'samsung' then '#1a3fa6' end,
  is_ref = (id = 'lotte') where id in ('lotte', 'nh', 'samsung');
