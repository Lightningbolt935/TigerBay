-- ==============================================================================
-- 17_statutory_refunds_and_membership_tracking.sql
-- UK Consumer Contracts Regulations 2013 (CCR) statutory cooling-off tracking
-- ==============================================================================

DO $$
BEGIN
    -- Add membership_started_at to track exact subscription purchase timestamp
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name   = 'profiles'
          AND column_name  = 'membership_started_at'
    ) THEN
        ALTER TABLE public.profiles
            ADD COLUMN membership_started_at timestamptz DEFAULT now();
    END IF;

    -- Add phone_number to subscription_cancellations if missing
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name   = 'subscription_cancellations'
          AND column_name  = 'phone_number'
    ) THEN
        ALTER TABLE public.subscription_cancellations
            ADD COLUMN phone_number text;
    END IF;

    -- Add bank details columns to subscription_cancellations if missing
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name   = 'subscription_cancellations'
          AND column_name  = 'account_holder_name'
    ) THEN
        ALTER TABLE public.subscription_cancellations
            ADD COLUMN account_holder_name text,
            ADD COLUMN bank_name text,
            ADD COLUMN sort_code text,
            ADD COLUMN account_number text,
            ADD COLUMN iban text;
    END IF;
END
$$;
