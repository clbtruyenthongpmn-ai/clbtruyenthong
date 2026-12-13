-- Only inspect, does not modify existing records. Save results before upgrade.
select id,revision,updated_at,jsonb_array_length(data->'members') as members,jsonb_array_length(data->'equipment') as equipment,jsonb_array_length(data->'finance') as finance from public.mcms_state where id=1;
select r.role,count(*) from public.mcms_roles r group by r.role;
-- If any rows appear, reconcile real outstanding equipment before migration/next write.
select e->>'name' as equipment, (e->>'quantity')::numeric as total, sum((l->>'quantity')::numeric) as outstanding
from public.mcms_state s cross join lateral jsonb_array_elements(s.data->'equipment') e cross join lateral jsonb_array_elements(s.data->'loans') l
where s.id=1 and l->>'equipment'=e->>'id' and l->>'status'='Đang mượn'
group by e having sum((l->>'quantity')::numeric)>(e->>'quantity')::numeric;
