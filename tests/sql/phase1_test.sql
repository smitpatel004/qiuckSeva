-- Phase 1 booking rules. Run after prelude.sql, schema.sql and the migration.
\set ON_ERROR_STOP on
insert into auth.users values ('00000000-0000-0000-0000-00000000000a'),('00000000-0000-0000-0000-00000000000b'),('00000000-0000-0000-0000-00000000000c');
insert into public.admins values ('00000000-0000-0000-0000-00000000000c');
update public.settings set diag_fee = 199, travel_fee = 99, flat = 29;

-- helpers, as superuser
create function pg_temp.as_user(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub', u, false) $$;
create function pg_temp.expect_error(q text, msg text) returns void language plpgsql as $$
begin execute q; raise exception 'expected error "%" but the call worked: %', msg, q;
exception when others then if sqlerrm not like '%' || msg || '%' then raise exception 'expected "%" got "%"', msg, sqlerrm; end if; end $$;
grant execute on function pg_temp.expect_error(text,text) to authenticated;

-- shop owner B registers, admin approves, B adds a service and allows 1 job per slot
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select public.register_vendor('Test Fix', 'Ravi', '9999999999', 'Bopal', 45, array['laptop']) as vendor \gset
insert into public.items(vendor_id, cat, name, price, mins) values (:vendor, 'laptop', 'Laptop check-up', 300, 45);
update public.vendors set slot_cap = 1 where id = :vendor;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000c'); select public.admin_vendor(:vendor, 'live');
select id as item from public.items limit 1 \gset

-- customer A books an instant visit; a second instant booking hits the slot limit
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.place_order(:vendor, jsonb_build_object(:'item', 1), 'Asha', '9888888888', '12 Test Road', 'Instant, about 45 min', 'upi', 329) as o1 \gset
select pg_temp.expect_error(format($q$select public.place_order(%s, '{"%s":1}', 'Asha', '9888888888', '12 Test Road', 'Instant, about 45 min', 'upi', 329)$q$, :vendor, :item), 'This time slot is full');
-- the old 8-argument call the live site makes still works, with a scheduled slot
select public.place_order(:vendor, jsonb_build_object(:'item', 1), 'Asha', '9888888888', '12 Test Road', 'Thu, 25 Dec, 12 to 4 PM', 'cash', 329) as o2 \gset
select public.place_order(p_vendor => :vendor, p_items => jsonb_build_object(:'item', 2), p_name => 'Asha', p_phone => '9888888888', p_addr => '12 Test Road', p_slot => 'Fri, 26 Dec, 9 AM to 12 PM', p_pay => 'upi', p_fee => 629, p_slot_at => now() + interval '1 day') as o3 \gset
select * from public.slot_load(:vendor) order by 1;

-- shop: accept o1, cannot cancel without a reason, can with one (strike)
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select public.order_action(:o1, 'accepted');
select pg_temp.expect_error(format($q$select public.order_action(%s, 'shop_cancelled')$q$, :o1), 'Please tell the customer why');
select public.order_action(p_order => :o1, p_to => 'shop_cancelled', p_reason => 'Technician is unwell today');
reset role; select strikes, slot_cap from public.vendors where id = :vendor;
select st, reason from public.orders where id = :o1;

-- o2: accepted, on the way, customer no-show too early is refused
set role authenticated; select public.order_action(:o2, 'accepted'); select public.order_action(:o2, 'onway');
select pg_temp.expect_error(format($q$select public.order_action(%s, 'noshow_customer')$q$, :o2), '15 minutes after you started');
reset role; update public.order_events set at = at - interval '20 minutes' where order_id = :o2 and to_st = 'onway';
set role authenticated; select public.order_action(:o2, 'noshow_customer');
reset role; select st, outcome_fee from public.orders where id = :o2;

-- o3: customer marks technician no-show too early, then after the visit time
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000b'); select public.order_action(:o3, 'accepted');
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select pg_temp.expect_error(format($q$select public.order_action(%s, 'noshow_shop')$q$, :o3), 'minutes after the visit time');
reset role; update public.orders set slot_at = now() - interval '31 minutes' where id = :o3;
set role authenticated; select public.order_action(:o3, 'noshow_shop');
reset role; select st, (select strikes from public.vendors where id = :vendor) strikes from public.orders where id = :o3;

-- o4: full repair path with a pause for a part, then not fixable
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.place_order(:vendor, jsonb_build_object(:'item', 1), 'Asha', '9888888888', '12 Test Road', 'Instant, about 45 min', 'upi', 329) as o4 \gset
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select public.order_action(:o4, 'accepted'); select public.order_action(:o4, 'onway');
reset role; select otp from public.order_otps where order_id = :o4 \gset
set role authenticated;
select public.order_action(:o4, 'started', '9999') = 'wrong' as wrong_otp_refused;
select public.order_action(:o4, 'started', :'otp');
select pg_temp.expect_error(format($q$select public.order_action(%s, 'waiting')$q$, :o4), 'which part and when');
select public.order_action(p_order => :o4, p_to => 'waiting', p_reason => 'Keyboard arrives Saturday');
select public.add_part(:o4, 'Keyboard', 1200);
select public.order_action(:o4, 'started');
select public.order_action(p_order => :o4, p_to => 'unfixable', p_reason => 'Motherboard is dead');
reset role; select st, outcome_fee, reason from public.orders where id = :o4;
select st from public.order_parts where order_id = :o4;
-- customer can review a Not fixable visit
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.review_order(:o4, 3, 'Honest diagnosis');
-- customer sees the history; another user does not
select count(*) as events_seen_by_customer from public.order_events where order_id = :o4;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000c');
reset role; insert into auth.users values ('00000000-0000-0000-0000-00000000000d');
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000d');
select count(*) as events_seen_by_stranger from public.order_events;
reset role;
select to_st, role, reason from public.order_events where order_id = :o4 order by id;

-- expiry: an old instant booking expires, a fresh scheduled one stays
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.place_order(:vendor, jsonb_build_object(:'item', 1), 'Asha', '9888888888', '12 Test Road', 'Instant, about 45 min', 'upi', 329) as o5 \gset
select public.place_order(:vendor, jsonb_build_object(:'item', 1), 'Asha', '9888888888', '12 Test Road', 'Sat, 27 Dec, 4 to 8 PM', 'upi', 329, now() + interval '3 days') as o6 \gset
reset role; update public.orders set created_at = now() - interval '16 minutes' where id in (:o5, :o6);
select private.expire_orders() as expired_count;
select id = :o5 as is_o5, st from public.orders where id in (:o5, :o6) order by id;

-- customer cancels while on the way: travel fee
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select public.order_action(:o6, 'accepted'); select public.order_action(:o6, 'onway');
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a'); select public.order_action(:o6, 'cancelled');
reset role; select st, outcome_fee from public.orders where id = :o6;
set role authenticated; select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
select * from public.sales_report('shop', 'day');
-- a stranger cannot act on a booking
select pg_temp.as_user('00000000-0000-0000-0000-00000000000d');
select pg_temp.expect_error(format($q$select public.order_action(%s, 'accepted')$q$, :o5), 'not allowed');
select pg_temp.expect_error($q$select public.admin_rules(1,1,15,30)$q$, 'Admins only');
reset role;
select 'ALL PHASE 1 CHECKS PASSED' as result;
