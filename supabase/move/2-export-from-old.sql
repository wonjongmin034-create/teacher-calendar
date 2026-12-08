-- ============================================================
-- [이사 2단계] 옛 프로젝트 teachger-calendar 의 SQL Editor 에서 실행
-- 결과 칸(import_sql)에 '3단계에서 붙여넣을 SQL' 이 통째로 나온다.
-- 그 칸을 눌러 내용을 전부 복사 → dotori-village SQL Editor 에 붙여넣고 실행.
-- (이 쿼리는 읽기만 하고 아무것도 바꾸지 않는다)
-- ============================================================
select format($sql$-- [이사 3단계] dotori-village 에서 실행 — 옮길 개수: 일정 %s, 놀이교실 %s, 조퇴 %s, 수행평가 %s, 완료표시 %s, 반목록 %s
begin;
insert into cal_events      select * from json_populate_recordset(null::cal_events,      %L::json) on conflict do nothing;
insert into cal_play        select * from json_populate_recordset(null::cal_play,        %L::json) on conflict do nothing;
insert into cal_leave       select * from json_populate_recordset(null::cal_leave,       %L::json) on conflict do nothing;
insert into cal_assess      select * from json_populate_recordset(null::cal_assess,      %L::json) on conflict do nothing;
insert into cal_assess_done select * from json_populate_recordset(null::cal_assess_done, %L::json) on conflict do nothing;
insert into cal_meta        select * from json_populate_recordset(null::cal_meta,        %L::json) on conflict do nothing;
commit;
select (select count(*) from cal_events) 일정, (select count(*) from cal_play) 놀이교실, (select count(*) from cal_leave) 조퇴,
       (select count(*) from cal_assess) 수행평가, (select count(*) from cal_assess_done) 완료표시, (select count(*) from cal_meta) 반목록;
$sql$,
  (select count(*) from cal_events), (select count(*) from cal_play), (select count(*) from cal_leave),
  (select count(*) from cal_assess), (select count(*) from cal_assess_done), (select count(*) from cal_meta),
  (select coalesce(json_agg(t), '[]') from cal_events t),
  (select coalesce(json_agg(t), '[]') from cal_play t),
  (select coalesce(json_agg(t), '[]') from cal_leave t),
  (select coalesce(json_agg(t), '[]') from cal_assess t),
  (select coalesce(json_agg(t), '[]') from cal_assess_done t),
  (select coalesce(json_agg(t), '[]') from cal_meta t)
) as import_sql;
