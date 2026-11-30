-- 12. 결제 속보 3: 앱이 받은 숫자만으로 속보 창을 바로 그릴 수 있게
--   flash() 응답에 card_id, at(결제 시각), dday(사용 기간 끝까지 남은 날), others(같은 카드 오늘 다른 결제 2건) 추가

create or replace function gagyebu.flash(cid text)
returns jsonb language plpgsql stable security definer set search_path = gagyebu, public as $$
declare r gagyebu.inbox; pay gagyebu.payments; s jsonb; t timestamp; k text; same int; c gagyebu.cards; bm int; cend date; oth jsonb;
begin
  select * into r from gagyebu.inbox where client_id = cid and created_at > now() - interval '10 minutes';
  if not found or r.kind not in ('payment', 'cancel') or r.card_id is null then return null; end if;
  select * into pay from gagyebu.payments where source_ref = 'inbox:' || r.id;
  select * into c from gagyebu.cards where id = r.card_id;
  t := coalesce(r.approved_at, r.posted_at, now()) at time zone 'Asia/Seoul';
  k := gagyebu.norm_merchant(r.merchant);
  select count(*) into same from gagyebu.payments x
  where not x.hidden and x.amount > 0 and k <> ''
    and (x.paid_at at time zone 'Asia/Seoul')::date = t::date
    and (position(k in gagyebu.norm_merchant(x.merchant)) > 0 or position(gagyebu.norm_merchant(x.merchant) in k) > 0);
  bm := gagyebu.bill_month_of(r.card_id, t::date);
  cend := make_date(bm / 100, bm % 100, 1) + (c.cycle_start - 2);   -- 사용 기간 마지막 날 (결제 달의 시작일 하루 전)
  select coalesce(jsonb_agg(o), '[]') into oth from (
    select x.paid_at, x.merchant, x.memo, x.amount from gagyebu.payments x
    where x.card_id = r.card_id and not x.hidden and x.amount > 0 and x.id is distinct from pay.id
      and (x.paid_at at time zone 'Asia/Seoul')::date = t::date
    order by x.paid_at desc limit 2) o;
  s := gagyebu.card_month(r.card_id, bm);
  return s || jsonb_build_object('kind', r.kind, 'amount', r.amount, 'merchant', r.merchant,
    'months', coalesce(r.months, 1), 'reimbursed', coalesce(pay.reimbursed, false),
    'pay_id', pay.id, 'same_today', same, 'hour', extract(hour from t)::int,
    'via_spay', coalesce(r.via_spay, false), 'card_id', r.card_id,
    'at', coalesce(r.approved_at, r.posted_at), 'dday', greatest(0, cend - (now() at time zone 'Asia/Seoul')::date + 1),
    'others', oth);
end;
$$;
revoke all on function gagyebu.flash(text) from public;
grant execute on function gagyebu.flash(text) to anon, authenticated;
