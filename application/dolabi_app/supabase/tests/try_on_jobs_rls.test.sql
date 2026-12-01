begin;

create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  created_at,
  updated_at
)
values
  (
    '11111111-1111-4111-8111-111111111111',
    'authenticated',
    'authenticated',
    'try-on-rls-a@example.test',
    '',
    now(),
    now(),
    now()
  ),
  (
    '22222222-2222-4222-8222-222222222222',
    'authenticated',
    'authenticated',
    'try-on-rls-b@example.test',
    '',
    now(),
    now(),
    now()
  );

insert into public.clothing_items (
  id,
  user_id,
  name,
  category,
  color,
  color_value,
  photo_path
)
values
  (
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111',
    'Owner A top',
    'tops',
    'blue',
    255,
    '11111111-1111-4111-8111-111111111111/clothing_1.png'
  ),
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    '22222222-2222-4222-8222-222222222222',
    'Owner B top',
    'tops',
    'green',
    255,
    '22222222-2222-4222-8222-222222222222/clothing_1.png'
  );

insert into public.try_on_jobs (
  id,
  user_id,
  garment_id,
  person_image_path,
  result_image_path,
  idempotency_key,
  expires_at,
  status,
  completed_at
)
values
  (
    'aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa/person.png',
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa/result-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.png',
    'cccccccc-1111-4111-8111-cccccccccccc',
    now() + interval '1 day',
    'completed',
    now()
  ),
  (
    'bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb',
    '22222222-2222-4222-8222-222222222222',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    '22222222-2222-4222-8222-222222222222/bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb/person.png',
    '22222222-2222-4222-8222-222222222222/bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb/result-bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.png',
    'cccccccc-2222-4222-8222-cccccccccccc',
    now() + interval '1 day',
    'completed',
    now()
  ),
  (
    'aaaaaaaa-3333-4333-8333-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-3333-4333-8333-aaaaaaaaaaaa/person.png',
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-3333-4333-8333-aaaaaaaaaaaa/result-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.png',
    'cccccccc-3333-4333-8333-cccccccccccc',
    now() + interval '1 day',
    'awaiting_upload',
    null
  );

select throws_ok(
  $$
    insert into public.try_on_jobs (
      id, user_id, garment_id, person_image_path, result_image_path,
      idempotency_key, expires_at
    )
    values (
      'aaaaaaaa-4444-4444-8444-aaaaaaaaaaaa',
      '11111111-1111-4111-8111-111111111111',
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      '11111111-1111-4111-8111-111111111111/aaaaaaaa-4444-4444-8444-aaaaaaaaaaaa/person.png',
      '11111111-1111-4111-8111-111111111111/aaaaaaaa-4444-4444-8444-aaaaaaaaaaaa/result-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.png',
      'cccccccc-4444-4444-8444-cccccccccccc',
      now() + interval '1 day'
    )
  $$,
  '23503',
  null,
  'a job cannot reference another owner garment'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

select is(
  (select count(*)::integer from public.try_on_jobs),
  2,
  'owner A sees only owner A jobs'
);
select is(
  (select count(*)::integer from public.try_on_jobs where id = 'bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb'),
  0,
  'owner A cannot read owner B job'
);
select ok(
  not has_column_privilege('authenticated', 'public.try_on_jobs', 'status', 'UPDATE'),
  'authenticated clients cannot update job status'
);
select ok(
  not has_column_privilege('authenticated', 'public.try_on_jobs', 'user_id', 'UPDATE'),
  'authenticated clients cannot change job ownership'
);
select ok(
  not has_function_privilege(
    'authenticated',
    'public.claim_try_on_job(text, integer, integer, integer)',
    'EXECUTE'
  ),
  'authenticated clients cannot claim worker jobs'
);
select ok(
  has_function_privilege(
    'service_role',
    'public.claim_try_on_job(text, integer, integer, integer)',
    'EXECUTE'
  ),
  'the trusted service role can claim worker jobs'
);
select throws_ok(
  $$update public.try_on_jobs set status = 'failed' where id = 'aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa'$$,
  '42501',
  null,
  'direct client status mutation is denied'
);
select is(
  public.try_on_can_upload_person(
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-3333-4333-8333-aaaaaaaaaaaa/person.png'
  ),
  true,
  'owner A can upload to their pending job path'
);
select is(
  public.try_on_can_upload_person(
    '22222222-2222-4222-8222-222222222222/bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb/person.png'
  ),
  false,
  'owner A cannot upload to owner B job path'
);
select is(
  public.try_on_can_read_result(
    '11111111-1111-4111-8111-111111111111/aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa/result-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa.png'
  ),
  true,
  'owner A can read their completed result'
);
select is(
  public.try_on_can_read_result(
    '22222222-2222-4222-8222-222222222222/bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb/result-bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.png'
  ),
  false,
  'owner A cannot read owner B result'
);
select is(
  public.try_on_can_delete_media(
    '22222222-2222-4222-8222-222222222222/bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb/person.png'
  ),
  false,
  'owner A cannot delete owner B media'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  (select count(*)::integer from public.try_on_jobs),
  1,
  'owner B sees only owner B jobs'
);

select * from finish();
rollback;
