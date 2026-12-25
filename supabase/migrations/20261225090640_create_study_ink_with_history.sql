-- Applied remotely as migration 20261225090640.
create table public.study_ink (
 user_id uuid not null references auth.users(id) on delete cascade,
 lesson_id text not null check (length(lesson_id) between 1 and 100),
 strokes jsonb not null check (jsonb_typeof(strokes)='array'),
 revision bigint not null default 1 check (revision > 0),
 updated_at timestamptz not null default now(),
 primary key(user_id,lesson_id)
);
create table public.study_ink_history (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 lesson_id text not null,
 strokes jsonb not null check (jsonb_typeof(strokes)='array'),
 revision bigint not null check (revision > 0),
 created_at timestamptz not null default now(),
 unique(user_id,lesson_id,revision)
);
alter table public.study_ink enable row level security;
alter table public.study_ink_history enable row level security;
revoke all on public.study_ink,public.study_ink_history from public,anon,authenticated;
grant select,insert,update on public.study_ink to authenticated;
grant select,insert on public.study_ink_history to authenticated;
create policy ink_read on public.study_ink for select to authenticated using ((select auth.uid())=user_id);
create policy ink_insert on public.study_ink for insert to authenticated with check ((select auth.uid())=user_id);
create policy ink_update on public.study_ink for update to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
create policy history_read on public.study_ink_history for select to authenticated using ((select auth.uid())=user_id);
create policy history_insert on public.study_ink_history for insert to authenticated with check ((select auth.uid())=user_id);
create function public.study_ink_snapshot() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if tg_op='UPDATE' then
  if new.user_id<>old.user_id or new.lesson_id<>old.lesson_id or new.revision<>old.revision+1 then raise exception 'Invalid ink revision'; end if;
 else
  if new.revision<>1 then raise exception 'Invalid initial revision'; end if;
 end if;
 new.updated_at=now();
 insert into public.study_ink_history(user_id,lesson_id,strokes,revision) values(new.user_id,new.lesson_id,new.strokes,new.revision);
 return new;
end $$;
revoke execute on function public.study_ink_snapshot() from public,anon;
grant execute on function public.study_ink_snapshot() to authenticated;
create trigger ink_snapshot before insert or update on public.study_ink for each row execute function public.study_ink_snapshot();
