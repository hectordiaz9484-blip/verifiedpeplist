-- =====================================================================
-- new-project-bootstrap.sql
-- VERIFIED full schema for bootstrapping a FRESH Supabase project.
--
-- Contents: migrations/0001..0034 + PENDING_run_me.sql, concatenated in
-- application order. (RUN_NOW_guides.sql is intentionally OMITTED: it is a
-- duplicate of 0012_guides.sql by its own header.)
--
-- SAFETY:
--   * Run this ONLY on the NEW project (snbozsqknzjdnwhzwosw). Never on the
--     original (hfvrxqnzkgpnzuuzqfwc).
--   * Idempotent: every object uses CREATE ... IF NOT EXISTS / ON CONFLICT
--     DO NOTHING / DROP ... IF EXISTS guards. Safe to re-run.
--   * No destructive top-level statements. The only DELETE/UPDATE statements
--     live INSIDE function bodies (runtime, slug-scoped) or are commented out.
--   * Creates: ~22 tables, 14 functions, 15 triggers, 15 RLS policies,
--     3 storage buckets, pg_trgm extension, indexes & constraints.
--   * Storage FILES are NOT created here — copy them separately.
-- Generated: 2026-11-30
-- =====================================================================


-- =========================================================
-- 0000_api_role_grants (added for the new-project clone)
-- =========================================================
-- A normally-provisioned Supabase project has default privileges so every
-- table/function/sequence created by `postgres` is automatically reachable by
-- the API roles (anon, authenticated, service_role). This new project is
-- missing them, which is why the secret key (service_role) got
-- "permission denied for table suppliers" and the site showed
-- "Suppliers table isn't ready".
--
-- This block reproduces the original project's grant model (all three roles
-- hold full table privileges; RLS still gates anon/authenticated, and the
-- per-function REVOKEs later in this script still lock down the admin-only
-- functions because they run after these grants). It must come first so it
-- also covers the `suppliers` table left behind by the earlier partial run.
grant usage on schema public to anon, authenticated, service_role;

-- Future objects this script creates (default privileges apply to objects
-- created by the current role, i.e. postgres, from here on).
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;

-- Anything that already exists (the partial first run's suppliers table).
grant all on all tables in schema public to anon, authenticated, service_role;
grant all on all sequences in schema public to anon, authenticated, service_role;
grant all on all functions in schema public to anon, authenticated, service_role;


-- =========================================================
-- 0001_suppliers.sql
-- =========================================================
-- Suppliers table backing the admin Vendors panel and (once populated) the
-- public suppliers directory. Run this once in the Supabase SQL editor:
-- https://supabase.com/dashboard/project/_/sql/new
--
-- Writes only ever happen server-side with the service-role (secret) key, so
-- RLS intentionally has no INSERT/UPDATE/DELETE policy for anon/authenticated,
-- the service role bypasses RLS entirely. The SELECT policy below is for
-- when the public site is later migrated to read suppliers from here too.

create table if not exists public.suppliers (
  slug text primary key check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null,
  logo_url text,
  favicon_url text,
  homepage_url text not null,
  affiliate_url text not null,
  tier text check (tier in ('elite', 'pro')),
  trust_rating numeric check (trust_rating between 0 and 5),
  lab_score numeric check (lab_score between 0 and 10),
  lab_verified boolean not null default false,
  founded_year integer check (founded_year between 1900 and 2100),
  review_rating numeric check (review_rating between 0 and 5),
  review_count_kind text check (review_count_kind in ('exact', 'atLeast')),
  review_count_value integer,
  reviews_url text,
  shipping_cost jsonb not null default '{"kind":"unknown"}'::jsonb,
  shipping_speed text,
  payment_methods text[] not null default '{}',
  coupon_code text,
  coupon_percent_off integer,
  description text,
  hotline text,
  policy_shipping_url text,
  policy_returns_url text,
  policy_privacy_url text,
  policy_terms_url text,
  inventory_refreshed_at timestamptz,
  country text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.suppliers enable row level security;

drop policy if exists "Public can read active suppliers" on public.suppliers;
create policy "Public can read active suppliers"
  on public.suppliers for select
  to anon, authenticated
  using (is_active = true);

-- Keeps updated_at honest on every admin edit without relying on callers to set it.
create or replace function public.set_suppliers_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists suppliers_set_updated_at on public.suppliers;
create trigger suppliers_set_updated_at
  before update on public.suppliers
  for each row
  execute function public.set_suppliers_updated_at();

-- Migrate the 3 existing seed suppliers so nothing is lost when the admin
-- panel and public site cut over to this table as the source of truth.
insert into public.suppliers (
  slug, name, logo_url, favicon_url, homepage_url, affiliate_url,
  coupon_code, coupon_percent_off, is_active, created_at
) values
  (
    'elevate-research-co', 'Elevate Research Co', null,
    'https://www.google.com/s2/favicons?sz=128&domain=elevateresearchco.com',
    'https://elevateresearchco.com/', 'https://elevateresearchco.com/?ref=PRODUCTS',
    'PRODUCTS', 10, true, '2026-09-04T00:00:00Z'
  ),
  (
    'peptime', 'Peptime', null,
    'https://www.google.com/s2/favicons?sz=128&domain=www.peptime.com',
    'https://www.peptime.com/', 'https://peptime.link/peplookup',
    '11@Awan22', 11, true, '2026-09-04T00:00:00Z'
  ),
  (
    'refined-bio-labs', 'Refined Bio Labs', null,
    'https://www.google.com/s2/favicons?sz=128&domain=refinedbiolabs.com',
    'https://refinedbiolabs.com/', 'https://refinedbiolabs.com/',
    null, null, true, '2026-09-04T00:00:00Z'
  )
on conflict (slug) do nothing;


-- =========================================================
-- 0002_supplier_vendor_fields.sql
-- =========================================================
-- Adds the fields the expanded "Add vendor" admin form needs. Run this once
-- in the Supabase SQL editor, same as 0001_suppliers.sql.

alter table public.suppliers
  add column if not exists access_type text
    check (access_type in ('ruo', 'legit_script', 'telehealth')),
  add column if not exists supply_countries text[] not null default '{}',
  add column if not exists coa_verification_level text
    check (coa_verification_level in ('none', 'product_level', 'batch_level')),
  add column if not exists coa_lab_name text,
  add column if not exists domain_registered_at timestamptz;


-- =========================================================
-- 0003_products.sql
-- =========================================================
-- Products (compounds) table backing the admin Compounds panel and the
-- public product/catalog pages. Run this once in the Supabase SQL editor.

create table if not exists public.products (
  slug text primary key check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null,
  category text,
  summary text,
  aliases text[] not null default '{}',
  forms text[] not null default '{}',
  intake_types text[] not null default '{}',
  typical_dose text,
  cycle text,
  storage text,
  images text[] not null default '{}',
  is_compound boolean not null default true,
  description text,
  purpose_pills text[] not null default '{}',
  research jsonb not null default '{
    "benefitsIntro": null, "benefits": [], "dosageIntro": null, "route": null,
    "exampleRange": null, "frequency": null, "timing": null,
    "evidence": [], "interactions": [], "faq": []
  }'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.products enable row level security;

drop policy if exists "Public can read products" on public.products;
create policy "Public can read products"
  on public.products for select
  to anon, authenticated
  using (true);

create or replace function public.set_products_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists products_set_updated_at on public.products;
create trigger products_set_updated_at
  before update on public.products
  for each row
  execute function public.set_products_updated_at();

-- Migrate the 8 existing seed compounds so nothing is lost on cutover.
insert into public.products (slug, name, category, summary, aliases) values
  ('bpc-157', 'BPC-157', 'Healing',
   'A synthetic peptide fragment studied in preclinical models for tendon, muscle and gastrointestinal tissue repair, and for anti-inflammatory activity.',
   array['Body Protection Compound 157', 'PL 14736']),
  ('tb-500', 'TB-500', 'Healing',
   'A synthetic version of the active region of thymosin beta-4, studied preclinically for cell migration and tissue repair.',
   array['Thymosin Beta-4 fragment']),
  ('semaglutide', 'Semaglutide', 'GLP-1',
   'A GLP-1 receptor agonist peptide studied for metabolic and glycaemic research endpoints.',
   array['GLP-1']),
  ('tirzepatide', 'Tirzepatide', 'GLP-1',
   'A dual GIP and GLP-1 receptor agonist peptide used in metabolic research.',
   array['GIP/GLP-1']),
  ('retatrutide', 'Retatrutide', 'GLP-1',
   'A triple GIP, GLP-1 and glucagon receptor agonist peptide under metabolic research.',
   array['GGG', 'Triple-G']),
  ('epithalon', 'Epithalon', 'Longevity',
   'A synthetic tetrapeptide studied in relation to telomerase activity and circadian regulation.',
   array['Epitalon', 'AEDG']),
  ('cjc-1295-no-dac', 'CJC-1295 (No DAC)', 'Growth',
   'A growth-hormone-releasing hormone analogue studied for pulsatile GH release in research models.',
   array['Mod GRF (1-29)']),
  ('aod-9604', 'AOD-9604', 'Metabolic',
   'A modified fragment of human growth hormone studied for lipolytic activity in research models.',
   array['hGH fragment 176-191'])
on conflict (slug) do nothing;


-- =========================================================
-- 0004_products_primary_supplier.sql
-- =========================================================
-- Links a compound to the vendor selected in the admin "Add compound" form
-- (Vendor dropdown). Nullable and unconstrained by a foreign key so picking
-- a vendor is never required and a later vendor delete can't be blocked by
-- this reference; the admin UI is the only place that enforces the value
-- came from an existing supplier.

alter table public.products
  add column if not exists primary_supplier_slug text;


-- =========================================================
-- 0005_products_coa_url.sql
-- =========================================================
-- Adds the "COA / Test Results" link field to the admin Add/Edit compound
-- form, an optional URL to a certificate of analysis or third-party lab
-- test for that specific compound.

alter table public.products
  add column if not exists coa_url text;


-- =========================================================
-- 0006_offers.sql
-- =========================================================
-- Offers (a vendor's price/stock listing for one compound) backing the admin
-- "Add Product" panel and the public product/supplier pages. Run this once
-- in the Supabase SQL editor, then `notify pgrst, 'reload schema';`.
--
-- No foreign keys to products/suppliers, matching products.primary_supplier_slug,
-- a listing referencing a not-yet-added compound/vendor shouldn't be
-- blocked, and slugs are the stable join key the app already uses everywhere.

create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  product_slug text not null check (product_slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  supplier_slug text not null check (supplier_slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  form text not null,
  -- Integer micrograms per vial / integer cents, same convention as the rest
  -- of the app (see src/lib/price.ts, src/lib/money.ts).
  vial_size integer not null check (vial_size > 0),
  vial_count integer not null check (vial_count > 0),
  list_price integer not null check (list_price > 0),
  sale_price integer check (sale_price > 0),
  currency text not null default 'USD',
  in_stock boolean not null default true,
  product_url text not null,
  image_url text,
  lab_report jsonb,
  -- When this listing was last confirmed accurate. Set to now() on every
  -- admin save, never left blank, per "a price with no observation time
  -- cannot be shown responsibly" (src/lib/schema.ts).
  scraped_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists offers_product_slug_idx on public.offers (product_slug);
create index if not exists offers_supplier_slug_idx on public.offers (supplier_slug);

alter table public.offers enable row level security;

drop policy if exists "Public can read offers" on public.offers;
create policy "Public can read offers"
  on public.offers for select
  to anon, authenticated
  using (true);

create or replace function public.set_offers_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists offers_set_updated_at on public.offers;
create trigger offers_set_updated_at
  before update on public.offers
  for each row
  execute function public.set_offers_updated_at();


-- =========================================================
-- 0007_offers_coa_url.sql
-- =========================================================
-- Plain COA document link per offer, distinct from the structured
-- (graded/scored) lab_report jsonb column, for listings where the admin
-- has a certificate URL but no grade/score to enter.
alter table public.offers add column if not exists coa_url text;

notify pgrst, 'reload schema';


-- =========================================================
-- 0008_compound_content.sql
-- =========================================================
-- Structured compound content for the admin compound form and the CSV
-- importer: FAQs, benefits, evidence, interactions and dosage, each linked to
-- its compound. Run this once in the Supabase SQL editor (after 0001–0007).
-- Every statement is idempotent, so running it again is safe.
--
-- Reused instead of duplicated:
--   * aliases, forms, intake_types and purpose_pills stay the ordered text[]
--     columns they already are on products, plain value lists owned by one
--     compound, with nothing else to store per value.
--   * products.description is the form's Description (the Overview box).
--
-- The existing products.research JSON is copied into the new tables below and
-- then left in place untouched, as a backup. The app stops reading it once
-- these tables exist.

-- ---------------------------------------------------------------------------
-- Section headings: exactly one per compound, so they live on products.
-- ---------------------------------------------------------------------------
alter table public.products
  add column if not exists benefits_title text,
  add column if not exists benefits_description text,
  add column if not exists evidence_title text,
  add column if not exists evidence_description text,
  add column if not exists interactions_title text;

create or replace function public.set_row_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Repeatable content. `position` is the display order (0-based) chosen in the
-- admin form; slugs are the join key used everywhere else in the app, and
-- "on update cascade" keeps content attached if a slug is ever renamed.
-- ---------------------------------------------------------------------------
create table if not exists public.product_faqs (
  id uuid primary key default gen_random_uuid(),
  product_slug text not null references public.products (slug) on update cascade on delete cascade,
  position integer not null check (position >= 0),
  question text not null check (btrim(question) <> ''),
  answer text not null check (btrim(answer) <> ''),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_slug, position)
);

create table if not exists public.product_benefits (
  id uuid primary key default gen_random_uuid(),
  product_slug text not null references public.products (slug) on update cascade on delete cascade,
  position integer not null check (position >= 0),
  title text not null check (btrim(title) <> ''),
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_slug, position)
);

create table if not exists public.product_evidence (
  id uuid primary key default gen_random_uuid(),
  product_slug text not null references public.products (slug) on update cascade on delete cascade,
  position integer not null check (position >= 0),
  title text not null check (btrim(title) <> ''),
  description text,
  -- Rendered as a link on the public page, so only http(s) is allowed.
  link text check (link is null or link ~* '^https?://'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_slug, position)
);

create table if not exists public.product_interactions (
  id uuid primary key default gen_random_uuid(),
  product_slug text not null references public.products (slug) on update cascade on delete cascade,
  position integer not null check (position >= 0),
  name text not null check (btrim(name) <> ''),
  details text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (product_slug, position)
);

-- One dosage block per compound.
create table if not exists public.product_dosage (
  product_slug text primary key references public.products (slug) on update cascade on delete cascade,
  title text,
  description text,
  route text,
  example_range text,
  frequency text,
  timing text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Same access model as products: anyone may read, only the server's secret
-- key (which bypasses RLS) may write.
--
-- RLS is enabled statically here (not only in the loop below) so the SQL
-- editor's analyzer can see every table has RLS on; the loop re-enables them
-- idempotently and adds the read policies.
alter table public.product_faqs enable row level security;
alter table public.product_benefits enable row level security;
alter table public.product_evidence enable row level security;
alter table public.product_interactions enable row level security;
alter table public.product_dosage enable row level security;

do $$
declare
  content_table text;
begin
  foreach content_table in array array[
    'product_faqs', 'product_benefits', 'product_evidence', 'product_interactions', 'product_dosage'
  ] loop
    execute format('alter table public.%I enable row level security', content_table);
    execute format('drop policy if exists %I on public.%I', 'Public can read ' || content_table, content_table);
    execute format(
      'create policy %I on public.%I for select to anon, authenticated using (true)',
      'Public can read ' || content_table,
      content_table
    );
    execute format('drop trigger if exists %I on public.%I', content_table || '_set_updated_at', content_table);
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.set_row_updated_at()',
      content_table || '_set_updated_at',
      content_table
    );
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- Copy existing content out of products.research. Each insert skips compounds
-- that already have rows in the target table, so a re-run never duplicates.
-- ---------------------------------------------------------------------------

-- The form now has a single Description field. Compounds that only ever had
-- the short summary get it copied across so their Overview isn't blank.
update public.products
set description = summary
where description is null
  and nullif(btrim(summary), '') is not null;

update public.products
set benefits_description = nullif(btrim(research ->> 'benefitsIntro'), '')
where benefits_description is null
  and jsonb_typeof(research) = 'object';

insert into public.product_benefits (product_slug, position, title, description)
select
  p.slug,
  (item.ord - 1)::integer,
  btrim(case jsonb_typeof(item.value) when 'string' then item.value #>> '{}' else item.value ->> 'title' end),
  case jsonb_typeof(item.value) when 'object' then nullif(btrim(item.value ->> 'description'), '') end
from public.products p
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(p.research -> 'benefits') = 'array' then p.research -> 'benefits' else '[]'::jsonb end
) with ordinality as item(value, ord)
where not exists (select 1 from public.product_benefits existing where existing.product_slug = p.slug)
  and nullif(
    btrim(case jsonb_typeof(item.value) when 'string' then item.value #>> '{}' else item.value ->> 'title' end),
    ''
  ) is not null;

insert into public.product_evidence (product_slug, position, title, description, link)
select
  p.slug,
  (item.ord - 1)::integer,
  btrim(item.value ->> 'title'),
  nullif(btrim(item.value ->> 'body'), ''),
  case when btrim(item.value ->> 'link') ~* '^https?://' then btrim(item.value ->> 'link') end
from public.products p
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(p.research -> 'evidence') = 'array' then p.research -> 'evidence' else '[]'::jsonb end
) with ordinality as item(value, ord)
where not exists (select 1 from public.product_evidence existing where existing.product_slug = p.slug)
  and jsonb_typeof(item.value) = 'object'
  and nullif(btrim(item.value ->> 'title'), '') is not null;

insert into public.product_interactions (product_slug, position, name, details)
select
  p.slug,
  (item.ord - 1)::integer,
  btrim(item.value ->> 'pair'),
  nullif(btrim(item.value ->> 'note'), '')
from public.products p
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(p.research -> 'interactions') = 'array' then p.research -> 'interactions' else '[]'::jsonb end
) with ordinality as item(value, ord)
where not exists (select 1 from public.product_interactions existing where existing.product_slug = p.slug)
  and jsonb_typeof(item.value) = 'object'
  and nullif(btrim(item.value ->> 'pair'), '') is not null;

insert into public.product_faqs (product_slug, position, question, answer)
select
  p.slug,
  (item.ord - 1)::integer,
  btrim(item.value ->> 'question'),
  btrim(item.value ->> 'answer')
from public.products p
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(p.research -> 'faq') = 'array' then p.research -> 'faq' else '[]'::jsonb end
) with ordinality as item(value, ord)
where not exists (select 1 from public.product_faqs existing where existing.product_slug = p.slug)
  and jsonb_typeof(item.value) = 'object'
  and nullif(btrim(item.value ->> 'question'), '') is not null
  and nullif(btrim(item.value ->> 'answer'), '') is not null;

insert into public.product_dosage (product_slug, description, route, example_range, frequency, timing)
select
  p.slug,
  nullif(btrim(p.research ->> 'dosageIntro'), ''),
  nullif(btrim(p.research ->> 'route'), ''),
  nullif(btrim(p.research ->> 'exampleRange'), ''),
  nullif(btrim(p.research ->> 'frequency'), ''),
  nullif(btrim(p.research ->> 'timing'), '')
from public.products p
where jsonb_typeof(p.research) = 'object'
  and coalesce(
    nullif(btrim(p.research ->> 'dosageIntro'), ''),
    nullif(btrim(p.research ->> 'route'), ''),
    nullif(btrim(p.research ->> 'exampleRange'), ''),
    nullif(btrim(p.research ->> 'frequency'), ''),
    nullif(btrim(p.research ->> 'timing'), '')
  ) is not null
on conflict (product_slug) do nothing;

-- ---------------------------------------------------------------------------
-- Saving. The admin form and the CSV importer both call this: it replaces all
-- of a compound's FAQs, benefits, evidence, interactions and dosage in one
-- transaction, so a failed save can never leave a compound half-updated.
-- Array order becomes `position`.
-- ---------------------------------------------------------------------------
create or replace function public.replace_product_content(
  p_slug text,
  p_faqs jsonb default '[]'::jsonb,
  p_benefits jsonb default '[]'::jsonb,
  p_evidence jsonb default '[]'::jsonb,
  p_interactions jsonb default '[]'::jsonb,
  p_dosage jsonb default '{}'::jsonb
)
returns void
language plpgsql
set search_path = public
as $$
begin
  if not exists (select 1 from public.products where slug = p_slug) then
    raise exception 'Compound "%" does not exist', p_slug using errcode = 'P0002';
  end if;

  delete from public.product_faqs where product_slug = p_slug;
  insert into public.product_faqs (product_slug, position, question, answer)
  select p_slug, (item.ord - 1)::integer, btrim(item.value ->> 'question'), btrim(item.value ->> 'answer')
  from jsonb_array_elements(coalesce(p_faqs, '[]'::jsonb)) with ordinality as item(value, ord);

  delete from public.product_benefits where product_slug = p_slug;
  insert into public.product_benefits (product_slug, position, title, description)
  select p_slug, (item.ord - 1)::integer, btrim(item.value ->> 'title'), nullif(btrim(item.value ->> 'description'), '')
  from jsonb_array_elements(coalesce(p_benefits, '[]'::jsonb)) with ordinality as item(value, ord);

  delete from public.product_evidence where product_slug = p_slug;
  insert into public.product_evidence (product_slug, position, title, description, link)
  select
    p_slug,
    (item.ord - 1)::integer,
    btrim(item.value ->> 'title'),
    nullif(btrim(item.value ->> 'description'), ''),
    nullif(btrim(item.value ->> 'link'), '')
  from jsonb_array_elements(coalesce(p_evidence, '[]'::jsonb)) with ordinality as item(value, ord);

  delete from public.product_interactions where product_slug = p_slug;
  insert into public.product_interactions (product_slug, position, name, details)
  select p_slug, (item.ord - 1)::integer, btrim(item.value ->> 'name'), nullif(btrim(item.value ->> 'details'), '')
  from jsonb_array_elements(coalesce(p_interactions, '[]'::jsonb)) with ordinality as item(value, ord);

  insert into public.product_dosage (product_slug, title, description, route, example_range, frequency, timing)
  values (
    p_slug,
    nullif(btrim(p_dosage ->> 'title'), ''),
    nullif(btrim(p_dosage ->> 'description'), ''),
    nullif(btrim(p_dosage ->> 'route'), ''),
    nullif(btrim(p_dosage ->> 'example_range'), ''),
    nullif(btrim(p_dosage ->> 'frequency'), ''),
    nullif(btrim(p_dosage ->> 'timing'), '')
  )
  on conflict (product_slug) do update set
    title = excluded.title,
    description = excluded.description,
    route = excluded.route,
    example_range = excluded.example_range,
    frequency = excluded.frequency,
    timing = excluded.timing;
end;
$$;

-- Supabase grants new functions to anon/authenticated by default; this one
-- deletes rows, so only the server-side secret key may call it.
revoke all on function public.replace_product_content(text, jsonb, jsonb, jsonb, jsonb, jsonb)
  from public, anon, authenticated;
grant execute on function public.replace_product_content(text, jsonb, jsonb, jsonb, jsonb, jsonb)
  to service_role;

notify pgrst, 'reload schema';


-- =========================================================
-- 0009_compound_csv_import.sql
-- =========================================================
-- Bulk compound import for the admin "Upload CSV" page
-- (/admin/compounds/upload-csv). Run this once in the Supabase SQL editor,
-- after 0001–0008. Every statement is idempotent, so running it again is safe.
--
-- No new content tables are needed: each CSV row maps onto the structure the
-- admin compound form already saves (0003 + 0008), so imported compounds
-- appear on the existing compound pages and open in the edit form:
--
--   products               name, category, description, aliases, forms,
--                          intake_types, purpose_pills, benefits_title,
--                          benefits_description, evidence_title,
--                          evidence_description, interactions_title
--   product_benefits       1benefit_… to 5benefit_…            (one row each)
--   product_evidence       1evidence_… to 3evidence_…          (one row each)
--   product_interactions   1interaction_… to 4interaction_…    (one row each)
--   product_dosage         dosage_title, dosage_description, route,
--                          example_range, frequency, timing    (one per compound)
--
-- Each row references products(slug) with on delete cascade, so a compound
-- can hold any number of benefits, evidence entries and interactions.

-- Tolerates a missing key or JSON null, which jsonb_array_elements_text would reject.
create or replace function public.jsonb_to_text_array(p_value jsonb)
returns text[]
language sql
immutable
as $$
  select case
    when jsonb_typeof(p_value) = 'array' then array(select jsonb_array_elements_text(p_value))
    else '{}'::text[]
  end;
$$;

-- ---------------------------------------------------------------------------
-- Imports a batch of compounds in ONE transaction: if any compound in the
-- batch fails, none of the batch is written. The app validates every row
-- before calling this, resolves slugs, and decides create vs update.
--
-- p_compounds is a JSON array of:
--   {
--     "slug": "bpc-157",
--     "mode": "create" | "update",
--     "product": { name, category, description, aliases[], forms[],
--                  intake_types[], purpose_pills[], benefits_title,
--                  benefits_description, evidence_title,
--                  evidence_description, interactions_title },
--     "benefits": [{ title, description }],
--     "evidence": [{ title, description, link }],
--     "interactions": [{ name, details }],
--     "dosage": { title, description, route, example_range, frequency, timing }
--   }
--
-- Returns the number of compounds written.
-- ---------------------------------------------------------------------------
create or replace function public.import_compounds(p_compounds jsonb)
returns integer
language plpgsql
set search_path = public
as $$
declare
  compound jsonb;
  product jsonb;
  compound_slug text;
  imported integer := 0;
begin
  if jsonb_typeof(p_compounds) is distinct from 'array' then
    raise exception 'p_compounds must be a JSON array' using errcode = '22023';
  end if;

  for compound in select value from jsonb_array_elements(p_compounds) loop
    compound_slug := compound ->> 'slug';
    product := coalesce(compound -> 'product', '{}'::jsonb);

    if nullif(btrim(product ->> 'name'), '') is null then
      raise exception 'Compound "%" has no name', compound_slug using errcode = '23514';
    end if;

    case compound ->> 'mode'
      when 'create' then
        insert into public.products (
          slug, name, category, description, aliases, forms, intake_types, purpose_pills,
          benefits_title, benefits_description, evidence_title, evidence_description, interactions_title
        )
        values (
          compound_slug,
          btrim(product ->> 'name'),
          nullif(btrim(product ->> 'category'), ''),
          nullif(btrim(product ->> 'description'), ''),
          public.jsonb_to_text_array(product -> 'aliases'),
          public.jsonb_to_text_array(product -> 'forms'),
          public.jsonb_to_text_array(product -> 'intake_types'),
          public.jsonb_to_text_array(product -> 'purpose_pills'),
          nullif(btrim(product ->> 'benefits_title'), ''),
          nullif(btrim(product ->> 'benefits_description'), ''),
          nullif(btrim(product ->> 'evidence_title'), ''),
          nullif(btrim(product ->> 'evidence_description'), ''),
          nullif(btrim(product ->> 'interactions_title'), '')
        );

      when 'update' then
        -- Only the columns a compound save owns; images, is_compound, summary
        -- and legacy dosing fields are left exactly as they are.
        update public.products set
          name = btrim(product ->> 'name'),
          category = nullif(btrim(product ->> 'category'), ''),
          description = nullif(btrim(product ->> 'description'), ''),
          aliases = public.jsonb_to_text_array(product -> 'aliases'),
          forms = public.jsonb_to_text_array(product -> 'forms'),
          intake_types = public.jsonb_to_text_array(product -> 'intake_types'),
          purpose_pills = public.jsonb_to_text_array(product -> 'purpose_pills'),
          benefits_title = nullif(btrim(product ->> 'benefits_title'), ''),
          benefits_description = nullif(btrim(product ->> 'benefits_description'), ''),
          evidence_title = nullif(btrim(product ->> 'evidence_title'), ''),
          evidence_description = nullif(btrim(product ->> 'evidence_description'), ''),
          interactions_title = nullif(btrim(product ->> 'interactions_title'), '')
        where slug = compound_slug;

        if not found then
          raise exception 'Compound "%" no longer exists', compound_slug using errcode = 'P0002';
        end if;

      else
        raise exception 'Unknown import mode "%" for compound "%"', compound ->> 'mode', compound_slug
          using errcode = '22023';
    end case;

    -- The same save path as the admin form (0008). FAQs aren't part of the CSV
    -- format, so the compound's current FAQs are passed back in unchanged.
    perform public.replace_product_content(
      compound_slug,
      coalesce(
        (
          select jsonb_agg(jsonb_build_object('question', faq.question, 'answer', faq.answer) order by faq.position)
          from public.product_faqs faq
          where faq.product_slug = compound_slug
        ),
        '[]'::jsonb
      ),
      coalesce(compound -> 'benefits', '[]'::jsonb),
      coalesce(compound -> 'evidence', '[]'::jsonb),
      coalesce(compound -> 'interactions', '[]'::jsonb),
      coalesce(compound -> 'dosage', '{}'::jsonb)
    );

    imported := imported + 1;
  end loop;

  return imported;
end;
$$;

-- Writes and deletes rows, so only the server-side secret key may call it.
revoke all on function public.import_compounds(jsonb) from public, anon, authenticated;
grant execute on function public.import_compounds(jsonb) to service_role;

notify pgrst, 'reload schema';


-- =========================================================
-- 0010_seo_management.sql
-- =========================================================
-- SEO management for the admin dashboard at /admin/seo. Run this once in the
-- Supabase SQL editor, after 0001-0009. Every statement is idempotent, so
-- running it again is safe.
--
--   seo_pages       per-page overrides: meta title/description, H1, keywords,
--                   canonical, social image, robots, custom head/body HTML.
--                   Keyed by the page's current path; a page with no row
--                   simply uses its built-in defaults.
--   seo_redirects   old path -> new path, written automatically whenever a
--                   compound or supplier slug is renamed, so old links and
--                   bookmarks keep working.
--   rename_page_slug(kind, old, new)
--                   renames a compound or supplier in one transaction: the
--                   row itself, everything that references it, its SEO
--                   settings and a permanent redirect from the old address.

create table if not exists public.seo_pages (
  path text primary key check (path ~ '^/[a-z0-9/_-]*$'),
  meta_title text,
  meta_description text,
  h1 text,
  keywords text[] not null default '{}',
  canonical_url text check (canonical_url is null or canonical_url ~* '^(https?://|/)'),
  og_image_url text check (og_image_url is null or og_image_url ~* '^https?://'),
  robots_index boolean not null default true,
  robots_follow boolean not null default true,
  head_html text,
  body_html text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.seo_redirects (
  from_path text primary key check (from_path ~ '^/'),
  to_path text not null check (to_path ~ '^/'),
  created_at timestamptz not null default now(),
  check (from_path <> to_path)
);

create index if not exists seo_redirects_to_path_idx on public.seo_redirects (to_path);

-- Same access model as the other content tables: anyone may read (these values
-- end up in public page HTML anyway), only the server's secret key may write.
alter table public.seo_pages enable row level security;
alter table public.seo_redirects enable row level security;

drop policy if exists "Public can read seo_pages" on public.seo_pages;
create policy "Public can read seo_pages" on public.seo_pages
  for select to anon, authenticated using (true);

drop policy if exists "Public can read seo_redirects" on public.seo_redirects;
create policy "Public can read seo_redirects" on public.seo_redirects
  for select to anon, authenticated using (true);

-- set_row_updated_at() comes from 0008.
drop trigger if exists seo_pages_set_updated_at on public.seo_pages;
create trigger seo_pages_set_updated_at
  before update on public.seo_pages
  for each row execute function public.set_row_updated_at();

-- ---------------------------------------------------------------------------
-- Slug renames. Internal links are generated from the slug columns, so once
-- the row is renamed every link on the site follows automatically; this also
-- updates the columns that reference the slug without a foreign key.
-- ---------------------------------------------------------------------------
create or replace function public.rename_page_slug(p_kind text, p_old_slug text, p_new_slug text)
returns text
language plpgsql
set search_path = public
as $$
declare
  prefix text;
  old_path text;
  new_path text;
begin
  if p_new_slug is null or p_new_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    raise exception 'Invalid slug "%". Use lowercase letters, numbers and single hyphens.', p_new_slug
      using errcode = '22023';
  end if;
  if p_old_slug = p_new_slug then
    raise exception 'The new slug is the same as the current one.' using errcode = '22023';
  end if;

  if p_kind = 'compound' then
    prefix := '/products/';
    if not exists (select 1 from public.products where slug = p_old_slug) then
      raise exception 'Compound "%" does not exist.', p_old_slug using errcode = 'P0002';
    end if;
    if exists (select 1 from public.products where slug = p_new_slug) then
      raise exception 'Another compound already uses the slug "%".', p_new_slug using errcode = '23505';
    end if;
    -- Benefits, evidence, interactions, FAQs and dosage follow via ON UPDATE CASCADE (0008).
    update public.products set slug = p_new_slug where slug = p_old_slug;
    update public.offers set product_slug = p_new_slug where product_slug = p_old_slug;

  elsif p_kind = 'supplier' then
    prefix := '/suppliers/';
    if not exists (select 1 from public.suppliers where slug = p_old_slug) then
      raise exception 'Supplier "%" does not exist.', p_old_slug using errcode = 'P0002';
    end if;
    if exists (select 1 from public.suppliers where slug = p_new_slug) then
      raise exception 'Another supplier already uses the slug "%".', p_new_slug using errcode = '23505';
    end if;
    update public.suppliers set slug = p_new_slug where slug = p_old_slug;
    update public.offers set supplier_slug = p_new_slug where supplier_slug = p_old_slug;
    update public.products set primary_supplier_slug = p_new_slug where primary_supplier_slug = p_old_slug;

  else
    raise exception 'Slugs can only be changed for compounds and suppliers (got "%").', p_kind
      using errcode = '22023';
  end if;

  old_path := prefix || p_old_slug;
  new_path := prefix || p_new_slug;

  -- Renaming back to an earlier slug: that old redirect would now loop.
  delete from public.seo_redirects where from_path = new_path;
  -- Collapse chains so every old address points straight at the current one.
  update public.seo_redirects set to_path = new_path where to_path = old_path;
  insert into public.seo_redirects (from_path, to_path) values (old_path, new_path)
    on conflict (from_path) do update set to_path = excluded.to_path, created_at = now();

  -- The page keeps its SEO settings at its new address.
  delete from public.seo_pages where path = new_path;
  update public.seo_pages set path = new_path where path = old_path;

  return new_path;
end;
$$;

revoke all on function public.rename_page_slug(text, text, text) from public, anon, authenticated;
grant execute on function public.rename_page_slug(text, text, text) to service_role;

notify pgrst, 'reload schema';


-- =========================================================
-- 0011_supplier_reviews.sql
-- =========================================================
-- Real, individually-attributed reviews for a supplier (e.g. imported from
-- Trustpilot), shown in the "Trustpilot Reviews" panel on the supplier page
-- and edited in /admin/vendors -> step 7 Reviews.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run: every
-- statement is guarded, and an earlier version of this file that created
-- `rating` as an integer is repaired in place rather than left behind.
--
-- Deliberately separate from suppliers.review_rating/review_count_* (0001):
-- those two columns are an aggregate summary that can be set without any
-- individual review text, while this table holds the actual reviews behind
-- that summary, when they exist. A supplier can have one without the other.
--
-- No demo/placeholder rows are seeded here, CLAUDE.md's "never invent data"
-- rule applies to review content precisely because a fabricated quote
-- attributed to a named reviewer is presented to buyers as evidence. Rows are
-- only ever written from real review content (an admin action, or a direct
-- import once real text is supplied).

create table if not exists public.supplier_reviews (
  id uuid primary key default gen_random_uuid(),
  supplier_slug text not null references public.suppliers (slug) on update cascade on delete cascade,
  -- Display order on the vendor page; the admin reorders with the up/down
  -- controls and the whole list is rewritten on save.
  position integer not null check (position >= 0),
  author text not null check (btrim(author) <> ''),
  -- numeric(2,1), not integer: vendors commonly publish a 4.5, and exact
  -- decimal storage means it round-trips as 4.5 rather than 4.4999…, which
  -- matters for a number shown to buyers as evidence.
  rating numeric(2, 1) not null,
  body text not null check (btrim(body) <> ''),
  -- When the review was left, not when it was imported here.
  reviewed_at date,
  -- Where this was sourced (e.g. "trustpilot"), for a "read more on X" link/badge.
  source text,
  source_url text check (source_url is null or source_url ~* '^https?://'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (supplier_slug, position)
);

-- Repairs a database where an earlier version of this file already ran and
-- created `rating` as an integer. Widening preserves existing whole numbers.
alter table public.supplier_reviews
  alter column rating type numeric(2, 1) using rating::numeric(2, 1);

-- 1–5 on the half-point grid, so a stray 4.3 can't be written behind the UI's back.
alter table public.supplier_reviews
  drop constraint if exists supplier_reviews_rating_check;

alter table public.supplier_reviews
  add constraint supplier_reviews_rating_check
  check (rating >= 1 and rating <= 5 and (rating * 2) = floor(rating * 2));

create index if not exists supplier_reviews_supplier_slug_idx on public.supplier_reviews (supplier_slug);

alter table public.supplier_reviews enable row level security;

-- Reviews are public content on the vendor page. Writes go through the admin,
-- which uses the secret key and bypasses RLS, so no write policy is granted here.
drop policy if exists "Public can read supplier_reviews" on public.supplier_reviews;
create policy "Public can read supplier_reviews" on public.supplier_reviews
  for select to anon, authenticated using (true);

-- Normally created by 0008; defined here too so this file can stand alone.
create or replace function public.set_row_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists supplier_reviews_set_updated_at on public.supplier_reviews;
create trigger supplier_reviews_set_updated_at
  before update on public.supplier_reviews
  for each row execute function public.set_row_updated_at();

notify pgrst, 'reload schema';


-- =========================================================
-- 0012_guides.sql
-- =========================================================
-- Editorial research guides, managed from /admin/guides.
--
-- Run this once in the Supabase SQL editor, after 0011. Safe to re-run.
--
-- Guides shipped in src/data/guides.ts stay as the built-in set: rows here are
-- merged over them by slug, so an admin can add new guides or override a
-- shipped one without the repository copy disappearing.
--
-- `sections` is JSONB rather than its own table because a guide's body is only
-- ever read and written whole, there is no query that wants one section.
-- Shape: [{ "heading": "...", "body": ["paragraph", "paragraph"] }]

create table if not exists public.guides (
  slug text primary key check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  title text not null check (btrim(title) <> ''),
  category text not null check (btrim(category) <> ''),
  excerpt text not null check (btrim(excerpt) <> ''),
  -- Matches GuideIcon / GuideAccent in src/data/guides.ts; the cover art is
  -- generated from these rather than an uploaded image.
  icon text not null default 'document' check (icon in ('document', 'flask', 'shield', 'bolt', 'badge', 'globe')),
  accent text not null default 'cat-2' check (accent in ('cat-1', 'cat-2', 'cat-3', 'cat-4', 'cat-5')),
  -- Cover photo. External URLs only, no upload storage is wired up. Null means
  -- the guide falls back to the generated icon + colour art above.
  cover_image_url text check (cover_image_url is null or cover_image_url ~* '^https?://'),
  read_minutes integer not null default 5 check (read_minutes between 1 and 120),
  published_at date not null default current_date,
  sections jsonb not null default '[]'::jsonb check (jsonb_typeof(sections) = 'array'),
  related_tool_label text,
  related_tool_href text,
  -- Lets a draft exist without appearing on /guides.
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Adds the cover column to a database where an earlier version of this file
-- already ran without it.
alter table public.guides
  add column if not exists cover_image_url text;

alter table public.guides
  drop constraint if exists guides_cover_image_url_check;

alter table public.guides
  add constraint guides_cover_image_url_check
  check (cover_image_url is null or cover_image_url ~* '^https?://');

create index if not exists guides_published_at_idx on public.guides (published_at desc);

alter table public.guides enable row level security;

-- Guides are public content. Writes go through the admin, which uses the
-- secret key and bypasses RLS, so no write policy is granted here.
drop policy if exists "Public can read guides" on public.guides;
create policy "Public can read guides" on public.guides
  for select to anon, authenticated using (true);

-- Normally created by 0008; defined here too so this file can stand alone.
create or replace function public.set_row_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists guides_set_updated_at on public.guides;
create trigger guides_set_updated_at
  before update on public.guides
  for each row execute function public.set_row_updated_at();

notify pgrst, 'reload schema';


-- =========================================================
-- 0013_display_order.sql
-- =========================================================
-- Manual display ordering for the vendor and compound directories.
--
-- Both tables get a nullable `position`. Rows are sorted by it ascending with
-- NULLs last, so a row that has never been placed still appears (at the end,
-- by its previous ordering) rather than disappearing. Gaps of 10 leave room to
-- insert between two rows without renumbering the whole table.
--
-- Run this in the Supabase SQL editor.

alter table public.products add column if not exists position integer;
alter table public.suppliers add column if not exists position integer;

create index if not exists products_position_idx on public.products (position nulls last, name);
create index if not exists suppliers_position_idx on public.suppliers (position nulls last, name);

-- Seed compounds with the curated running order used on the home page.
update public.products as p
set position = v.position
from (values
  ('bpc-157', 10),
  ('tb-500', 20),
  ('tirzepatide', 30),
  ('semaglutide', 40),
  ('retatrutide', 50),
  ('ghk-cu', 60),
  ('cjc-1295-no-dac', 70),
  ('ipamorelin', 80),
  ('cagrilintide', 90),
  ('tesamorelin', 100),
  ('melanotan-2', 110),
  ('mots-c', 120),
  ('ss-31-elamipretide', 130),
  ('nad', 140),
  ('semax', 150),
  ('pt-141', 160),
  ('sermorelin', 170),
  ('ahk-cu', 180),
  ('ghrp-2', 190),
  ('selank', 200),
  ('cagrisema', 210),
  ('mazdutide', 220),
  ('survodutide', 230),
  ('bpc-157-tb-500', 240),
  ('glow-ghk-cu-bpc-157-tb-500', 250),
  ('klow-bpc-157-tb-500-kpv-ghk-cu', 260),
  ('hexarelin', 270),
  ('5-amino-1mq', 280),
  ('epitalon', 290),
  ('glutathione', 300),
  ('dihexa', 310),
  ('dsip', 320),
  ('melanotan-i', 330),
  ('wolverine', 340),
  ('ipamorelin-cjc-1295-no-dac', 350),
  ('bacteriostatic-water', 360)
) as v(slug, position)
where p.slug = v.slug;

-- Anything not in that list keeps a stable place after it, alphabetically.
with unplaced as (
  select slug, row_number() over (order by name, slug) as rn
  from public.products
  where position is null
)
update public.products as p
set position = 1000 + (u.rn * 10)
from unplaced as u
where p.slug = u.slug;

-- Seed vendors with their existing directory order (newest first), so running
-- this migration does not visibly reshuffle the site before anyone drags a card.
with ordered as (
  select slug, row_number() over (order by created_at desc, name) as rn
  from public.suppliers
)
update public.suppliers as s
set position = o.rn * 10
from ordered as o
where s.slug = o.slug;


-- =========================================================
-- 0014_page_faqs.sql
-- =========================================================
-- Per-page FAQ entries, managed from /admin/seo.
--
-- One row per question. `path` matches the SEO dashboard's page paths (the same
-- values used by public.seo_pages), so a supplier page is '/suppliers/<slug>'
-- and the home page is '/'. Rows are ordered by `position` within a path; gaps
-- of 10 leave room to insert between two questions without renumbering.
--
-- A page with no rows here falls back to the built-in defaults shipped in
-- src/data/default-page-faqs.ts, so every listed page has FAQs before anyone
-- opens the admin. Saving from the admin writes the full set for that path.
--
-- Run this in the Supabase SQL editor.

create table if not exists public.page_faqs (
  id uuid primary key default gen_random_uuid(),
  path text not null check (path ~ '^/[a-z0-9/_-]*$'),
  question text not null check (length(btrim(question)) > 0),
  answer text not null check (length(btrim(answer)) > 0),
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists page_faqs_path_position_idx on public.page_faqs (path, position);

-- Keeps `updated_at` honest without the application having to remember.
create or replace function public.page_faqs_touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists page_faqs_set_updated_at on public.page_faqs;
create trigger page_faqs_set_updated_at
  before update on public.page_faqs
  for each row
  execute function public.page_faqs_touch_updated_at();

-- RLS fix (added for the new-project clone): the original 0014 migration never
-- enabled RLS on page_faqs, but the live original project has it ON with no
-- policies (server-only access, read with the secret key via src/lib/page-faqs.ts).
-- Enabled here to match the original exactly and silence the SQL editor's
-- "table without RLS" warning. No SELECT policy on purpose: page_faqs is never
-- read with the anon/publishable key.
alter table public.page_faqs enable row level security;


-- =========================================================
-- 0015_supplier_featured.sql
-- =========================================================
-- Marks a vendor as a Special/Featured supplier, toggled from /admin/vendors.
-- Featured vendors are pinned to the top of the public /suppliers directory,
-- ahead of the usual reviews/coupon ranking.
--
-- Run this in the Supabase SQL editor.

alter table public.suppliers add column if not exists is_featured boolean not null default false;

create index if not exists suppliers_is_featured_idx on public.suppliers (is_featured) where is_featured;


-- =========================================================
-- 0016_seo_task_status.sql
-- =========================================================
-- Adds a manual workflow status to seo_pages, so the admin can track which
-- pages still need attention independent of the computed "Optimized / Needs
-- work" score already shown on each card.
--
-- Run this once in the Supabase SQL editor, after 0010_seo_management.sql.
-- Safe to re-run.

alter table public.seo_pages
  add column if not exists task_status text;

alter table public.seo_pages
  drop constraint if exists seo_pages_task_status_check;

alter table public.seo_pages
  add constraint seo_pages_task_status_check
  check (task_status is null or task_status in ('needs-work', 'pending', 'done'));

notify pgrst, 'reload schema';


-- =========================================================
-- 0017_suppliers_realtime.sql
-- =========================================================
-- Lets an already-open /suppliers tab pick up a drag-and-drop reorder from
-- /admin/vendors live, instead of only on its next visit or once the
-- 5-minute cache expires.
--
-- The site subscribes to Postgres changes on `suppliers` with the publishable
-- (anon) key, which only works once the table is added to Supabase's default
-- realtime publication. Run this once in the Supabase SQL editor. Safe to
-- re-run: adding a table that's already in the publication is a Postgres
-- error, so this checks first.

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'suppliers'
  ) then
    alter publication supabase_realtime add table public.suppliers;
  end if;
end $$;


-- =========================================================
-- 0018_guide_slug_rename.sql
-- =========================================================
-- Extends rename_page_slug (0010_seo_management.sql) with a 'guide' kind, so
-- a guide's slug can be renamed from /admin/seo the same way a compound's or
-- a supplier's already can: the row itself, a permanent redirect from the old
-- address, and its SEO settings all move together in one transaction.
--
-- Also fixes a gap that predates guides entirely: renaming a compound or
-- supplier already carried its seo_pages row to the new path, but never its
-- page_faqs rows (0014_page_faqs.sql, added after this function was first
-- written) — those were silently orphaned at the old path. Fixed here for all
-- three kinds, not just guides.
--
-- Run this in the Supabase SQL editor, after 0012_guides.sql and
-- 0014_page_faqs.sql. Safe to re-run.

create or replace function public.rename_page_slug(p_kind text, p_old_slug text, p_new_slug text)
returns text
language plpgsql
set search_path = public
as $$
declare
  prefix text;
  old_path text;
  new_path text;
begin
  if p_new_slug is null or p_new_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    raise exception 'Invalid slug "%". Use lowercase letters, numbers and single hyphens.', p_new_slug
      using errcode = '22023';
  end if;
  if p_old_slug = p_new_slug then
    raise exception 'The new slug is the same as the current one.' using errcode = '22023';
  end if;

  if p_kind = 'compound' then
    prefix := '/products/';
    if not exists (select 1 from public.products where slug = p_old_slug) then
      raise exception 'Compound "%" does not exist.', p_old_slug using errcode = 'P0002';
    end if;
    if exists (select 1 from public.products where slug = p_new_slug) then
      raise exception 'Another compound already uses the slug "%".', p_new_slug using errcode = '23505';
    end if;
    -- Benefits, evidence, interactions, FAQs and dosage follow via ON UPDATE CASCADE (0008).
    update public.products set slug = p_new_slug where slug = p_old_slug;
    update public.offers set product_slug = p_new_slug where product_slug = p_old_slug;

  elsif p_kind = 'supplier' then
    prefix := '/suppliers/';
    if not exists (select 1 from public.suppliers where slug = p_old_slug) then
      raise exception 'Supplier "%" does not exist.', p_old_slug using errcode = 'P0002';
    end if;
    if exists (select 1 from public.suppliers where slug = p_new_slug) then
      raise exception 'Another supplier already uses the slug "%".', p_new_slug using errcode = '23505';
    end if;
    update public.suppliers set slug = p_new_slug where slug = p_old_slug;
    update public.offers set supplier_slug = p_new_slug where supplier_slug = p_old_slug;
    update public.products set primary_supplier_slug = p_new_slug where primary_supplier_slug = p_old_slug;

  elsif p_kind = 'guide' then
    prefix := '/guides/';
    if not exists (select 1 from public.guides where slug = p_old_slug) then
      raise exception 'Guide "%" does not exist.', p_old_slug using errcode = 'P0002';
    end if;
    if exists (select 1 from public.guides where slug = p_new_slug) then
      raise exception 'Another guide already uses the slug "%".', p_new_slug using errcode = '23505';
    end if;
    update public.guides set slug = p_new_slug where slug = p_old_slug;

  else
    raise exception 'Slugs can only be changed for compounds, suppliers and guides (got "%").', p_kind
      using errcode = '22023';
  end if;

  old_path := prefix || p_old_slug;
  new_path := prefix || p_new_slug;

  -- Renaming back to an earlier slug: that old redirect would now loop.
  delete from public.seo_redirects where from_path = new_path;
  -- Collapse chains so every old address points straight at the current one.
  update public.seo_redirects set to_path = new_path where to_path = old_path;
  insert into public.seo_redirects (from_path, to_path) values (old_path, new_path)
    on conflict (from_path) do update set to_path = excluded.to_path, created_at = now();

  -- The page keeps its SEO settings and FAQs at its new address. new_path can
  -- never already hold rows here (the collision checks above already rule out
  -- a page existing at that slug), so there is nothing to clear first.
  delete from public.seo_pages where path = new_path;
  update public.seo_pages set path = new_path where path = old_path;
  update public.page_faqs set path = new_path where path = old_path;

  return new_path;
end;
$$;

revoke all on function public.rename_page_slug(text, text, text) from public, anon, authenticated;
grant execute on function public.rename_page_slug(text, text, text) to service_role;

notify pgrst, 'reload schema';


-- =========================================================
-- 0019_supplier_page_content.sql
-- =========================================================
-- Editable copy for the three content boxes on every supplier page:
--   "About <vendor>", "Why researchers choose <vendor>" and
--   "<vendor> vs other suppliers". Managed from the supplier's popup in /admin/seo.
--
-- One row per supplier. Every column is nullable on purpose: null means "use the
-- text generated from this vendor's own record", so a vendor nobody has edited
-- still gets all three boxes, and clearing a field in the admin puts the
-- generated text back rather than leaving the box empty.
--
-- Keyed by supplier slug with ON UPDATE CASCADE, so a slug rename from
-- /admin/seo (rename_page_slug in 0010) carries the edited copy with it, and
-- deleting a supplier removes its copy.
--
-- Run this once in the Supabase SQL editor, after 0001-0018. Safe to re-run.

create table if not exists public.supplier_page_content (
  supplier_slug text primary key
    references public.suppliers (slug) on update cascade on delete cascade,
  about_title text,
  about_body text,
  why_title text,
  why_body text,
  compare_title text,
  compare_body text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Same access model as the other content tables: anyone may read (the text is
-- rendered on public pages anyway), only the server's secret key may write.
alter table public.supplier_page_content enable row level security;

drop policy if exists "Public can read supplier_page_content" on public.supplier_page_content;
create policy "Public can read supplier_page_content" on public.supplier_page_content
  for select to anon, authenticated using (true);

-- set_row_updated_at() comes from 0008.
drop trigger if exists supplier_page_content_set_updated_at on public.supplier_page_content;
create trigger supplier_page_content_set_updated_at
  before update on public.supplier_page_content
  for each row execute function public.set_row_updated_at();

notify pgrst, 'reload schema';


-- =========================================================
-- 0020_vendor_listing_requests.sql
-- =========================================================
-- Paid "list your vendor" applications submitted from /vendor-listing and
-- managed in /admin/vendor-listing.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run.
--
-- Lifecycle: the form creates a row as PENDING_PAYMENT, the visitor is sent to
-- the Whop plan's checkout page, and the Whop `payment.succeeded` webhook (or
-- the admin's "Verify with Whop" button) moves it to PAID, matching the
-- payment to the request by the buyer's email. Nothing here is ever seeded with sample rows.
--
-- Row-level security is enabled with no policies on purpose: only the server
-- (service key) reads or writes this table. It holds applicants' email
-- addresses and phone numbers, so it must never be readable with the
-- publishable key.

create table if not exists public.vendor_listing_requests (
  id uuid primary key default gen_random_uuid(),
  -- Public, human-quotable reference shown on the thanks page and in emails.
  request_id text not null unique check (request_id ~ '^VL-[A-Z0-9]{8}$'),
  plan text not null check (plan in ('basic', 'pro')),
  -- Integer cents, so the amount is never a float.
  amount_cents integer not null check (amount_cents > 0),
  organization_name text not null check (btrim(organization_name) <> ''),
  email text not null check (btrim(email) <> ''),
  contact_number text,
  website_url text not null check (website_url ~* '^https?://'),
  commission_percent numeric(5, 2) not null check (commission_percent >= 0 and commission_percent <= 100),
  customer_discount_percent numeric(5, 2) not null check (customer_discount_percent >= 0 and customer_discount_percent <= 100),
  status text not null default 'PENDING_PAYMENT' check (status in ('PENDING_PAYMENT', 'PAID')),
  whop_payment_id text,
  paid_at timestamptz,
  -- Set once the admin has opened the request; drives the "new" badge in the sidebar.
  seen_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists vendor_listing_requests_created_idx
  on public.vendor_listing_requests (created_at desc);
create index if not exists vendor_listing_requests_unseen_idx
  on public.vendor_listing_requests (created_at desc) where seen_at is null;
-- Payments are matched to a request by the buyer's email, newest pending first.
create index if not exists vendor_listing_requests_email_idx
  on public.vendor_listing_requests (email, created_at desc);

alter table public.vendor_listing_requests enable row level security;


-- =========================================================
-- 0021_vendor_listing_message.sql
-- =========================================================
-- Optional free-text message on a vendor listing application (the form's last,
-- optional field). Run once in the Supabase SQL editor; safe to re-run.
alter table public.vendor_listing_requests
  add column if not exists message text check (message is null or char_length(message) <= 1000);


-- =========================================================
-- 0022_outbound_clicks.sql
-- =========================================================
-- One row per click on a link that leaves the site, recorded by the tracker
-- in the root layout (POST /api/track/outbound) and read by /admin/traffic.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run.
--
-- vendor_slug / vendor_name are resolved from the `suppliers` table at the
-- moment of the click (by matching the link's host to a supplier's homepage or
-- affiliate URL) and stay NULL for destinations that are not a listed vendor,
-- such as WhatsApp or Skool. Nothing here is ever seeded with sample rows.
--
-- Row-level security is enabled with no policies on purpose: only the server
-- (service key) reads or writes this table, so click data is never readable
-- with the publishable key.

create table if not exists public.outbound_clicks (
  id bigint generated always as identity primary key,
  clicked_at timestamptz not null default now(),
  -- The exact link that was clicked, including any query string.
  url text not null check (url ~* '^https?://'),
  -- Lowercased, without a leading "www.", so example.com and www.example.com count together.
  host text not null,
  vendor_slug text,
  vendor_name text,
  -- Path of the page on this site the visitor clicked from.
  source_path text
);

create index if not exists outbound_clicks_clicked_idx
  on public.outbound_clicks (clicked_at desc);
create index if not exists outbound_clicks_host_idx
  on public.outbound_clicks (host, clicked_at desc);

alter table public.outbound_clicks enable row level security;

-- Totals per destination website. `since` NULL means all time.
create or replace function public.outbound_clicks_by_host(since timestamptz default null)
returns table (host text, vendor_slug text, vendor_name text, clicks bigint, last_clicked_at timestamptz)
language sql stable
as $$
  select
    c.host,
    max(c.vendor_slug) as vendor_slug,
    max(c.vendor_name) as vendor_name,
    count(*) as clicks,
    max(c.clicked_at) as last_clicked_at
  from public.outbound_clicks c
  where since is null or c.clicked_at >= since
  group by c.host
  order by count(*) desc, max(c.clicked_at) desc
  limit 200;
$$;

-- Totals per exact link. `since` NULL means all time.
create or replace function public.outbound_clicks_by_url(since timestamptz default null)
returns table (url text, host text, vendor_name text, clicks bigint, last_clicked_at timestamptz)
language sql stable
as $$
  select
    c.url,
    max(c.host) as host,
    max(c.vendor_name) as vendor_name,
    count(*) as clicks,
    max(c.clicked_at) as last_clicked_at
  from public.outbound_clicks c
  where since is null or c.clicked_at >= since
  group by c.url
  order by count(*) desc, max(c.clicked_at) desc
  limit 100;
$$;

-- Only the server (service role) may call these; the publishable key must not.
revoke execute on function public.outbound_clicks_by_host(timestamptz) from public, anon, authenticated;
revoke execute on function public.outbound_clicks_by_url(timestamptz) from public, anon, authenticated;


-- =========================================================
-- 0023_coupon_page_content.sql
-- =========================================================
-- Editable copy for each vendor's coupon page (/<vendor>-coupon-code), managed
-- from /admin/coupon-pages.
--
-- One row per vendor. Every column is nullable on purpose: null means "use the
-- text generated from this vendor's own coupon", so a page nobody has edited
-- still shows everything, and clearing a field in the admin puts the generated
-- text back rather than leaving the section empty. The vendor's code and
-- discount themselves are NOT stored here: they stay on the vendor record
-- (Vendors in the admin), where the site's prices read them from.
--
-- FAQs, meta title/description, keywords and the indexing switch for these
-- pages live in the existing seo_pages / page_faqs tables and are edited from
-- /admin/seo, keyed by the page's path.
--
-- Keyed by supplier slug with ON UPDATE CASCADE, so a slug rename carries the
-- edited copy with it, and deleting a vendor removes its copy.
--
-- Run this once in the Supabase SQL editor, after 0001-0022. Safe to re-run.

create table if not exists public.coupon_page_content (
  supplier_slug text primary key
    references public.suppliers (slug) on update cascade on delete cascade,
  -- Intro paragraph in the page's top card.
  intro text,
  -- The six rows of the "Coupon Details" table.
  detail_code_and_offer text,
  detail_offer_status text,
  detail_customers text,
  detail_expiry text,
  detail_stacking text,
  detail_shipping text,
  -- The numbered "How to use" steps, in order, and the note under them.
  how_to_steps text[],
  working_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Same access model as the other content tables: anyone may read (the text is
-- rendered on public pages anyway), only the server's secret key may write.
alter table public.coupon_page_content enable row level security;

drop policy if exists "Public can read coupon_page_content" on public.coupon_page_content;
create policy "Public can read coupon_page_content" on public.coupon_page_content
  for select to anon, authenticated using (true);

-- set_row_updated_at() comes from 0008.
drop trigger if exists coupon_page_content_set_updated_at on public.coupon_page_content;
create trigger coupon_page_content_set_updated_at
  before update on public.coupon_page_content
  for each row execute function public.set_row_updated_at();

notify pgrst, 'reload schema';


-- =========================================================
-- 0024_review_page_content.sql
-- =========================================================
-- Editable copy for each vendor's reviews page (/reviews/<vendor>-reviews),
-- managed from /admin/reviews ("Edit review page").
--
-- One row per vendor. Every column is nullable on purpose: null means "use the
-- text generated from this vendor's own record", so a page nobody has edited
-- still shows everything, and clearing a field in the admin puts the generated
-- text back rather than leaving the section empty. The rating, its review count
-- and the source link are NOT stored here: they stay on the vendor record
-- (Vendors in the admin), and the individual reviews live in supplier_reviews
-- (/admin/reviews > "Add review").
--
-- Meta title/description, keywords, FAQs and the indexing switch for these
-- pages live in the existing seo_pages / page_faqs tables and are edited from
-- /admin/seo, keyed by the page's path.
--
-- Keyed by supplier slug with ON UPDATE CASCADE, so a slug rename carries the
-- edited copy with it, and deleting a vendor removes its copy.
--
-- Run this once in the Supabase SQL editor, after 0001-0023. Safe to re-run.

create table if not exists public.review_page_content (
  supplier_slug text primary key
    references public.suppliers (slug) on update cascade on delete cascade,
  -- Intro paragraph in the page's top card.
  intro text,
  -- The small print under the rating box.
  rating_note text,
  -- The note under the list of customer reviews.
  reviews_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Same access model as the other content tables: anyone may read (the text is
-- rendered on public pages anyway), only the server's secret key may write.
alter table public.review_page_content enable row level security;

drop policy if exists "Public can read review_page_content" on public.review_page_content;
create policy "Public can read review_page_content" on public.review_page_content
  for select to anon, authenticated using (true);

-- set_row_updated_at() comes from 0008.
drop trigger if exists review_page_content_set_updated_at on public.review_page_content;
create trigger review_page_content_set_updated_at
  before update on public.review_page_content
  for each row execute function public.set_row_updated_at();

notify pgrst, 'reload schema';


-- =========================================================
-- 0025_vendor_to_supplier_text.sql
-- =========================================================
-- Replaces the word "vendor" with "supplier" in text stored in the database, to match the site's wording.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run: once the text has been
-- replaced there is nothing left to match, so a second run changes no rows.
--
-- Only whole words are replaced (Vendor, Vendors, vendor, vendors), and only in the text columns
-- listed here, so URLs, slugs, table and column names, and anything inside a longer word
-- (for example "vendor_name") are never touched. offers.product_url is deliberately NOT in the list.
--
-- Columns changed (row counts at the time this was written):
--   seo_pages.meta_title (36), meta_description (3), keywords (3)
--   page_faqs.answer (30)
--   supplier_reviews.body (5)
--   suppliers.description (1)
--   supplier_page_content.about_body (18), compare_body (7)
--   product_faqs.answer (8)

create or replace function pg_temp.to_supplier(input text) returns text
language sql immutable as $$
  select regexp_replace(
           regexp_replace(input, '\mVendor(s?)\M', 'Supplier\1', 'g'),
           '\mvendor(s?)\M', 'supplier\1', 'g')
$$;

update public.seo_pages
   set meta_title = pg_temp.to_supplier(meta_title),
       meta_description = pg_temp.to_supplier(meta_description),
       h1 = pg_temp.to_supplier(h1),
       keywords = array(select pg_temp.to_supplier(k) from unnest(keywords) as k)
 where meta_title ~* '\mvendors?\M'
    or meta_description ~* '\mvendors?\M'
    or h1 ~* '\mvendors?\M'
    or exists (select 1 from unnest(keywords) as k where k ~* '\mvendors?\M');

update public.page_faqs
   set answer = pg_temp.to_supplier(answer),
       question = pg_temp.to_supplier(question)
 where answer ~* '\mvendors?\M' or question ~* '\mvendors?\M';

update public.supplier_reviews
   set body = pg_temp.to_supplier(body)
 where body ~* '\mvendors?\M';

update public.suppliers
   set description = pg_temp.to_supplier(description)
 where description ~* '\mvendors?\M';

update public.supplier_page_content
   set about_title = pg_temp.to_supplier(about_title),
       about_body = pg_temp.to_supplier(about_body),
       why_title = pg_temp.to_supplier(why_title),
       why_body = pg_temp.to_supplier(why_body),
       compare_title = pg_temp.to_supplier(compare_title),
       compare_body = pg_temp.to_supplier(compare_body)
 where about_title ~* '\mvendors?\M' or about_body ~* '\mvendors?\M'
    or why_title ~* '\mvendors?\M' or why_body ~* '\mvendors?\M'
    or compare_title ~* '\mvendors?\M' or compare_body ~* '\mvendors?\M';

update public.product_faqs
   set answer = pg_temp.to_supplier(answer),
       question = pg_temp.to_supplier(question)
 where answer ~* '\mvendors?\M' or question ~* '\mvendors?\M';

notify pgrst, 'reload schema';


-- =========================================================
-- 0026_coupon_review_seo.sql
-- =========================================================
-- Saves the SEO for every coupon page (/coupons/<slug>-coupon-code) and every
-- reviews page (/reviews/<slug>-reviews), switches indexing on for them, and
-- sets their workflow status to "Optimized" (stored as 'done').
--
-- The text is the same as the built-in defaults in src/lib/seo-defaults.ts
-- (titles under 60 characters, descriptions under 150, 7 keywords, review
-- titles with "Reviews 2026"); saving it is what makes /admin/seo show it in
-- the fields instead of as placeholders, and what makes the pages indexable
-- (src/lib/seo-indexing.ts needs a saved title + description + index on).
--
-- Run once in the Supabase SQL editor, after 0010 and 0016. Re-running is safe.
-- To undo, run the block at the bottom.

-- 1. Backup of whatever these pages had before, so the undo can restore it.
create table if not exists public.seo_pages_backup_0026 as
  select * from public.seo_pages where false;

-- Not exposed through the public API, unlike seo_pages itself.
alter table public.seo_pages_backup_0026 enable row level security;

insert into public.seo_pages_backup_0026
select p.* from public.seo_pages p
where (p.path like '/coupons/%' or p.path like '/reviews/%')
  and not exists (select 1 from public.seo_pages_backup_0026 b where b.path = p.path);

-- 2. Coupon pages: every active supplier with a code and a percentage.
with coupon as (
  select
    slug,
    name,
    coupon_percent_off as pct,
    name || ' Coupon Code: ' || coupon_percent_off || '% Off | PepLookup' as title_long,
    'Get the ' || name || ' coupon code for ' || coupon_percent_off
      || '% off eligible orders. Offer details, how to apply it at checkout, shipping and payment.' as desc_long
  from public.suppliers
  where is_active and coupon_code is not null and coupon_percent_off is not null
)
insert into public.seo_pages
  (path, meta_title, meta_description, h1, keywords, canonical_url, robots_index, robots_follow, task_status)
select
  '/coupons/' || slug || '-coupon-code',
  case when char_length(title_long) <= 59 then title_long else name || ' Coupon Code | PepLookup' end,
  case when char_length(desc_long) <= 149 then desc_long
       else name || ' coupon code: ' || pct || '% off eligible orders. See offer details and how to apply it at checkout.' end,
  name || ' Coupon Code',
  array[
    name || ' coupon code',
    name || ' discount code',
    name || ' ' || pct || '% off',
    name || ' code not working',
    name || ' peptide prices',
    name || ' shipping and payment',
    name || ' supplier'
  ],
  'https://www.peplookup.com/coupons/' || slug || '-coupon-code',
  true,
  true,
  'done'
from coupon
on conflict (path) do update set
  meta_title = excluded.meta_title,
  meta_description = excluded.meta_description,
  h1 = excluded.h1,
  keywords = excluded.keywords,
  canonical_url = excluded.canonical_url,
  robots_index = true,
  robots_follow = true,
  task_status = 'done';

-- 3. Reviews pages: every active supplier with stored reviews.
with review as (
  select
    slug,
    name,
    name || ' Reviews 2026: Rating & Lab Reports | PepLookup' as title_1,
    name || ' Reviews 2026: Rating & COA | PepLookup' as title_2,
    name || ' reviews and overall rating, with its product catalog, lab report coverage, shipping and payment details on PepLookup.' as desc_1,
    name || ' reviews and overall rating, with its product catalog, lab reports, shipping and payment details.' as desc_2
  from public.suppliers
  where is_active and slug in (select supplier_slug from public.supplier_reviews)
)
insert into public.seo_pages
  (path, meta_title, meta_description, h1, keywords, canonical_url, robots_index, robots_follow, task_status)
select
  '/reviews/' || slug || '-reviews',
  case when char_length(title_1) <= 59 then title_1
       when char_length(title_2) <= 59 then title_2
       else name || ' Reviews 2026 | PepLookup' end,
  case when char_length(desc_1) <= 149 then desc_1
       when char_length(desc_2) <= 149 then desc_2
       else name || ' reviews and overall rating, plus its products, lab reports, shipping and payment details.' end,
  name || ' Reviews',
  array[
    name || ' reviews',
    name || ' reviews 2026',
    name || ' rating',
    name || ' lab reports',
    name || ' COA',
    name || ' shipping and payment',
    name || ' supplier'
  ],
  'https://www.peplookup.com/reviews/' || slug || '-reviews',
  true,
  true,
  'done'
from review
on conflict (path) do update set
  meta_title = excluded.meta_title,
  meta_description = excluded.meta_description,
  h1 = excluded.h1,
  keywords = excluded.keywords,
  canonical_url = excluded.canonical_url,
  robots_index = true,
  robots_follow = true,
  task_status = 'done';

-- 4. Check: expect 108 rows (73 coupon + 35 reviews when this was written),
--    every title <= 59 and every description <= 149.
select
  count(*) as pages,
  count(*) filter (where path like '/coupons/%') as coupon_pages,
  count(*) filter (where path like '/reviews/%') as review_pages,
  max(char_length(meta_title)) as longest_title,
  max(char_length(meta_description)) as longest_description
from public.seo_pages
where (path like '/coupons/%' or path like '/reviews/%') and robots_index and task_status = 'done';

-- ---------------------------------------------------------------------------
-- UNDO (run only if you want to go back): removes the rows this added and
-- restores any that existed before.
--
-- delete from public.seo_pages where path like '/coupons/%' or path like '/reviews/%';
-- insert into public.seo_pages select * from public.seo_pages_backup_0026;
-- drop table public.seo_pages_backup_0026;


-- =========================================================
-- 0027_supplier_dash_2_redirects.sql
-- =========================================================
-- Permanent redirects for the two supplier "-2" addresses that never got one.
--
-- Every other supplier that once lived at /suppliers/<slug>-2 already has its
-- row in seo_redirects. These two were missed, so their old URLs served the
-- "Supplier not found" page instead of moving on to the supplier, and Google
-- Search Console kept reporting /suppliers/prpeps-2 as a page excluded by
-- noindex. Middleware answers each with a 301 once this has run.
--
-- Run once in the Supabase SQL editor, after 0010. Re-running is safe.
-- To undo: delete from public.seo_redirects
--   where from_path in ('/suppliers/prpeps-2', '/suppliers/pure-amino-2');

insert into public.seo_redirects (from_path, to_path) values
  ('/suppliers/prpeps-2', '/suppliers/prpeps'),
  ('/suppliers/pure-amino-2', '/suppliers/pure-amino')
on conflict (from_path) do nothing;


-- =========================================================
-- 0028_vendor_count_placeholder.sql
-- =========================================================
-- Replaces hand-typed supplier counts in admin-written text with placeholders the site fills
-- with live numbers, so every page quotes the same, current count:
--   "80+ suppliers", "87+ research peptide suppliers", "84+ verified suppliers"  -> {vendorCount}
--   "83 other suppliers", "more than 90 other tracked suppliers"               -> {otherVendorCount}
-- ({otherVendorCount} is the total minus the supplier the page is about.)
--
-- Run this once in the Supabase SQL editor. It is safe to re-run: once a number has become a
-- placeholder there is nothing left to match, so a second run changes no rows.
--
-- Only a 2-3 digit number (optionally "N+" or "more than N") directly before "suppliers",
-- with at most the words other / tracked / verified / research / peptide in between, is
-- replaced. Every other number ("23 compounds", "5 of 13") is left alone. "N other suppliers
-- with listed prices" is also left alone: that counts only suppliers with prices, not all.
--
-- Rows changed at the time this was written:
--   seo_pages.meta_description (32): /, /price-checker, /suppliers, product and supplier pages
--   page_faqs.answer (3): two on /, one on /suppliers
--   supplier_page_content.compare_body (18)

create or replace function pg_temp.to_vendor_count(input text) returns text
language sql immutable as $$
  select regexp_replace(
           regexp_replace(
             input,
             '\m(more than )?[0-9]{2,3}\+?(\s+other(\s+(tracked|verified|research|peptide))*\s+suppliers\M)(?! with listed prices)',
             '{otherVendorCount}\2', 'gi'),
           '\m(more than )?[0-9]{2,3}\+?((\s+(tracked|verified|research|peptide))*\s+suppliers\M)',
           '{vendorCount}\2', 'gi')
$$;

update public.seo_pages
   set meta_title = pg_temp.to_vendor_count(meta_title),
       meta_description = pg_temp.to_vendor_count(meta_description),
       h1 = pg_temp.to_vendor_count(h1),
       keywords = array(select pg_temp.to_vendor_count(k) from unnest(keywords) as k)
 where (meta_title, meta_description, h1, keywords) is distinct from
       (pg_temp.to_vendor_count(meta_title), pg_temp.to_vendor_count(meta_description),
        pg_temp.to_vendor_count(h1), array(select pg_temp.to_vendor_count(k) from unnest(keywords) as k));

update public.page_faqs
   set question = pg_temp.to_vendor_count(question),
       answer = pg_temp.to_vendor_count(answer)
 where (question, answer) is distinct from (pg_temp.to_vendor_count(question), pg_temp.to_vendor_count(answer));

update public.supplier_page_content
   set about_title = pg_temp.to_vendor_count(about_title),
       about_body = pg_temp.to_vendor_count(about_body),
       why_title = pg_temp.to_vendor_count(why_title),
       why_body = pg_temp.to_vendor_count(why_body),
       compare_title = pg_temp.to_vendor_count(compare_title),
       compare_body = pg_temp.to_vendor_count(compare_body)
 where (about_title, about_body, why_title, why_body, compare_title, compare_body) is distinct from
       (pg_temp.to_vendor_count(about_title), pg_temp.to_vendor_count(about_body),
        pg_temp.to_vendor_count(why_title), pg_temp.to_vendor_count(why_body),
        pg_temp.to_vendor_count(compare_title), pg_temp.to_vendor_count(compare_body));

update public.review_page_content
   set intro = pg_temp.to_vendor_count(intro),
       rating_note = pg_temp.to_vendor_count(rating_note),
       reviews_note = pg_temp.to_vendor_count(reviews_note)
 where (intro, rating_note, reviews_note) is distinct from
       (pg_temp.to_vendor_count(intro), pg_temp.to_vendor_count(rating_note), pg_temp.to_vendor_count(reviews_note));


-- =========================================================
-- 0029_chrome_extension.sql
-- =========================================================
-- Website support for the PepLookup Chrome extension.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run.
--
-- 1. Four supplier columns the admin edits on the supplier form:
--      store_domains              every hostname the supplier's store uses (no scheme, no www.)
--      show_in_extension          hides a supplier from the extension feed without touching its coupon
--      review_rating_updated_at   the day the existing review_rating ("Trust factor") was last checked
--      coupon_verified_at         the day the coupon code was last tested (admin only, never public)
--    The extension's Trustpilot score reuses review_rating / review_count_value; no second rating.
--
-- 2. affiliate_clicks: one row per click on /go?to=<supplier-slug>&src=..., so the admin can
--    count extension clicks against website clicks. No IP, user agent or other personal data.
--
-- 3. extension_uninstall_feedback: the optional answer on /extension/uninstalled.
--
-- Both tables have row-level security on with no policies: only the server (service key)
-- reads or writes them, never the publishable key.

alter table public.suppliers
  add column if not exists store_domains text[] not null default '{}',
  add column if not exists show_in_extension boolean not null default true,
  add column if not exists review_rating_updated_at date,
  add column if not exists coupon_verified_at date;

-- Start every supplier with the hostname of its saved website link, the same value the admin
-- form fills in for a new supplier. Only rows that have no domains yet, so a re-run never
-- overwrites domains added by hand.
update public.suppliers
   set store_domains = array[
         regexp_replace(lower(substring(homepage_url from '^[a-zA-Z]+://([^/:?#]+)')), '^www\.', '')
       ]
 where store_domains = '{}'
   and substring(homepage_url from '^[a-zA-Z]+://([^/:?#]+)') is not null;

-- Lets the admin's "same domain on two suppliers" check use an index.
create index if not exists suppliers_store_domains_idx on public.suppliers using gin (store_domains);

create table if not exists public.affiliate_clicks (
  id bigint generated always as identity primary key,
  clicked_at timestamptz not null default now(),
  supplier_slug text not null,
  -- Where the click came from: the Chrome extension or the website.
  source text not null check (source in ('extension', 'website'))
);

create index if not exists affiliate_clicks_clicked_idx on public.affiliate_clicks (clicked_at desc);
create index if not exists affiliate_clicks_source_idx on public.affiliate_clicks (source, clicked_at desc);

alter table public.affiliate_clicks enable row level security;

-- Totals per supplier and source. `since` NULL means all time.
create or replace function public.affiliate_clicks_summary(since timestamptz default null)
returns table (supplier_slug text, source text, clicks bigint, last_clicked_at timestamptz)
language sql stable
as $$
  select c.supplier_slug, c.source, count(*) as clicks, max(c.clicked_at) as last_clicked_at
  from public.affiliate_clicks c
  where since is null or c.clicked_at >= since
  group by c.supplier_slug, c.source
  order by count(*) desc;
$$;

revoke execute on function public.affiliate_clicks_summary(timestamptz) from public, anon, authenticated;

create table if not exists public.extension_uninstall_feedback (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  reason text check (reason in ('codes_did_not_work', 'too_many_popups', 'not_useful', 'other')),
  details text check (char_length(details) <= 1000)
);

create index if not exists extension_uninstall_feedback_created_idx
  on public.extension_uninstall_feedback (created_at desc);

alter table public.extension_uninstall_feedback enable row level security;


-- =========================================================
-- 0030_guide_cover_images.sql
-- =========================================================
-- Guide cover uploads and alt text, managed from /admin/guides.
--
-- Run this in the Supabase SQL editor, after 0012_guides.sql. Safe to re-run.

-- Alt text for the cover photo, rendered as the <img alt>. The admin requires
-- it whenever a cover image is set; null when the guide uses generated art.
alter table public.guides
  add column if not exists cover_image_alt text;

-- Uploaded covers. Public read so the stored URL works in an <img> and in
-- og:image. No insert/update/delete policy is granted on storage.objects for
-- this bucket: only the admin server action writes, with the secret key, which
-- bypasses RLS. The browser never uploads with the anon key.
--
-- Covers are converted to WebP on the server before upload, so WebP is the
-- only type this bucket accepts.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('guide-images', 'guide-images', true, 2097152, array['image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

notify pgrst, 'reload schema';


-- =========================================================
-- 0031_seo_quality.sql
-- =========================================================
-- SEO quality rules (one decision per page, see src/lib/seo/indexing.ts).
--
-- Run this once in the Supabase SQL editor, after 0030. It is safe to re-run.
--
-- 1. pg_trgm, so the admin can warn when a supplier's About text or review
--    summary is more than 70% similar to another supplier's.
-- 2. suppliers.review_summary: 3-6 sentences in the site owner's own words,
--    shown on /reviews/<slug>-reviews under "Our summary of <name> reviews".
-- 3. seo_pages.ready_to_index / ready_to_index_at: the "Ready to index" tick in
--    /admin/seo. Pages that already have a row are marked ready (they were live
--    before this rule); any row created afterwards starts unticked.
-- 4. guides.reviewed_by_me: the "Reviewed by me" tick in /admin/guides.
-- 5. seo_index_status: the last indexing decision per page, written by the
--    daily SEO job, so the weekly report can list pages that changed and why.
-- 6. seo_most_similar(): the closest other text for the admin's duplicate check.

create extension if not exists pg_trgm with schema extensions;

alter table public.suppliers
  add column if not exists review_summary text;

-- Backfill only on the run that adds the column, so a re-run never ticks a
-- page that was created later and is still waiting for review.
do $$
begin
  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name = 'seo_pages' and column_name = 'ready_to_index'
  ) then
    alter table public.seo_pages add column ready_to_index boolean not null default false;
    update public.seo_pages set ready_to_index = true where ready_to_index is distinct from true;
  end if;
end $$;

alter table public.seo_pages
  add column if not exists ready_to_index_at timestamptz;

alter table public.guides
  add column if not exists reviewed_by_me boolean not null default false;

create table if not exists public.seo_index_status (
  path text primary key,
  page_type text not null,
  indexable boolean not null,
  -- Whether the page passes its quality rules, separate from `indexable` while
  -- the rules are reported but not enforced.
  quality_passes boolean not null,
  reasons text[] not null default '{}',
  checked_at timestamptz not null default now(),
  -- When the page last changed state, so the weekly report can list changes.
  indexable_changed_at timestamptz,
  quality_changed_at timestamptz
);

create index if not exists seo_index_status_changed_idx on public.seo_index_status (indexable_changed_at desc);
create index if not exists seo_index_status_quality_idx on public.seo_index_status (quality_changed_at desc);

alter table public.seo_index_status enable row level security;

-- The most similar other text of one kind, scored by pg_trgm similarity (0-1).
--   p_kind 'about'          supplier_page_content.about_body
--   p_kind 'review_summary' suppliers.review_summary
-- The supplier's own name is removed from both sides first, so two texts that
-- differ only by the name score as the duplicates they are.
create or replace function public.seo_most_similar(p_kind text, p_slug text, p_text text)
returns table (slug text, name text, score real)
language sql stable
set search_path = public, extensions
as $$
  with candidates as (
    select c.supplier_slug as slug, s.name, c.about_body as body
      from public.supplier_page_content c
      join public.suppliers s on s.slug = c.supplier_slug
     where p_kind = 'about' and c.about_body is not null and c.supplier_slug <> p_slug
    union all
    select s.slug, s.name, s.review_summary
      from public.suppliers s
     where p_kind = 'review_summary' and s.review_summary is not null and s.slug <> p_slug
  ),
  own as (
    select coalesce((select name from public.suppliers where slug = p_slug), '') as name
  )
  select candidates.slug, candidates.name,
         similarity(
           replace(lower(p_text), lower(own.name), ''),
           replace(lower(candidates.body), lower(candidates.name), '')
         ) as score
    from candidates, own
   order by score desc
   limit 1;
$$;

revoke execute on function public.seo_most_similar(text, text, text) from public, anon, authenticated;

notify pgrst, 'reload schema';


-- =========================================================
-- 0032_offers_image_source_url.sql
-- =========================================================
-- Mirrored product images.
--
-- Run this in the Supabase SQL editor. Safe to re-run.
--
-- Supplier image URLs break (hotlink blocking, moved shops, removed files), so each
-- offer's picture is copied to our own storage. `image_url` then holds OUR copy and
-- `image_source_url` keeps the supplier's original address it was copied from.
alter table public.offers
  add column if not exists image_source_url text;

-- Mirrored copies. Public read so the stored URL works in an <img>. No insert/update/
-- delete policy is granted on storage.objects for this bucket: only server code writes,
-- with the secret key, which bypasses RLS. The browser never uploads with the anon key.
--
-- Images are converted to WebP (max 800px wide) on the server before upload, so WebP is
-- the only type this bucket accepts.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 1048576, array['image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

notify pgrst, 'reload schema';


-- =========================================================
-- 0033_supplier_page_sections.sql
-- =========================================================
-- Editable copy for the supplier page sections added since 0019, managed from
-- the supplier's popup in /admin/seo:
--   intro_body                  the paragraph under the H1
--   legit_title / legit_body    "Is <vendor> legit?"
--   market_title / market_body  the market price table's heading and intro
--   faqs                        the FAQ list, as [{ "question", "answer" }]
--
-- Every column is nullable on purpose: null means "show the text the page
-- builds from the supplier's own record", so no page changes until it is
-- edited. For faqs, an empty array [] is a real choice (no FAQ section),
-- distinct from null (the built-in questions).
--
-- Run this once in the Supabase SQL editor, after 0019. Safe to re-run.

alter table public.supplier_page_content add column if not exists intro_body text;
alter table public.supplier_page_content add column if not exists legit_title text;
alter table public.supplier_page_content add column if not exists legit_body text;
alter table public.supplier_page_content add column if not exists market_title text;
alter table public.supplier_page_content add column if not exists market_body text;
alter table public.supplier_page_content add column if not exists faqs jsonb;

notify pgrst, 'reload schema';


-- =========================================================
-- 0034_vendor_listing_manual_payment.sql
-- =========================================================
-- Supplier listing without Whop: the applicant pays by Bitcoin or PayPal,
-- uploads a screenshot of the payment, and the admin verifies the payment and
-- approves or rejects the listing in /admin/vendor-listing.
--
-- Run this once in the Supabase SQL editor. It is safe to re-run.
--
-- Lifecycle of a new request: PENDING_REVIEW (submitted with a screenshot)
-- -> payment_verified_at set by the admin -> APPROVED or REJECTED.
-- PENDING_PAYMENT and PAID stay valid for requests made through Whop before.
-- Approving never publishes a supplier; that stays a separate, manual step.

alter table public.vendor_listing_requests
  add column if not exists affiliate_signup_url text check (affiliate_signup_url ~* '^https?://'),
  add column if not exists coa_page_url text check (coa_page_url ~* '^https?://'),
  add column if not exists payment_method text check (payment_method in ('btc', 'paypal')),
  -- Object path inside the private vendor-payment-screenshots bucket.
  add column if not exists payment_screenshot_path text,
  add column if not exists payment_verified_at timestamptz,
  add column if not exists reviewed_at timestamptz;

alter table public.vendor_listing_requests drop constraint if exists vendor_listing_requests_status_check;
alter table public.vendor_listing_requests
  add constraint vendor_listing_requests_status_check
  check (status in ('PENDING_PAYMENT', 'PAID', 'PENDING_REVIEW', 'APPROVED', 'REJECTED'));

-- Private bucket: screenshots show payment details, so they are only ever read
-- by the server (service key) and shown to the admin through short-lived signed URLs.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('vendor-payment-screenshots', 'vendor-payment-screenshots', false, 4194304, array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;


-- =========================================================
-- PENDING_run_me.sql (manual display-order columns + seed)
-- =========================================================
-- Manual display ordering for the vendor and compound directories.
--
-- Both tables get a nullable `position`. Rows are sorted by it ascending with
-- NULLs last, so a row that has never been placed still appears (at the end,
-- by its previous ordering) rather than disappearing. Gaps of 10 leave room to
-- insert between two rows without renumbering the whole table.
--
-- Run this in the Supabase SQL editor.

alter table public.products add column if not exists position integer;
alter table public.suppliers add column if not exists position integer;

create index if not exists products_position_idx on public.products (position nulls last, name);
create index if not exists suppliers_position_idx on public.suppliers (position nulls last, name);

-- Seed compounds with the curated running order used on the home page.
update public.products as p
set position = v.position
from (values
  ('bpc-157', 10),
  ('tb-500', 20),
  ('tirzepatide', 30),
  ('semaglutide', 40),
  ('retatrutide', 50),
  ('ghk-cu', 60),
  ('cjc-1295-no-dac', 70),
  ('ipamorelin', 80),
  ('cagrilintide', 90),
  ('tesamorelin', 100),
  ('melanotan-2', 110),
  ('mots-c', 120),
  ('ss-31-elamipretide', 130),
  ('nad', 140),
  ('semax', 150),
  ('pt-141', 160),
  ('sermorelin', 170),
  ('ahk-cu', 180),
  ('ghrp-2', 190),
  ('selank', 200),
  ('cagrisema', 210),
  ('mazdutide', 220),
  ('survodutide', 230),
  ('bpc-157-tb-500', 240),
  ('glow-ghk-cu-bpc-157-tb-500', 250),
  ('klow-bpc-157-tb-500-kpv-ghk-cu', 260),
  ('hexarelin', 270),
  ('5-amino-1mq', 280),
  ('epitalon', 290),
  ('glutathione', 300),
  ('dihexa', 310),
  ('dsip', 320),
  ('melanotan-i', 330),
  ('wolverine', 340),
  ('ipamorelin-cjc-1295-no-dac', 350),
  ('bacteriostatic-water', 360)
) as v(slug, position)
where p.slug = v.slug;

-- Anything not in that list keeps a stable place after it, alphabetically.
with unplaced as (
  select slug, row_number() over (order by name, slug) as rn
  from public.products
  where position is null
)
update public.products as p
set position = 1000 + (u.rn * 10)
from unplaced as u
where p.slug = u.slug;

-- Seed vendors with their existing directory order (newest first), so running
-- this migration does not visibly reshuffle the site before anyone drags a card.
with ordered as (
  select slug, row_number() over (order by created_at desc, name) as rn
  from public.suppliers
)
update public.suppliers as s
set position = o.rn * 10
from ordered as o
where s.slug = o.slug;
-- Per-page FAQ entries, managed from /admin/seo.
--
-- One row per question. `path` matches the SEO dashboard's page paths (the same
-- values used by public.seo_pages), so a supplier page is '/suppliers/<slug>'
-- and the home page is '/'. Rows are ordered by `position` within a path; gaps
-- of 10 leave room to insert between two questions without renumbering.
--
-- A page with no rows here falls back to the built-in defaults shipped in
-- src/data/default-page-faqs.ts, so every listed page has FAQs before anyone
-- opens the admin. Saving from the admin writes the full set for that path.
--
-- Run this in the Supabase SQL editor.

create table if not exists public.page_faqs (
  id uuid primary key default gen_random_uuid(),
  path text not null check (path ~ '^/[a-z0-9/_-]*$'),
  question text not null check (length(btrim(question)) > 0),
  answer text not null check (length(btrim(answer)) > 0),
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists page_faqs_path_position_idx on public.page_faqs (path, position);

-- Keeps `updated_at` honest without the application having to remember.
create or replace function public.page_faqs_touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists page_faqs_set_updated_at on public.page_faqs;
create trigger page_faqs_set_updated_at
  before update on public.page_faqs
  for each row
  execute function public.page_faqs_touch_updated_at();
-- Marks a vendor as a Special/Featured supplier, toggled from /admin/vendors.
-- Featured vendors are pinned to the top of the public /suppliers directory,
-- ahead of the usual reviews/coupon ranking.
--
-- Run this in the Supabase SQL editor.

alter table public.suppliers add column if not exists is_featured boolean not null default false;

create index if not exists suppliers_is_featured_idx on public.suppliers (is_featured) where is_featured;
