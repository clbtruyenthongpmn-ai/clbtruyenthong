-- MCMS v9: conditional scoped synchronization. Existing v8 data and permissions retained.
begin;
select pg_advisory_xact_lock(3002026);
do $check$ begin
 if to_regprocedure('public.mcms_v8_chat_read(uuid,bigint)') is null or to_regprocedure('public.mcms_read()') is null then
   raise exception 'Cần hoàn tất v8.0 trước';
 end if;
end $check$;
create or replace function public.mcms_v9_sync(
 p_revision bigint, p_role text, p_member text, p_department text, p_unread jsonb, p_force boolean default false
) returns jsonb language plpgsql stable security definer set search_path='' as $v9$
declare r text; v_rev bigint; m text; dep text; unread jsonb;
begin
 r:=public.mcms_current_role();
 if r='guest' then
   return jsonb_build_object('revoked',true);
 end if;
 select member_id::text,department_id::text into m,dep from public.mcms_roles where user_id=auth.uid();
 select revision into strict v_rev from public.mcms_state where id=1;
 if not p_force and p_revision=v_rev and p_role=r and p_member is not distinct from m and p_department is not distinct from dep then
   -- Notice-read changes do not increment the global business revision.
   select coalesce(jsonb_agg(x->>'id'),'[]'::jsonb) into unread
     from public.mcms_state s cross join lateral jsonb_array_elements(s.data->'announcements') x
     where s.id=1 and not exists(select 1 from public.mcms_v4_notice_reads n
       where n.user_id=auth.uid() and n.notice_id=x->>'id' and n.fingerprint=md5(x::text));
   if jsonb_typeof(p_unread)='array' and unread @> p_unread and p_unread @> unread then
     return jsonb_build_object('unchanged',true,'revision',v_rev);
   end if;
 end if;
 -- Delegate all projection and data security to the existing authoritative RPC.
 return public.mcms_read();
end $v9$;
revoke all on function public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean) from public,anon,authenticated;
grant execute on function public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean) to authenticated;
notify pgrst,'reload schema';
commit;
