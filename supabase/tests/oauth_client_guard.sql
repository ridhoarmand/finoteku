-- Checks that tokens issued to OAuth clients (AI connectors) cannot delete the account.
-- Run against a dev/local DB as postgres: psql -v ON_ERROR_STOP=1 -f oauth_client_guard.sql
-- Everything is rolled back.
BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('cccccccc-0000-0000-0000-000000000001', 'oauth-guard@example.com') ON CONFLICT DO NOTHING;
INSERT INTO public.users (id, email) VALUES
  ('cccccccc-0000-0000-0000-000000000001', 'oauth-guard@example.com') ON CONFLICT DO NOTHING;
INSERT INTO public.wallets (user_id, name, balance, currency) VALUES
  ('cccccccc-0000-0000-0000-000000000001', 'Guard', 0, 'IDR');

SET LOCAL ROLE authenticated;

-- token held by an AI connector
SET LOCAL request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000001","role":"authenticated","client_id":"9a8b7c6d-5e4f-3a2b-1c0d-9e8f7a6b5c4d"}';
DO $$
DECLARE
  fn text;
  refused boolean;
BEGIN
  FOREACH fn IN ARRAY ARRAY['delete_user_account', 'delete_user_account_complete'] LOOP
    refused := false;
    BEGIN
      EXECUTE format('SELECT public.%I()', fn);
    EXCEPTION WHEN OTHERS THEN
      refused := SQLERRM LIKE '%Connected apps cannot delete the account';
    END;
    IF NOT refused THEN RAISE EXCEPTION '% accepted an OAuth client token', fn; END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM public.wallets WHERE name = 'Guard') THEN RAISE EXCEPTION 'data was deleted'; END IF;
  RAISE NOTICE 'ok: OAuth client refused';
END $$;

-- token of the app itself
SET LOCAL request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000001","role":"authenticated"}';
DO $$
BEGIN
  PERFORM public.delete_user_account_complete();
  IF EXISTS (SELECT 1 FROM public.users) THEN RAISE EXCEPTION 'the app can no longer delete the account'; END IF;
  RAISE NOTICE 'ok: app still deletes';
END $$;

ROLLBACK;
