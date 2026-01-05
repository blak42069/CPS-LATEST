-- Ensure Realtime replication is enabled for chat-related tables
alter publication supabase_realtime add table if not exists public.users;
alter publication supabase_realtime add table if not exists public.profiles;
alter publication supabase_realtime add table if not exists public.conversations;
alter publication supabase_realtime add table if not exists public.messages;
alter publication supabase_realtime add table if not exists public.notifications;

-- Provide previous row data for updates/deletes where useful
alter table public.messages replica identity full;
alter table public.users replica identity full;
alter table public.conversations replica identity full;
alter table public.notifications replica identity full;
