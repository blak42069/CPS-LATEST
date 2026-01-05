DO $$
BEGIN
  BEGIN
    ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;

  BEGIN
    CREATE POLICY conversations_select_for_participants
      ON public.conversations
      FOR SELECT
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.users u
          WHERE u.auth_id = auth.uid()
            AND (conversations.user1_id = u.id OR conversations.user2_id = u.id)
        )
      );
  EXCEPTION WHEN duplicate_object THEN
    NULL;
  END;

  BEGIN
    CREATE POLICY conversations_insert_for_participants
      ON public.conversations
      FOR INSERT
      TO authenticated
      WITH CHECK (
        EXISTS (
          SELECT 1
          FROM public.users u
          WHERE u.auth_id = auth.uid()
            AND (NEW.user1_id = u.id OR NEW.user2_id = u.id)
        )
      );
  EXCEPTION WHEN duplicate_object THEN
    NULL;
  END;

  BEGIN
    CREATE POLICY conversations_update_for_participants
      ON public.conversations
      FOR UPDATE
      TO authenticated
      USING (
        EXISTS (
          SELECT 1
          FROM public.users u
          WHERE u.auth_id = auth.uid()
            AND (conversations.user1_id = u.id OR conversations.user2_id = u.id)
        )
      )
      WITH CHECK (
        EXISTS (
          SELECT 1
          FROM public.users u
          WHERE u.auth_id = auth.uid()
            AND (NEW.user1_id = u.id OR NEW.user2_id = u.id)
        )
      );
  EXCEPTION WHEN duplicate_object THEN
    NULL;
  END;
END
$$;
