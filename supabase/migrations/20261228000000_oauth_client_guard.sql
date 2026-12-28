-- AI connectors (the mcp function) hold tokens with the user's full rights. Deleting the
-- account stays with the app: only tokens issued to an OAuth client carry client_id.
-- delete_user_account_complete() calls this too, so its storage cleanup rolls back with it.

CREATE OR REPLACE FUNCTION "public"."delete_user_account"() RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
DECLARE
  v_user_id UUID;
  v_delete_count INT;
BEGIN
  -- Get current user ID from auth context
  v_user_id := auth.uid();
  
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  IF auth.jwt() ->> 'client_id' IS NOT NULL THEN
    RAISE EXCEPTION 'Connected apps cannot delete the account';
  END IF;

  -- Log the deletion attempt
  RAISE NOTICE 'Starting account deletion for user: %', v_user_id;

  -- 1. Delete all transactions
  DELETE FROM public.transactions WHERE user_id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % transactions', v_delete_count;

  -- 2. Delete all transfers
  DELETE FROM public.transfers WHERE user_id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % transfers', v_delete_count;

  -- 3. Delete all categories
  DELETE FROM public.categories WHERE user_id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % categories', v_delete_count;

  -- 4. Delete all wallets
  DELETE FROM public.wallets WHERE user_id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % wallets', v_delete_count;

  -- 5. Delete bot_links if table exists
  DELETE FROM public.bot_links WHERE user_id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % bot links', v_delete_count;

  -- 6. Delete from public.users table
  DELETE FROM public.users WHERE id = v_user_id;
  GET DIAGNOSTICS v_delete_count = ROW_COUNT;
  RAISE NOTICE 'Deleted % user record', v_delete_count;

  -- 7. Delete user from auth.users table (requires SECURITY DEFINER)
  DELETE FROM auth.users WHERE id = v_user_id;
  
  RAISE NOTICE 'Successfully deleted user account: %', v_user_id;
  
EXCEPTION
  WHEN OTHERS THEN
    RAISE EXCEPTION 'Error deleting user account: %', SQLERRM;
END;
$$;
