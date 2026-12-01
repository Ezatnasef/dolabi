create table if not exists public.recommendation_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  signature text not null,
  item_ids jsonb not null default '[]'::jsonb,
  occasion text not null default 'unknown',
  reason text not null default '',
  feedback text,
  rating smallint,
  shown_count integer not null default 1,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, signature),
  check (rating is null or rating between 1 and 5),
  check (feedback is null or feedback in (
    'viewed', 'liked', 'disliked', 'selected', 'worn', 'rejected'
  ))
);

create index if not exists recommendation_history_user_seen_idx
  on public.recommendation_history (user_id, last_seen_at desc);

alter table public.recommendation_history enable row level security;

drop policy if exists "Users manage recommendation history"
  on public.recommendation_history;
create policy "Users manage recommendation history"
on public.recommendation_history for all
using (user_id = auth.uid())
with check (user_id = auth.uid());

drop trigger if exists recommendation_history_set_updated_at
  on public.recommendation_history;
create trigger recommendation_history_set_updated_at
before update on public.recommendation_history
for each row execute function public.set_updated_at();
