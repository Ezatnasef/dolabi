alter table public.clothing_items
  add column if not exists laundry_started_at timestamptz,
  add column if not exists expected_available_at timestamptz;
