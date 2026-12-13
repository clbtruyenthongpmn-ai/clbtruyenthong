-- 1. Inspect existing users and role mappings.
select u.email,r.role,r.member_id,r.department_id from auth.users u left join public.mcms_roles r on r.user_id=u.id order by u.email;
-- 2. Find exact IDs in the existing data (run this section separately).
select m->>'id' as member_id,m->>'code' as code,m->>'name' as name,m->'departments' as department_ids,m->>'status' as status from public.mcms_state s cross join lateral jsonb_array_elements(s.data->'members') m where s.id=1;
select d->>'id' as department_id,d->>'name' as name,d->>'status' as status from public.mcms_state s cross join lateral jsonb_array_elements(s.data->'departments') d where s.id=1;
-- 3. Use the role generator in the application (Admin > Cài đặt > Công cụ SQL).
-- Example (edit values before running; manager must be an active member of active department):
-- insert into public.mcms_roles(user_id,role,member_id,department_id)
-- select id,'manager','MEMBER_ID','DEPARTMENT_ID' from auth.users where lower(email)=lower('EMAIL@example.com')
-- on conflict(user_id) do update set role=excluded.role,member_id=excluded.member_id,department_id=excluded.department_id returning user_id,role,member_id,department_id;
