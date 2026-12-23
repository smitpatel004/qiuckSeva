-- QuickSeva database schema (Supabase project "quickseva", Mumbai).
-- Snapshot of the live database taken on 2026-12-23. Recreates tables, rules,
-- functions, row-level security policies and grants on an empty project.
-- Future changes should go in supabase/migrations/ as new files, not here.

create extension if not exists pgcrypto;
create schema if not exists private;

-- ---------------------------------------------------------------- tables

create table public.admins (
  user_id uuid not null
  ,constraint admins_pkey primary key (user_id)
  ,constraint admins_user_id_fkey foreign key (user_id) references auth.users(id) on delete cascade
);

create table public.settings (
  id integer not null default 1,
  type text not null default 'flat'::text,
  flat integer not null default 29,
  pct numeric not null default 5,
  max integer not null default 99
  ,constraint settings_pkey primary key (id)
  ,constraint settings_flat_check check (((flat >= 0) and (flat <= 10000)))
  ,constraint settings_id_check check ((id = 1))
  ,constraint settings_max_check check (((max >= 0) and (max <= 10000)))
  ,constraint settings_pct_check check (((pct >= (0)::numeric) and (pct <= (100)::numeric)))
  ,constraint settings_type_check check ((type = any (array['flat'::text, 'pct'::text])))
);
insert into public.settings (id) values (1) on conflict do nothing;

create table public.vendors (
  id bigint generated always as identity not null,
  owner_id uuid not null,
  name text not null,
  area text not null,
  eta integer not null default 60,
  cats text[] not null default '{}'::text[],
  status text not null default 'pending'::text,
  open boolean not null default true,
  rating_sum integer not null default 0,
  n integer not null default 0,
  created_at timestamp with time zone not null default now()
  ,constraint vendors_owner_id_key unique (owner_id)
  ,constraint vendors_pkey primary key (id)
  ,constraint vendors_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete cascade
  ,constraint vendors_area_check check (((char_length(area) >= 2) and (char_length(area) <= 60)))
  ,constraint vendors_eta_check check (((eta >= 10) and (eta <= 240)))
  ,constraint vendors_name_check check (((char_length(name) >= 2) and (char_length(name) <= 50)))
  ,constraint vendors_status_check check ((status = any (array['pending'::text, 'live'::text, 'blocked'::text])))
);

create table public.vendor_contacts (
  vendor_id bigint not null,
  owner_name text not null,
  phone text not null
  ,constraint vendor_contacts_pkey primary key (vendor_id)
  ,constraint vendor_contacts_vendor_id_fkey foreign key (vendor_id) references public.vendors(id) on delete cascade
  ,constraint vendor_contacts_owner_name_check check (((char_length(owner_name) >= 1) and (char_length(owner_name) <= 80)))
  ,constraint vendor_contacts_phone_check check ((phone ~ '^[0-9 +]{10,15}$'::text))
);

create table public.items (
  id bigint generated always as identity not null,
  vendor_id bigint not null,
  cat text not null,
  name text not null,
  price integer not null,
  mins integer not null
  ,constraint items_pkey primary key (id)
  ,constraint items_vendor_id_fkey foreign key (vendor_id) references public.vendors(id) on delete cascade
  ,constraint items_cat_check check ((cat = any (array['laptop'::text, 'desktop'::text, 'screen'::text, 'software'::text, 'data'::text, 'upgrade'::text, 'printer'::text, 'network'::text, 'cctv'::text])))
  ,constraint items_mins_check check (((mins >= 5) and (mins <= 2000)))
  ,constraint items_name_check check (((char_length(name) >= 2) and (char_length(name) <= 80)))
  ,constraint items_price_check check (((price >= 1) and (price <= 500000)))
);

create table public.orders (
  id bigint generated always as identity not null,
  customer_id uuid,
  vendor_id bigint not null,
  lines jsonb not null,
  sub integer not null,
  fee integer not null,
  pay text not null,
  name text not null,
  phone text not null,
  addr text not null,
  slot text not null,
  st text not null default 'placed'::text,
  settled boolean not null default false,
  rated integer,
  created_at timestamp with time zone not null default now()
  ,constraint orders_pkey primary key (id)
  ,constraint orders_customer_id_fkey foreign key (customer_id) references auth.users(id) on delete set null
  ,constraint orders_vendor_id_fkey foreign key (vendor_id) references public.vendors(id)
  ,constraint orders_addr_check check (((char_length(addr) >= 5) and (char_length(addr) <= 400)))
  ,constraint orders_name_check check (((char_length(name) >= 1) and (char_length(name) <= 80)))
  ,constraint orders_pay_check check ((pay = any (array['upi'::text, 'cash'::text])))
  ,constraint orders_phone_check check ((phone ~ '^[0-9 +]{10,15}$'::text))
  ,constraint orders_rated_check check (((rated >= 1) and (rated <= 5)))
  ,constraint orders_slot_check check (((char_length(slot) >= 3) and (char_length(slot) <= 80)))
  ,constraint orders_st_check check ((st = any (array['placed'::text, 'accepted'::text, 'onway'::text, 'started'::text, 'done'::text, 'rejected'::text, 'cancelled'::text])))
);

create table public.order_otps (
  order_id bigint not null,
  otp text not null
  ,constraint order_otps_pkey primary key (order_id)
  ,constraint order_otps_order_id_fkey foreign key (order_id) references public.orders(id) on delete cascade
);

create table private.otp_tries (
  order_id bigint not null,
  tries integer not null default 0,
  locked_until timestamp with time zone
  ,constraint otp_tries_pkey primary key (order_id)
  ,constraint otp_tries_order_id_fkey foreign key (order_id) references public.orders(id) on delete cascade
);

create table public.order_parts (
  id bigint generated always as identity not null,
  order_id bigint not null,
  name text not null,
  price integer not null,
  st text not null default 'ask'::text
  ,constraint order_parts_pkey primary key (id)
  ,constraint order_parts_order_id_fkey foreign key (order_id) references public.orders(id) on delete cascade
  ,constraint order_parts_name_check check (((char_length(name) >= 1) and (char_length(name) <= 80)))
  ,constraint order_parts_price_check check (((price >= 1) and (price <= 500000)))
  ,constraint order_parts_st_check check ((st = any (array['ask'::text, 'ok'::text, 'no'::text])))
);

create table public.reviews (
  id bigint generated always as identity not null,
  order_id bigint not null,
  vendor_id bigint not null,
  stars integer not null,
  body text,
  created_at timestamp with time zone not null default now()
  ,constraint reviews_order_id_key unique (order_id)
  ,constraint reviews_pkey primary key (id)
  ,constraint reviews_order_id_fkey foreign key (order_id) references public.orders(id) on delete cascade
  ,constraint reviews_vendor_id_fkey foreign key (vendor_id) references public.vendors(id) on delete cascade
  ,constraint reviews_body_check check (((char_length(body) >= 1) and (char_length(body) <= 500)))
  ,constraint reviews_stars_check check (((stars >= 1) and (stars <= 5)))
);

create table public.leads (
  id bigint generated always as identity not null,
  user_id uuid not null default auth.uid(),
  plan text not null,
  name text not null,
  phone text not null,
  created_at timestamp with time zone not null default now()
  ,constraint leads_pkey primary key (id)
  ,constraint leads_user_id_fkey foreign key (user_id) references auth.users(id) on delete cascade
  ,constraint leads_name_check check (((char_length(name) >= 1) and (char_length(name) <= 80)))
  ,constraint leads_phone_check check ((phone ~ '^[0-9 +]{10,15}$'::text))
  ,constraint leads_plan_check check ((plan = any (array['Starter'::text, 'Business'::text, 'Enterprise'::text])))
);

alter table public.admins enable row level security;
alter table public.settings enable row level security;
alter table public.vendors enable row level security;
alter table public.vendor_contacts enable row level security;
alter table public.items enable row level security;
alter table public.orders enable row level security;
alter table public.order_otps enable row level security;
alter table private.otp_tries enable row level security;
alter table public.order_parts enable row level security;
alter table public.reviews enable row level security;
alter table public.leads enable row level security;

-- ------------------------------------------------------ helper functions

create or replace function private.is_admin()
 returns boolean language sql stable security definer set search_path to ''
as $function$select exists(select 1 from public.admins where user_id=(select auth.uid()))$function$;

create or replace function private.owns(v bigint)
 returns boolean language sql stable security definer set search_path to ''
as $function$select exists(select 1 from public.vendors where id=v and owner_id=(select auth.uid()))$function$;

create or replace function private.is_live(v bigint)
 returns boolean language sql stable security definer set search_path to ''
as $function$select exists(select 1 from public.vendors where id=v and status='live')$function$;

create or replace function private.sees_order(o bigint)
 returns boolean language sql stable security definer set search_path to ''
as $function$select exists(select 1 from public.orders x join public.vendors v on v.id=x.vendor_id where x.id=o and (x.customer_id=(select auth.uid()) or v.owner_id=(select auth.uid()))) or private.is_admin()$function$;

create or replace function private.no_self_order()
 returns trigger language plpgsql security definer set search_path to ''
as $function$begin if exists(select 1 from public.vendors where id=new.vendor_id and owner_id=new.customer_id) then raise exception 'You cannot book your own shop'; end if; return new; end $function$;

create trigger no_self_order before insert on public.orders for each row execute function private.no_self_order();

-- --------------------------------------------- business rules (callable)

create or replace function public.register_vendor(p_name text, p_owner text, p_phone text, p_area text, p_eta integer, p_cats text[])
 returns bigint language plpgsql security definer set search_path to ''
as $function$
declare v bigint; begin
 if auth.uid() is null then raise exception 'Please log in first'; end if;
 if exists(select 1 from public.vendors where owner_id=auth.uid()) then raise exception 'This login already has a shop'; end if;
 if coalesce(cardinality(p_cats),0)=0 or not p_cats <@ array['laptop','desktop','screen','software','data','upgrade','printer','network','cctv'] then raise exception 'Choose at least one service'; end if;
 insert into public.vendors(owner_id,name,area,eta,cats) values(auth.uid(),trim(p_name),p_area,p_eta,p_cats) returning id into v;
 insert into public.vendor_contacts values(v,trim(p_owner),p_phone); return v; end $function$;

create or replace function public.place_order(p_vendor bigint, p_items jsonb, p_name text, p_phone text, p_addr text, p_slot text, p_pay text, p_fee integer)
 returns bigint language plpgsql security definer set search_path to ''
as $function$
declare v public.vendors; s public.settings; l jsonb; t int; c int; f int; o bigint; begin
 if auth.uid() is null then raise exception 'Please log in first'; end if;
 select * into v from public.vendors where id=p_vendor and status='live'; if not found then raise exception 'This shop is not available'; end if;
 if not v.open then raise exception 'This shop has just closed'; end if;
 if (select count(*) from public.orders where customer_id=auth.uid() and st in('placed','accepted'))>=5 then raise exception 'You already have 5 open bookings'; end if;
 if exists(select 1 from jsonb_each_text(p_items) e where e.value !~ '^[1-9][0-9]?$') then raise exception 'Check the quantities in your cart'; end if;
 select jsonb_agg(jsonb_build_object('name',i.name,'price',i.price,'q',e.value::int)), sum(i.price*e.value::int), count(*) into l,t,c from jsonb_each_text(p_items) e join public.items i on i.id::text=e.key and i.vendor_id=p_vendor;
 if c=0 or c<>(select count(*) from jsonb_each_text(p_items)) then raise exception 'Some services are no longer available. Please refresh your cart'; end if;
 select * into s from public.settings where id=1;
 f:=case when s.type='flat' then s.flat else least(s.max,round(t*s.pct/100)::int) end;
 if t+f is distinct from p_fee then raise exception 'Prices have changed. Please check the new total'; end if;
 insert into public.orders(customer_id,vendor_id,lines,sub,fee,pay,name,phone,addr,slot) values(auth.uid(),p_vendor,l,t,f,p_pay,trim(p_name),p_phone,trim(p_addr),p_slot) returning id into o;
 insert into public.order_otps values(o,lpad((('x'||substr(md5(gen_random_uuid()::text),1,7))::bit(28)::int%10000)::text,4,'0')); insert into private.otp_tries(order_id) values(o);
 return o; end $function$;

create or replace function public.order_action(p_order bigint, p_to text, p_otp text default null::text)
 returns text language plpgsql security definer set search_path to ''
as $function$
declare o public.orders; t private.otp_tries; mine boolean; begin
 select * into o from public.orders where id=p_order for update; if not found then raise exception 'Booking not found'; end if;
 mine:=private.owns(o.vendor_id);
 if p_to='cancelled' and o.customer_id=auth.uid() and o.st in('placed','accepted') then null;
 elsif mine and ((o.st='placed' and p_to in('accepted','rejected')) or (o.st='accepted' and p_to='onway')) then null;
 elsif mine and o.st='onway' and p_to='started' then
  select * into t from private.otp_tries where order_id=p_order for update;
  if t.locked_until>now() then return 'locked'; end if;
  if p_otp is distinct from (select otp from public.order_otps where order_id=p_order) then
   update private.otp_tries set tries=case when tries>=4 then 0 else tries+1 end, locked_until=case when tries>=4 then now()+interval '10 minutes' end where order_id=p_order; return 'wrong'; end if;
 elsif mine and o.st='started' and p_to='done' then
  if exists(select 1 from public.order_parts where order_id=p_order and st='ask') then raise exception 'The customer has not answered about a spare part yet'; end if;
 else raise exception 'This step is not allowed'; end if;
 update public.orders set st=p_to where id=p_order; return 'ok'; end $function$;

create or replace function public.add_part(p_order bigint, p_name text, p_price integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin perform 1 from public.orders where id=p_order and st='started' and private.owns(vendor_id) for update; if not found then raise exception 'This step is not allowed'; end if;
 insert into public.order_parts(order_id,name,price) values(p_order,trim(p_name),p_price); end $function$;

create or replace function public.decide_part(p_part bigint, p_ok boolean)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin update public.order_parts p set st=case when p_ok then 'ok' else 'no' end from public.orders o where p.id=p_part and o.id=p.order_id and o.customer_id=auth.uid() and o.st='started' and p.st='ask'; if not found then raise exception 'This step is not allowed'; end if; end $function$;

create or replace function public.booking_contacts()
 returns table(order_id bigint, phone text) language sql stable security definer set search_path to ''
as $function$
 select o.id,c.phone from public.orders o join public.vendor_contacts c on c.vendor_id=o.vendor_id where o.customer_id=(select auth.uid()) and o.st in('accepted','onway','started') $function$;

create or replace function public.rate_order(p_order bigint, p_stars integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare v bigint; begin if p_stars is null or p_stars not between 1 and 5 then raise exception 'Choose 1 to 5 stars'; end if;
 update public.orders set rated=p_stars where id=p_order and customer_id=auth.uid() and st='done' and rated is null returning vendor_id into v; if not found then raise exception 'This step is not allowed'; end if;
 update public.vendors set rating_sum=rating_sum+p_stars,n=n+1 where id=v; end $function$;

create or replace function public.review_order(p_order bigint, p_stars integer, p_body text default null::text)
 returns void language plpgsql security definer set search_path to ''
as $function$
declare v bigint; b text:=nullif(trim(p_body),''); begin
 if p_stars is null or p_stars not between 1 and 5 then raise exception 'Choose 1 to 5 stars'; end if;
 if char_length(b)>500 then raise exception 'Please keep the review under 500 characters'; end if;
 update public.orders set rated=p_stars where id=p_order and customer_id=auth.uid() and st='done' and rated is null returning vendor_id into v;
 if not found then raise exception 'This step is not allowed'; end if;
 update public.vendors set rating_sum=rating_sum+p_stars,n=n+1 where id=v;
 insert into public.reviews(order_id,vendor_id,stars,body) values(p_order,v,p_stars,b); end $function$;

create or replace function public.admin_vendor(p_vendor bigint, p_status text)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin if not private.is_admin() then raise exception 'Admins only'; end if; update public.vendors set status=p_status where id=p_vendor; end $function$;

create or replace function public.admin_fee(p_type text, p_flat integer, p_pct numeric, p_max integer)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin if not private.is_admin() then raise exception 'Admins only'; end if; update public.settings set type=p_type,flat=p_flat,pct=p_pct,max=p_max where id=1; end $function$;

create or replace function public.admin_settle(p_vendor bigint, p_orders bigint[])
 returns void language plpgsql security definer set search_path to ''
as $function$
begin if not private.is_admin() then raise exception 'Admins only'; end if; update public.orders set settled=true where vendor_id=p_vendor and st='done' and id=any(p_orders); end $function$;

create or replace function public.admin_clear_review(p_review bigint)
 returns void language plpgsql security definer set search_path to ''
as $function$
begin if not private.is_admin() then raise exception 'Admins only'; end if; update public.reviews set body=null where id=p_review; end $function$;

create or replace function public.sales_report(p_scope text, p_unit text)
 returns table(period date, bookings bigint, completed bigint, dropped bigint, sales bigint, fees bigint)
 language plpgsql stable security definer set search_path to ''
as $function$
begin
 if p_unit is null or p_unit not in('day','month') then raise exception 'Choose day or month'; end if;
 if p_scope='admin' then if not private.is_admin() then raise exception 'Admins only'; end if;
 elsif p_scope is distinct from 'shop' then raise exception 'Unknown report'; end if;
 return query select date_trunc(p_unit,o.created_at at time zone 'Asia/Kolkata')::date,count(*),count(*) filter(where o.st='done'),count(*) filter(where o.st in('rejected','cancelled')),
  coalesce(sum(o.sub+coalesce(p.t,0)) filter(where o.st='done'),0)::bigint,coalesce(sum(o.fee) filter(where o.st='done'),0)::bigint
  from public.orders o left join lateral(select sum(x.price) t from public.order_parts x where x.order_id=o.id and x.st='ok') p on true
  where p_scope='admin' or o.vendor_id in(select v.id from public.vendors v where v.owner_id=auth.uid())
  group by 1 order by 1 desc limit 366; end $function$;

-- ------------------------------------------------------------- policies

create policy r on public.admins for select to authenticated using ((user_id = (select auth.uid())));
create policy r on public.settings for select to anon, authenticated using (true);
create policy r on public.vendors for select to anon, authenticated using (((status = 'live'::text) or (owner_id = (select auth.uid())) or (select private.is_admin())));
create policy u on public.vendors for update to authenticated using ((owner_id = (select auth.uid()))) with check ((owner_id = (select auth.uid())));
create policy r on public.vendor_contacts for select to authenticated using ((private.owns(vendor_id) or (select private.is_admin())));
create policy r on public.items for select to anon, authenticated using ((private.is_live(vendor_id) or private.owns(vendor_id) or (select private.is_admin())));
create policy i on public.items for insert to authenticated with check (private.owns(vendor_id));
create policy u on public.items for update to authenticated using (private.owns(vendor_id)) with check (private.owns(vendor_id));
create policy d on public.items for delete to authenticated using (private.owns(vendor_id));
create policy r on public.orders for select to authenticated using (((customer_id = (select auth.uid())) or private.owns(vendor_id) or (select private.is_admin())));
create policy r on public.order_otps for select to authenticated using ((exists (select 1 from public.orders o where ((o.id = order_otps.order_id) and (o.customer_id = (select auth.uid()))))));
create policy r on public.order_parts for select to authenticated using (private.sees_order(order_id));
create policy r on public.reviews for select to anon, authenticated using ((private.is_live(vendor_id) or private.owns(vendor_id) or (select private.is_admin())));
create policy r on public.leads for select to authenticated using ((select private.is_admin()));
create policy i on public.leads for insert to authenticated with check ((user_id = (select auth.uid())));

-- --------------------------------------------------------------- grants
-- Supabase gives anon and authenticated broad default grants. Narrow them first.

revoke all on all tables in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon;
revoke all on all functions in schema private from public;

grant usage on schema private to anon, authenticated;
grant select on public.admins to authenticated;
grant select on public.settings to anon, authenticated;
grant select on public.vendors to anon, authenticated;
grant update (open) on public.vendors to authenticated;
grant select on public.vendor_contacts to authenticated;
grant select on public.items to anon;
grant select, delete on public.items to authenticated;
grant insert (vendor_id, price, name, mins, id, cat) on public.items to authenticated;
grant update (price) on public.items to authenticated;
grant select on public.orders to authenticated;
grant select on public.order_otps to authenticated;
grant select on public.order_parts to authenticated;
grant select on public.leads to authenticated;
grant insert (name, plan, phone) on public.leads to authenticated;

grant execute on function private.is_admin(), private.owns(bigint), private.is_live(bigint), private.sees_order(bigint) to anon, authenticated;
grant execute on function
  public.register_vendor(text, text, text, text, integer, text[]),
  public.place_order(bigint, jsonb, text, text, text, text, text, integer),
  public.order_action(bigint, text, text),
  public.add_part(bigint, text, integer),
  public.decide_part(bigint, boolean),
  public.booking_contacts(),
  public.rate_order(bigint, integer),
  public.review_order(bigint, integer, text),
  public.admin_vendor(bigint, text),
  public.admin_fee(text, integer, numeric, integer),
  public.admin_settle(bigint, bigint[]),
  public.admin_clear_review(bigint),
  public.sales_report(text, text)
to authenticated;

-- First admin: after signing up, run once with your own user id:
-- insert into public.admins (user_id) values ('<your auth.users id>');
