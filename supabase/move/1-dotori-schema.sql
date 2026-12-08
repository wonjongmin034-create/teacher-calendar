-- ============================================================
-- [이사 1단계] dotori-village 프로젝트의 SQL Editor 에서 한 번 실행
-- 선생님 공유 캘린더의 표 6개와 함수를 빈 채로 만든다.
-- (schema.sql → schema-2 → schema-3 → schema-4 를 순서대로 이어 붙인 것. 여러 번 실행해도 안전)
-- 신령섬(도토리 마을) 표·함수와 이름이 겹치지 않는다 (모두 cal_ · play_ · leave_ · assess_ · meta_).
-- ============================================================

-- ---------- schema.sql ----------
-- 학급 선생님 공유 캘린더 (Supabase SQL Editor 에서 한 번 실행)
-- 표는 잠가 두고(정책 없음), 공유 코드를 아는 사람만 함수로 읽고 쓰게 합니다.

create table if not exists cal_events (
  id uuid primary key default gen_random_uuid(),
  room text not null,
  title text not null,
  start_date date not null,
  end_date date not null,
  all_day boolean not null default true,
  start_time time,
  end_time time,
  place text not null default '',
  memo text not null default '',
  category text not null default '기타',
  author text not null default '',
  updated_at timestamptz not null default now()
);
create index if not exists cal_events_room_idx on cal_events(room, start_date);
alter table cal_events enable row level security;

create or replace function cal_list(p_room text)
returns setof cal_events
language sql security definer set search_path = public as $$
  select * from cal_events
  where room = p_room and length(p_room) >= 4
  order by start_date, start_time nulls first;
$$;

create or replace function cal_save(p_room text, p_ev jsonb)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid := nullif(p_ev->>'id','')::uuid;
begin
  if length(p_room) < 4 then raise exception 'bad room'; end if;
  if v_id is not null and exists (select 1 from cal_events where id = v_id and room = p_room) then
    update cal_events set
      title = p_ev->>'title',
      start_date = (p_ev->>'start_date')::date,
      end_date = (p_ev->>'end_date')::date,
      all_day = (p_ev->>'all_day')::boolean,
      start_time = nullif(p_ev->>'start_time','')::time,
      end_time = nullif(p_ev->>'end_time','')::time,
      place = coalesce(p_ev->>'place',''),
      memo = coalesce(p_ev->>'memo',''),
      category = coalesce(p_ev->>'category','기타'),
      author = coalesce(p_ev->>'author',''),
      updated_at = now()
    where id = v_id and room = p_room;
    return v_id;
  end if;
  insert into cal_events (room, title, start_date, end_date, all_day, start_time, end_time, place, memo, category, author)
  values (p_room, p_ev->>'title', (p_ev->>'start_date')::date, (p_ev->>'end_date')::date,
          (p_ev->>'all_day')::boolean, nullif(p_ev->>'start_time','')::time, nullif(p_ev->>'end_time','')::time,
          coalesce(p_ev->>'place',''), coalesce(p_ev->>'memo',''), coalesce(p_ev->>'category','기타'), coalesce(p_ev->>'author',''))
  returning id into v_id;
  return v_id;
end $$;

create or replace function cal_delete(p_room text, p_id uuid)
returns void
language sql security definer set search_path = public as $$
  delete from cal_events where id = p_id and room = p_room;
$$;

grant execute on function cal_list(text), cal_save(text, jsonb), cal_delete(text, uuid) to anon;

-- ---------- schema-2-play-leave.sql ----------
-- 놀이교실 신청 + 조퇴 기록 (Supabase SQL Editor 에서 한 번 실행)

create table if not exists cal_play (
  id uuid primary key default gen_random_uuid(),
  room text not null,
  day date not null,
  class_name text not null,
  author text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists cal_play_room_idx on cal_play(room, day);
alter table cal_play enable row level security;

create table if not exists cal_leave (
  id uuid primary key default gen_random_uuid(),
  room text not null,
  day date not null,
  teacher text not null,
  leave_time time not null,
  reason text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists cal_leave_room_idx on cal_leave(room, day);
alter table cal_leave enable row level security;

create or replace function play_list(p_room text)
returns setof cal_play
language sql security definer set search_path = public as $$
  select * from cal_play where room = p_room and length(p_room) >= 4 order by day, created_at;
$$;

create or replace function play_save(p_room text, p_day date, p_class text, p_author text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if length(p_room) < 4 or length(trim(p_class)) = 0 then raise exception 'bad input'; end if;
  select id into v_id from cal_play where room = p_room and day = p_day and class_name = trim(p_class);
  if v_id is not null then return v_id; end if;
  insert into cal_play (room, day, class_name, author) values (p_room, p_day, trim(p_class), coalesce(p_author,''))
  returning id into v_id;
  return v_id;
end $$;

create or replace function play_delete(p_room text, p_id uuid)
returns void
language sql security definer set search_path = public as $$
  delete from cal_play where id = p_id and room = p_room;
$$;

create or replace function leave_list(p_room text)
returns setof cal_leave
language sql security definer set search_path = public as $$
  select * from cal_leave where room = p_room and length(p_room) >= 4 order by day, leave_time;
$$;

create or replace function leave_save(p_room text, p_day date, p_teacher text, p_time time, p_reason text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if length(p_room) < 4 or length(trim(p_teacher)) = 0 then raise exception 'bad input'; end if;
  insert into cal_leave (room, day, teacher, leave_time, reason)
  values (p_room, p_day, trim(p_teacher), p_time, coalesce(p_reason,''))
  returning id into v_id;
  return v_id;
end $$;

create or replace function leave_delete(p_room text, p_id uuid)
returns void
language sql security definer set search_path = public as $$
  delete from cal_leave where id = p_id and room = p_room;
$$;

grant execute on function
  play_list(text), play_save(text, date, text, text), play_delete(text, uuid),
  leave_list(text), leave_save(text, date, text, time, text), leave_delete(text, uuid)
to anon;

notify pgrst, 'reload schema';

-- ---------- schema-3-assess.sql ----------
-- 수행평가 진행 체크 (Supabase SQL Editor 에서 한 번 실행)

create table if not exists cal_assess (
  id uuid primary key default gen_random_uuid(),
  room text not null,
  subject text not null,
  unit text not null default '',
  title text not null,
  method text not null default '',
  month int not null check (month between 1 and 12),
  created_at timestamptz not null default now()
);
create index if not exists cal_assess_room_idx on cal_assess(room, month);
alter table cal_assess enable row level security;

create table if not exists cal_assess_done (
  assess_id uuid not null references cal_assess(id) on delete cascade,
  room text not null,
  class_name text not null,
  author text not null default '',
  done_at timestamptz not null default now(),
  primary key (assess_id, class_name)
);
alter table cal_assess_done enable row level security;

create table if not exists cal_meta (
  room text primary key,
  classes text not null default ''
);
alter table cal_meta enable row level security;

create or replace function assess_list(p_room text)
returns setof cal_assess
language sql security definer set search_path = public as $$
  select * from cal_assess where room = p_room and length(p_room) >= 4 order by month, subject, created_at;
$$;

create or replace function assess_done_list(p_room text)
returns setof cal_assess_done
language sql security definer set search_path = public as $$
  select * from cal_assess_done where room = p_room and length(p_room) >= 4;
$$;

create or replace function assess_save(p_room text, p_item jsonb)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if length(p_room) < 4 or length(trim(coalesce(p_item->>'title',''))) = 0 then raise exception 'bad input'; end if;
  insert into cal_assess (room, subject, unit, title, method, month)
  values (p_room, p_item->>'subject', coalesce(p_item->>'unit',''), trim(p_item->>'title'),
          coalesce(p_item->>'method',''), (p_item->>'month')::int)
  returning id into v_id;
  return v_id;
end $$;

create or replace function assess_seed(p_room text, p_items jsonb)
returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if length(p_room) < 4 then raise exception 'bad room'; end if;
  if exists (select 1 from cal_assess where room = p_room) then return 0; end if;
  insert into cal_assess (room, subject, unit, title, method, month)
  select p_room, x->>'subject', coalesce(x->>'unit',''), x->>'title', coalesce(x->>'method',''), (x->>'month')::int
  from jsonb_array_elements(p_items) x;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function assess_delete(p_room text, p_id uuid)
returns void
language sql security definer set search_path = public as $$
  delete from cal_assess where id = p_id and room = p_room;
$$;

create or replace function assess_toggle(p_room text, p_id uuid, p_class text, p_done boolean, p_author text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from cal_assess where id = p_id and room = p_room) or length(trim(p_class)) = 0 then
    raise exception 'bad input';
  end if;
  if p_done then
    insert into cal_assess_done (assess_id, room, class_name, author)
    values (p_id, p_room, trim(p_class), coalesce(p_author,'')) on conflict do nothing;
  else
    delete from cal_assess_done where assess_id = p_id and class_name = trim(p_class);
  end if;
end $$;

create or replace function meta_get(p_room text)
returns text
language sql security definer set search_path = public as $$
  select coalesce((select classes from cal_meta where room = p_room), '');
$$;

create or replace function meta_set(p_room text, p_classes text)
returns void
language sql security definer set search_path = public as $$
  insert into cal_meta (room, classes) values (p_room, p_classes)
  on conflict (room) do update set classes = excluded.classes;
$$;

grant execute on function
  assess_list(text), assess_done_list(text), assess_save(text, jsonb), assess_seed(text, jsonb),
  assess_delete(text, uuid), assess_toggle(text, uuid, text, boolean, text), meta_get(text), meta_set(text, text)
to anon;

notify pgrst, 'reload schema';

-- ---------- schema-4-private.sql ----------
-- 수행평가: 자기 반 기록만 내려주기 (Supabase SQL Editor 에서 한 번 실행)

drop function if exists assess_done_list(text);

create or replace function assess_done_list(p_room text, p_class text)
returns setof cal_assess_done
language sql security definer set search_path = public as $$
  select * from cal_assess_done
  where room = p_room and length(p_room) >= 4
    and class_name = trim(coalesce(p_class, '')) and length(trim(coalesce(p_class, ''))) > 0;
$$;

grant execute on function assess_done_list(text, text) to anon;

notify pgrst, 'reload schema';

-- 확인: 아래 줄에 0 이 6개 나오면 성공 (아직 빈 표)
select (select count(*) from cal_events) 일정, (select count(*) from cal_play) 놀이교실, (select count(*) from cal_leave) 조퇴,
       (select count(*) from cal_assess) 수행평가, (select count(*) from cal_assess_done) 완료표시, (select count(*) from cal_meta) 반목록;
