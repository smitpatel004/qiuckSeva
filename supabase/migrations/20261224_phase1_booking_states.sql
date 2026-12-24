-- Phase 1: booking outcomes for when things go wrong, a status history,
-- automatic expiry, slot limits and admin-set visit fees.
-- Safe to run on the live database: the current site keeps working, because
-- order_action and place_order still accept the arguments it sends today.

-- -------------------------------------------------------------- settings
alter table public.settings
  add column if not exists diag_fee integer not null default 0,
  add column if not exists travel_fee integer not null default 0,
  add column if not exists accept_mins integer not null default 15,
  add column if not exists noshow_mins integer not null default 30;
alter table public.settings
  add constraint settings_diag_fee_check check (diag_fee between 0 and 10000),
  add constraint settings_travel_fee_check check (travel_fee between 0 and 10000),
  add constraint settings_accept_mins_check check (accept_mins between 5 and 240),
  add constraint settings_noshow_mins_check check (noshow_mins between 10 and 240);

-- --------------------------------------------------------------- vendors
alter table public.vendors
  add column if not exists strikes integer not null default 0,
  add column if not exists slot_cap integer not null default 2;
alter table public.vendors add constraint vendors_slot_cap_check check (slot_cap between 1 and 20);
grant update (open, slot_cap) on public.vendors to authenticated;

-- ---------------------------------------------------------------- orders
alter table public.orders
  add column if not exists slot_at timestamp with time zone,
  add column if not exists outcome_fee integer not null default 0,
  add column if not exists reason text;
alter table public.orders drop constraint orders_st_check;
alter table public.orders
  add constraint orders_st_check check (st = any (array['placed','accepted','onway','started','waiting','done',
    'rejected','cancelled','expired','shop_cancelled','noshow_shop','noshow_customer','unfixable'])),
  add constraint orders_outcome_fee_check check (outcome_fee between 0 and 10000),
  add constraint orders_reason_check check (char_length(reason) between 1 and 300);

-- --------------------------------------------------------- status history
create table if not exists public.order_events (
  id bigint generated always as identity primary key,
  order_id bigint not null references public.orders(id) on delete cascade,
  from_st text,
  to_st text not null,
  actor uuid,
  role text not null,
  reason text,
  at timestamp with time zone not null default now()
);
create index if not exists order_events_order_id_idx on public.order_events(order_id);
alter table public.order_events enable row level security;
create policy r on public.order_events for select to authenticated using (private.sees_order(order_id));
grant select on public.order_events to authenticated;

create or replace function private.log_order_event()
 returns trigger language plpgsql security definer set search_path to ''
as $function$
declare a uuid := auth.uid();
begin
 if tg_op = 'UPDATE' and new.st is not distinct from old.st then return new; end if;
 insert into public.order_events(order_id, from_st, to_st, actor, role, reason)
 values (new.id, case when tg_op = 'UPDATE' then old.st end, new.st, a,
  case when a is null then 'system'
       when a = new.customer_id then 'customer'
       when exists(select 1 from public.vendors where id = new.vendor_id and owner_id = a) then 'shop'
       when exists(select 1 from public.admins where user_id = a) then 'admin'
       else 'other' end,
  nullif(current_setting('qs.reason', true), ''));
 return new;
end $function$;
drop trigger if exists log_order_event on public.orders;
create trigger log_order_event after insert or update of st on public.orders
 for each row execute function private.log_order_event();

-- ------------------------------------------------------- booking steps
drop function if exists public.order_action(bigint, text, text);
create or replace function public.order_action(p_order bigint, p_to text, p_otp text default null, p_reason text default null)
 returns text language plpgsql security definer set search_path to ''
as $function$
declare o public.orders; t private.otp_tries; s public.settings; mine boolean; me boolean;
 r text := nullif(trim(p_reason), ''); v_fee int := 0; strike boolean := false; went timestamptz;
begin
 select * into o from public.orders where id = p_order for update;
 if not found then raise exception 'Booking not found'; end if;
 select * into s from public.settings where id = 1;
 mine := private.owns(o.vendor_id);
 me := o.customer_id = auth.uid();
 if char_length(r) > 300 then raise exception 'Please keep the reason under 300 characters'; end if;

 if me and p_to = 'cancelled' and o.st in ('placed', 'accepted') then null;
 elsif me and p_to = 'cancelled' and o.st = 'onway' then v_fee := s.travel_fee;
 elsif me and p_to = 'noshow_shop' and o.st in ('accepted', 'onway') then
  if now() < coalesce(o.slot_at, o.created_at) + make_interval(mins => s.noshow_mins) then
   raise exception 'You can mark this % minutes after the visit time', s.noshow_mins; end if;
  strike := true;
 elsif mine and o.st = 'placed' and p_to in ('accepted', 'rejected') then null;
 elsif mine and o.st = 'accepted' and p_to = 'onway' then null;
 elsif mine and o.st in ('accepted', 'onway') and p_to = 'shop_cancelled' then
  if r is null then raise exception 'Please tell the customer why'; end if;
  strike := true;
 elsif mine and o.st = 'onway' and p_to = 'noshow_customer' then
  select max(e.at) into went from public.order_events e where e.order_id = p_order and e.to_st = 'onway';
  if now() < coalesce(went, now()) + interval '15 minutes' then
   raise exception 'You can mark this 15 minutes after you started travelling'; end if;
  v_fee := s.travel_fee;
 elsif mine and o.st = 'onway' and p_to = 'started' then
  select * into t from private.otp_tries where order_id = p_order for update;
  if t.locked_until > now() then return 'locked'; end if;
  if p_otp is distinct from (select otp from public.order_otps where order_id = p_order) then
   update private.otp_tries set tries = case when tries >= 4 then 0 else tries + 1 end,
    locked_until = case when tries >= 4 then now() + interval '10 minutes' end where order_id = p_order;
   return 'wrong'; end if;
 elsif mine and o.st = 'started' and p_to = 'done' then
  if exists(select 1 from public.order_parts where order_id = p_order and st = 'ask') then
   raise exception 'The customer has not answered about a spare part yet'; end if;
 elsif mine and o.st = 'started' and p_to = 'waiting' then
  if r is null then raise exception 'Please tell the customer which part and when'; end if;
 elsif mine and o.st = 'waiting' and p_to = 'started' then null;
 elsif mine and o.st in ('started', 'waiting') and p_to = 'unfixable' then
  if r is null then raise exception 'Please tell the customer why it cannot be fixed'; end if;
  update public.order_parts set st = 'no' where order_id = p_order and st = 'ask';
  v_fee := s.diag_fee;
 else raise exception 'This step is not allowed'; end if;

 perform set_config('qs.reason', coalesce(r, ''), true);
 update public.orders set st = p_to,
  outcome_fee = case when p_to in ('cancelled', 'noshow_customer', 'unfixable') then v_fee else outcome_fee end,
  reason = coalesce(r, reason)
 where id = p_order;
 if strike then update public.vendors set strikes = strikes + 1 where id = o.vendor_id; end if;
 return 'ok';
end $function$;

drop function if exists public.place_order(bigint, jsonb, text, text, text, text, text, integer);
create or replace function public.place_order(p_vendor bigint, p_items jsonb, p_name text, p_phone text, p_addr text,
 p_slot text, p_pay text, p_fee integer, p_slot_at timestamp with time zone default null)
 returns bigint language plpgsql security definer set search_path to ''
as $function$
declare v public.vendors; s public.settings; l jsonb; t int; c int; f int; o bigint; sa timestamptz;
 instant boolean := p_slot like 'Instant%';
begin
 if auth.uid() is null then raise exception 'Please log in first'; end if;
 select * into v from public.vendors where id = p_vendor and status = 'live' for update;
 if not found then raise exception 'This shop is not available'; end if;
 if instant and not v.open then raise exception 'This shop has just closed'; end if;
 if (select count(*) from public.orders where customer_id = auth.uid() and st in ('placed', 'accepted')) >= 5 then
  raise exception 'You already have 5 open bookings'; end if;
 if (select count(*) from public.orders where vendor_id = p_vendor
     and st in ('placed', 'accepted', 'onway', 'started', 'waiting')
     and (slot = p_slot or (instant and slot like 'Instant%'))) >= v.slot_cap then
  raise exception 'This time slot is full. Please choose another time'; end if;
 if exists(select 1 from jsonb_each_text(p_items) e where e.value !~ '^[1-9][0-9]?$') then
  raise exception 'Check the quantities in your cart'; end if;
 select jsonb_agg(jsonb_build_object('name', i.name, 'price', i.price, 'q', e.value::int)), sum(i.price * e.value::int), count(*)
  into l, t, c from jsonb_each_text(p_items) e join public.items i on i.id::text = e.key and i.vendor_id = p_vendor;
 if c = 0 or c <> (select count(*) from jsonb_each_text(p_items)) then
  raise exception 'Some services are no longer available. Please refresh your cart'; end if;
 select * into s from public.settings where id = 1;
 f := case when s.type = 'flat' then s.flat else least(s.max, round(t * s.pct / 100)::int) end;
 if t + f is distinct from p_fee then raise exception 'Prices have changed. Please check the new total'; end if;
 sa := case when instant then now() + make_interval(mins => v.eta)
  when p_slot_at between now() - interval '1 hour' and now() + interval '8 days' then p_slot_at end;
 insert into public.orders(customer_id, vendor_id, lines, sub, fee, pay, name, phone, addr, slot, slot_at)
  values (auth.uid(), p_vendor, l, t, f, p_pay, trim(p_name), p_phone, trim(p_addr), p_slot, sa) returning id into o;
 insert into public.order_otps values (o, lpad((('x' || substr(md5(gen_random_uuid()::text), 1, 7))::bit(28)::int % 10000)::text, 4, '0'));
 insert into private.otp_tries(order_id) values (o);
 return o;
end $function$;

-- How full each time slot is, without showing who booked it.
create or replace function public.slot_load(p_vendor bigint)
 returns table(slot text, n bigint) language sql stable security definer set search_path to ''
as $function$
 select case when o.slot like 'Instant%' then 'Instant' else o.slot end, count(*)
 from public.orders o where o.vendor_id = p_vendor and o.st in ('placed', 'accepted', 'onway', 'started', 'waiting')
 group by 1 $function$;

create or replace function public.admin_rules(p_diag integer, p_travel integer, p_accept integer, p_noshow integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin if not private.is_admin() then raise exception 'Admins only'; end if;
 update public.settings set diag_fee = p_diag, travel_fee = p_travel, accept_mins = p_accept, noshow_mins = p_noshow where id = 1;
end $function$;

-- Reviews are allowed after a visit that ended as "Not fixable" too.
create or replace function public.review_order(p_order bigint, p_stars integer, p_body text default null::text)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare v bigint; b text := nullif(trim(p_body), ''); begin
 if p_stars is null or p_stars not between 1 and 5 then raise exception 'Choose 1 to 5 stars'; end if;
 if char_length(b) > 500 then raise exception 'Please keep the review under 500 characters'; end if;
 update public.orders set rated = p_stars where id = p_order and customer_id = auth.uid() and st in ('done', 'unfixable') and rated is null
  returning vendor_id into v;
 if not found then raise exception 'This step is not allowed'; end if;
 update public.vendors set rating_sum = rating_sum + p_stars, n = n + 1 where id = v;
 insert into public.reviews(order_id, vendor_id, stars, body) values (p_order, v, p_stars, b);
end $function$;

create or replace function public.rate_order(p_order bigint, p_stars integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare v bigint; begin if p_stars is null or p_stars not between 1 and 5 then raise exception 'Choose 1 to 5 stars'; end if;
 update public.orders set rated = p_stars where id = p_order and customer_id = auth.uid() and st in ('done', 'unfixable') and rated is null
  returning vendor_id into v;
 if not found then raise exception 'This step is not allowed'; end if;
 update public.vendors set rating_sum = rating_sum + p_stars, n = n + 1 where id = v;
end $function$;

create or replace function public.booking_contacts()
 returns table(order_id bigint, phone text) language sql stable security definer set search_path to ''
as $function$
 select o.id, c.phone from public.orders o join public.vendor_contacts c on c.vendor_id = o.vendor_id
 where o.customer_id = (select auth.uid()) and o.st in ('accepted', 'onway', 'started', 'waiting') $function$;

create or replace function public.add_part(p_order bigint, p_name text, p_price integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin perform 1 from public.orders where id = p_order and st in ('started', 'waiting') and private.owns(vendor_id) for update;
 if not found then raise exception 'This step is not allowed'; end if;
 insert into public.order_parts(order_id, name, price) values (p_order, trim(p_name), p_price);
end $function$;

create or replace function public.decide_part(p_part bigint, p_ok boolean)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin update public.order_parts p set st = case when p_ok then 'ok' else 'no' end from public.orders o
 where p.id = p_part and o.id = p.order_id and o.customer_id = auth.uid() and o.st in ('started', 'waiting') and p.st = 'ask';
 if not found then raise exception 'This step is not allowed'; end if;
end $function$;

-- Sales now include the fees charged when a visit ends early.
create or replace function public.sales_report(p_scope text, p_unit text)
 returns table(period date, bookings bigint, completed bigint, dropped bigint, sales bigint, fees bigint)
 language plpgsql stable security definer set search_path to ''
as $function$
begin
 if p_unit is null or p_unit not in ('day', 'month') then raise exception 'Choose day or month'; end if;
 if p_scope = 'admin' then if not private.is_admin() then raise exception 'Admins only'; end if;
 elsif p_scope is distinct from 'shop' then raise exception 'Unknown report'; end if;
 return query select date_trunc(p_unit, o.created_at at time zone 'Asia/Kolkata')::date, count(*),
  count(*) filter (where o.st = 'done'),
  count(*) filter (where o.st in ('rejected', 'cancelled', 'expired', 'shop_cancelled', 'noshow_shop', 'noshow_customer', 'unfixable')),
  (coalesce(sum(o.sub + coalesce(p.t, 0)) filter (where o.st = 'done'), 0) + coalesce(sum(o.outcome_fee), 0))::bigint,
  coalesce(sum(o.fee) filter (where o.st = 'done'), 0)::bigint
 from public.orders o left join lateral (select sum(x.price) t from public.order_parts x where x.order_id = o.id and x.st = 'ok') p on true
 where p_scope = 'admin' or o.vendor_id in (select v.id from public.vendors v where v.owner_id = auth.uid())
 group by 1 order by 1 desc limit 366;
end $function$;

-- ------------------------------------------------------ automatic expiry
-- Instant bookings expire after accept_mins. Scheduled ones get up to 12 hours,
-- but expire 2 hours before the visit, and never sooner than accept_mins.
create or replace function private.expire_orders()
 returns integer language plpgsql security definer set search_path to ''
as $function$
declare s public.settings; n int;
begin
 select * into s from public.settings where id = 1;
 perform set_config('qs.reason', 'No reply from the shop in time', true);
 update public.orders o set st = 'expired' where o.st = 'placed' and now() >
  case when o.slot like 'Instant%' then o.created_at + make_interval(mins => s.accept_mins)
  else greatest(o.created_at + make_interval(mins => s.accept_mins),
   least(o.created_at + interval '12 hours', coalesce(o.slot_at, o.created_at + interval '14 hours') - interval '2 hours')) end;
 get diagnostics n = row_count;
 return n;
end $function$;

do $$ begin
 if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
  execute 'create extension if not exists pg_cron';
  perform cron.schedule('quickseva-expire-bookings', '* * * * *', 'select private.expire_orders()');
 end if;
end $$;

-- ---------------------------------------------------------------- grants
revoke all on function public.order_action(bigint, text, text, text), public.place_order(bigint, jsonb, text, text, text, text, text, integer, timestamptz),
 public.slot_load(bigint), public.admin_rules(integer, integer, integer, integer) from public, anon;
grant execute on function public.order_action(bigint, text, text, text), public.place_order(bigint, jsonb, text, text, text, text, text, integer, timestamptz),
 public.slot_load(bigint), public.admin_rules(integer, integer, integer, integer) to authenticated;
revoke all on function private.expire_orders(), private.log_order_event() from public, anon, authenticated;
