-- 13. 수집기 상태: 실제로 알림을 받아 본 폰의 신호를 먼저 봐요
--   (테스트용 가상폰이 보낸 신호 때문에 "알림 읽기 권한이 꺼져 있어요"라고 잘못 경고하지 않게)
create or replace function gagyebu.collector_status()
returns table(sent_at timestamptz, listener_enabled boolean, listener_alive boolean, battery_ok boolean, last_any_notif timestamptz, last_card_notif timestamptz, queue integer, last_payment timestamptz, review_count integer, legacy_last timestamptz, last_payslip timestamptz)
language sql stable security definer set search_path = gagyebu, money as $$
  select p.sent_at, p.listener_enabled, p.listener_alive, p.battery_ok,
         p.last_any_notif, p.last_card_notif, p.queue,
         (select max(created_at) from gagyebu.inbox where kind in ('payment', 'cancel')),
         (select count(*)::int from gagyebu.inbox where kind = 'review'),
         (select max(created_at) from money.notif_raw),
         (select max(created_at) from gagyebu.inbox where kind = 'payslip')
  from (select 1) one
  left join lateral (select * from gagyebu.pings order by (last_any_notif is not null) desc, sent_at desc limit 1) p on true
  where gagyebu.is_owner();
$$;
