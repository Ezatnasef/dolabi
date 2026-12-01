create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  gender text not null default '',
  city text not null default '',
  style_preferences jsonb not null default '[]'::jsonb,
  person_photo_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.clothing_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  category text not null,
  color text not null,
  color_value integer not null,
  seasons jsonb not null default '[]'::jsonb,
  styles jsonb not null default '[]'::jsonb,
  material text not null default '',
  brand text,
  notes text,
  photo_path text,
  price numeric,
  times_worn integer not null default 0,
  last_worn_at timestamptz,
  is_favorite boolean not null default false,
  in_laundry boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.outfits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  occasion text not null,
  season text not null,
  reason text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.outfit_items (
  outfit_id uuid not null references public.outfits(id) on delete cascade,
  clothing_item_id uuid not null references public.clothing_items(id) on delete cascade,
  slot text not null,
  primary key (outfit_id, clothing_item_id)
);

create table if not exists public.planned_outfits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  outfit_id uuid not null references public.outfits(id) on delete cascade,
  planned_date date not null,
  notification_id integer,
  unique (user_id, planned_date)
);

create index if not exists clothing_items_user_id_idx
  on public.clothing_items (user_id, created_at desc);
create index if not exists outfits_user_id_idx
  on public.outfits (user_id, created_at desc);
create index if not exists planned_outfits_user_date_idx
  on public.planned_outfits (user_id, planned_date);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists clothing_items_set_updated_at on public.clothing_items;
create trigger clothing_items_set_updated_at
before update on public.clothing_items
for each row execute function public.set_updated_at();

drop trigger if exists outfits_set_updated_at on public.outfits;
create trigger outfits_set_updated_at
before update on public.outfits
for each row execute function public.set_updated_at();

create or replace function public.create_profile_for_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.create_profile_for_user();

alter table public.profiles enable row level security;
alter table public.clothing_items enable row level security;
alter table public.outfits enable row level security;
alter table public.outfit_items enable row level security;
alter table public.planned_outfits enable row level security;

create policy "Users manage their profile"
on public.profiles for all
using (id = auth.uid())
with check (id = auth.uid());

create policy "Users manage their clothing"
on public.clothing_items for all
using (user_id = auth.uid())
with check (user_id = auth.uid());

create policy "Users manage their outfits"
on public.outfits for all
using (user_id = auth.uid())
with check (user_id = auth.uid());

create policy "Users manage their outfit items"
on public.outfit_items for all
using (
  exists (
    select 1 from public.outfits
    where outfits.id = outfit_items.outfit_id
      and outfits.user_id = auth.uid()
  )
)
with check (
  exists (
    select 1 from public.outfits
    where outfits.id = outfit_items.outfit_id
      and outfits.user_id = auth.uid()
  )
  and exists (
    select 1 from public.clothing_items
    where clothing_items.id = outfit_items.clothing_item_id
      and clothing_items.user_id = auth.uid()
  )
);

create policy "Users manage their planned outfits"
on public.planned_outfits for all
using (user_id = auth.uid())
with check (user_id = auth.uid());

insert into storage.buckets (id, name, public)
values ('wardrobe-media', 'wardrobe-media', false)
on conflict (id) do nothing;

create policy "Users manage their wardrobe media"
on storage.objects for all
using (
  bucket_id = 'wardrobe-media'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'wardrobe-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
