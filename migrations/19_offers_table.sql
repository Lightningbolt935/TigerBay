-- ============================================================
-- 19_offers_table.sql
-- Matches live `public.offers` schema and ensures read RLS policy
-- ============================================================

create table if not exists public.offers (
  id              uuid primary key default gen_random_uuid(),
  branch_id       integer references public.branches(id) on delete set null,
  title           text not null,
  subtitle        text,
  description     text,
  price           numeric,
  image_url       text,
  items           jsonb default '[]'::jsonb,
  enquiry_message text,
  is_active       boolean not null default true,
  display_order   integer not null default 0,
  created_at      timestamptz not null default now()
);

create index if not exists idx_offers_branch_active
  on public.offers(branch_id, is_active, display_order);

alter table public.offers enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'offers'
      and policyname = 'Anyone can view active offers'
  ) then
    create policy "Anyone can view active offers"
      on public.offers for select
      using (is_active = true);
  end if;
end $$;
