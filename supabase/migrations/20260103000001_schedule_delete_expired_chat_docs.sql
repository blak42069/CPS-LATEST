create extension if not exists pg_cron with schema extensions;
create extension if not exists pg_net;
do $$
declare
  existing_job_id int;
begin
  select jobid into existing_job_id from cron.job where jobname = 'delete-expired-chat-docs-daily';
  if existing_job_id is not null then
    perform cron.unschedule(existing_job_id);
  end if;
end
$$;
select cron.schedule(
  'delete-expired-chat-docs-daily',
  '0 0 * * *',
  $$
  select
    net.http_post(
      url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url') || '/functions/v1/delete-expired-documents-in-chats',
      headers := jsonb_build_object(
        'Content-Type','application/json',
        'Authorization','Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'service_role_key')
      ),
      body := jsonb_build_object('initiator','cron'),
      timeout_milliseconds := 30000
    ) as request_id;
  $$
);
