-- ============================================================
-- 18_bridge_user_notifications_push.sql
-- Matches live schema:
--   user_push_tokens(user_id, fcm_token, device_os, updated_at)
--   outbound_notifications(id, customer_id, title, message, created_at)
--   user_notifications(id, user_id, campaign_id, title, body, is_read, created_at, type)
-- ============================================================

-- 1. Ensure RLS + policies on `user_push_tokens` use `user_id`
alter table public.user_push_tokens enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'user_push_tokens'
      and policyname = 'Users can view own push tokens'
  ) then
    create policy "Users can view own push tokens"
      on public.user_push_tokens for select
      using (auth.uid() = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'user_push_tokens'
      and policyname = 'Users can insert own push tokens'
  ) then
    create policy "Users can insert own push tokens"
      on public.user_push_tokens for insert
      with check (auth.uid() = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'user_push_tokens'
      and policyname = 'Users can update own push tokens'
  ) then
    create policy "Users can update own push tokens"
      on public.user_push_tokens for update
      using (auth.uid() = user_id)
      with check (auth.uid() = user_id);
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'user_push_tokens'
      and policyname = 'Users can delete own push tokens'
  ) then
    create policy "Users can delete own push tokens"
      on public.user_push_tokens for delete
      using (auth.uid() = user_id);
  end if;
end $$;

-- 2. Allow users to delete their own notifications from the in-app inbox
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'user_notifications'
      and policyname = 'Users can delete own notifications'
  ) then
    create policy "Users can delete own notifications"
      on public.user_notifications for delete
      using (auth.uid() = user_id);
  end if;
end $$;

-- 3. Remove the extra user_notifications -> outbound_notifications bridge
--    because the Admin Portal / dispatch-notification already inserts
--    resolved rows directly into `outbound_notifications`.
drop trigger if exists on_user_notification_queue_push on public.user_notifications;
drop function if exists public.notify_push_on_user_notification();

-- 4. Dispatch `outbound_notifications` rows directly via pg_net (`net.http_post`)
--    to `send-push-notification`.
create extension if not exists pg_net with schema extensions;

create or replace function public.dispatch_outbound_push_via_pg_net()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, net
as $$
begin
  perform net.http_post(
    url := 'https://xxnqlktcbwqhoyezlokv.supabase.co/functions/v1/send-push-notification',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inh4bnFsa3RjYndxaG95ZXpsb2t2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODE5MTQ5MzYsImV4cCI6MjA5NzQ5MDkzNn0.5BsuhfWfEy-iZSNiJPGKk_QC3eHScWfSe2yhdcMSqMA'
    ),
    body := jsonb_build_object(
      'type', 'INSERT',
      'table', 'outbound_notifications',
      'schema', 'public',
      'record', to_jsonb(new),
      'old_record', null
    )
  );

  return new;
end;
$$;

drop trigger if exists on_outbound_notification_dispatch_push on public.outbound_notifications;
create trigger on_outbound_notification_dispatch_push
  after insert on public.outbound_notifications
  for each row
  execute procedure public.dispatch_outbound_push_via_pg_net();
