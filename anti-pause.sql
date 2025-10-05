-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS http;

-- Create ping_logs table for anti-pause functionality
CREATE TABLE IF NOT EXISTS ping_logs (
  id BIGSERIAL PRIMARY KEY,
  timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  epoch_ms BIGINT NOT NULL,
  status TEXT NOT NULL DEFAULT 'success',
  response_time_ms INTEGER,
  error_message TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Enable RLS
ALTER TABLE ping_logs ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if they exist
DROP POLICY IF EXISTS "Service role can manage ping_logs" ON ping_logs;
DROP POLICY IF EXISTS "No access for other roles" ON ping_logs;

-- Create policy to allow service role full access
CREATE POLICY "Service role can manage ping_logs" ON ping_logs
  FOR ALL USING (auth.role() = 'service_role');

-- Create policy to deny all other access
CREATE POLICY "No access for other roles" ON ping_logs
  FOR ALL USING (false);

-- Create index for performance
CREATE INDEX IF NOT EXISTS idx_ping_logs_timestamp ON ping_logs(timestamp DESC);

-- Create a function to call the anti-pause edge function
CREATE OR REPLACE FUNCTION call_anti_pause()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    response_text text;
    response_status integer;
    error_message text;
    url text;
BEGIN
    -- Log the start of the ping
    RAISE NOTICE 'Starting anti-pause ping at %', NOW();
    
    BEGIN
        -- replace with your actual project URL
        url := 'TODO_YOUR_EDGE_FUNCTION_URL_HERE';
        
        -- Call the anti-pause edge function using http extension
        -- Note: This requires the http extension to be enabled
        SELECT status, content INTO response_status, response_text
        FROM http((
            'POST',
            url,
            ARRAY[http_header('Content-Type', 'application/json')],
            'application/json',
            '{}'
        ));
        
        -- Check if the request was successful
        IF response_status = 200 THEN
            RAISE NOTICE 'Anti-pause ping completed successfully at %', NOW();
            RAISE NOTICE 'Response: %', response_text;
        ELSE
            RAISE WARNING 'Anti-pause ping failed with status % at %', response_status, NOW();
            RAISE WARNING 'Response: %', response_text;
        END IF;
        
    EXCEPTION WHEN OTHERS THEN
        -- Log any errors that occur during the ping
        GET STACKED DIAGNOSTICS error_message = MESSAGE_TEXT;
        RAISE WARNING 'Anti-pause ping error at %: %', NOW(), error_message;
    END;
END;
$$;

-- Drop existing cron job if it exists (ignore error if job doesn't exist)
DO $$
BEGIN
    PERFORM cron.unschedule('anti-pause-ping');
EXCEPTION WHEN OTHERS THEN
    -- Job doesn't exist, which is fine for first run
    NULL;
END $$;

-- Create cron job to call the edge function every 5 minutes
SELECT cron.schedule(
  'anti-pause-ping',
  '*/5 * * * *', -- Every 5 minutes
  'SELECT call_anti_pause();'
);

-- Drop existing cleanup cron job if it exists (ignore error if job doesn't exist)
DO $$
BEGIN
    PERFORM cron.unschedule('anti-pause-cleanup');
EXCEPTION WHEN OTHERS THEN
    -- Job doesn't exist, which is fine for first run
    NULL;
END $$;

-- Create a function to clean up ping logs
CREATE OR REPLACE FUNCTION cleanup_ping_logs()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    deleted_count integer;
BEGIN
    -- Clear all ping logs
    DELETE FROM ping_logs;
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Log the cleanup
    RAISE NOTICE 'Cleaned up % ping log entries at %', deleted_count, NOW();
END;
$$;

-- Create cron job to clean up old ping logs every hour
SELECT cron.schedule(
  'anti-pause-cleanup',
  '0 * * * *', -- Every hour at minute 0
  'SELECT cleanup_ping_logs();'
);

-- Add comments for documentation
COMMENT ON FUNCTION call_anti_pause() IS 'Calls the anti-pause edge function to prevent database pausing';

-- Grant necessary permissions
GRANT EXECUTE ON FUNCTION call_anti_pause() TO authenticated;