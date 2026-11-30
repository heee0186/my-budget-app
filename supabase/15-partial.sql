-- 15. 일부만 받을 돈 (보험처럼 238,200원 중 200,000원만 받는 경우)
--   reimbursed_amount: 받을 금액 (비어 있으면 전부), reimbursed_received: 이미 받았는지
alter table gagyebu.payments add column if not exists reimbursed_amount integer;
alter table gagyebu.payments add column if not exists reimbursed_received boolean not null default false;

create or replace function gagyebu.card_month(cid text, bm integer)
returns jsonb language plpgsql stable security definer set search_path = gagyebu, public as $function$
declare
  c gagyebu.cards; mine bigint := 0; back bigint := 0; budget int;
  p record; i record; n int; k int; mon int; bm0 int; share bigint; bk bigint;
  prev int := case when bm % 100 = 1 then bm - 89 else bm - 1 end;
  d date; amt int; dup boolean; ruled boolean; obm int;
begin
  select * into c from gagyebu.cards where id = cid;
  if not found then return null; end if;

  for p in select * from gagyebu.payments where card_id = cid and not hidden loop
    n := greatest(coalesce(p.months, 1), 1);
    bm0 := coalesce(p.first_bill_month, gagyebu.bill_month_of(cid, (p.paid_at at time zone 'Asia/Seoul')::date));
    if p.amount < 0 and p.first_bill_month is null then
      select coalesce(o.first_bill_month, gagyebu.bill_month_of(cid, (o.paid_at at time zone 'Asia/Seoul')::date)) into obm
      from gagyebu.payments o
      where o.card_id = cid and not o.hidden and o.amount = -p.amount and coalesce(o.months, 1) <= 1
        and o.paid_at <= p.paid_at and o.paid_at > p.paid_at - interval '90 days'
      order by o.paid_at desc limit 1;
      if obm is not null and (p.paid_at at time zone 'Asia/Seoul')::date <= make_date(obm / 100, obm % 100, c.pay_day) then
        bm0 := obm;
      end if;
      obm := null;
    end if;
    k := gagyebu.bm_diff(bm, bm0) + 1;
    continue when k < 1 or k > n;
    if n = 1 then share := p.amount;
    else
      mon := coalesce(p.monthly, floor(p.amount::numeric / n / c.installment_unit)::int * c.installment_unit);
      share := case when k = 1 then p.amount - mon * (n - 1) else mon end;
    end if;
    bk := 0;
    if p.reimbursed then
      bk := case when p.reimbursed_amount is not null and p.amount > 0
                 then round(share * least(1, p.reimbursed_amount::numeric / p.amount)) else share end;
    end if;
    back := back + bk; mine := mine + share - bk;
  end loop;

  for i in select * from gagyebu.plan_items
           where method = c.name and kind in ('fixed', 'subscription')
             and (start_month is null or start_month <= bm) and (end_month is null or end_month >= bm) loop
    amt := case when i.kind = 'subscription' then coalesce(i.total, i.amount) else i.amount end;
    begin
      d := case when coalesce(i.pay_day, c.cycle_start) >= c.cycle_start
                then make_date(prev / 100, prev % 100, least(coalesce(i.pay_day, c.cycle_start), 28))
                else make_date(bm / 100, bm % 100, least(i.pay_day, 28)) end;
    exception when others then continue;
    end;
    select exists (select 1 from gagyebu.payments x where x.card_id = cid and not x.hidden and x.amount = amt
                   and abs((x.paid_at at time zone 'Asia/Seoul')::date - d) <= 4) into dup;
    continue when dup;
    select exists (select 1 from gagyebu.reimburse_rules r where r.card_id = cid and r.amount = amt
                   and position(r.merchant_key in gagyebu.norm_merchant(i.name)) > 0) into ruled;
    if ruled then back := back + amt; else mine := mine + amt; end if;
  end loop;

  select b.amount into budget from gagyebu.budgets b where b.card_id = cid and b.bill_month <= bm
  order by b.bill_month desc limit 1;

  return jsonb_build_object('card', c.name, 'bill_month', bm, 'mine', mine, 'back', back,
    'budget', coalesce(budget, 0), 'left', coalesce(budget, 0) - mine,
    'pct', case when coalesce(budget, 0) > 0 then round(mine * 100.0 / budget) end);
end;
$function$;
