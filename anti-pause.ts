import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

console.info('Ping function starting');

Deno.serve(async (req) => {
  const startTime = Date.now();
  let responseTime = 0;
  let status = 'success';
  let errorMessage: string | null = null;

  try {
    const now = new Date();
    const epochMs = now.getTime();
    
    // Create Supabase client with service role key for database access
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    // Insert ping log into database
    const { error: insertError } = await supabase
      .from('ping_logs')
      .insert({
        timestamp: now.toISOString(),
        epoch_ms: epochMs,
        status: 'success',
        response_time_ms: null, // Will be updated after response
        error_message: null
      });

    if (insertError) {
      console.error('Database insert error:', insertError);
      status = 'db_error';
      errorMessage = insertError.message;
    }

    responseTime = Date.now() - startTime;

    // Update the response time in the database
    if (!insertError) {
      await supabase
        .from('ping_logs')
        .update({ response_time_ms: responseTime })
        .eq('epoch_ms', epochMs);
    }

    const payload = {
      message: 'pong',
      timestamp: now.toISOString(),
      epoch_ms: epochMs,
      response_time_ms: responseTime,
      status: status
    };

    return new Response(JSON.stringify(payload), {
      status: 200,
      headers: {
        'Content-Type': 'application/json',
        'Connection': 'keep-alive'
      }
    });
  } catch (err) {
    responseTime = Date.now() - startTime;
    status = 'error';
    errorMessage = err instanceof Error ? err.message : 'Unknown error';
    
    console.error('Ping handler error', err);

    // Try to log the error to database
    try {
      const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
      const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
      const supabase = createClient(supabaseUrl, supabaseServiceKey);

      await supabase
        .from('ping_logs')
        .insert({
          timestamp: new Date().toISOString(),
          epoch_ms: Date.now(),
          status: 'error',
          response_time_ms: responseTime,
          error_message: errorMessage
        });
    } catch (dbErr) {
      console.error('Failed to log error to database:', dbErr);
    }

    return new Response(JSON.stringify({
      error: 'internal_error',
      message: errorMessage,
      response_time_ms: responseTime
    }), {
      status: 500,
      headers: {
        'Content-Type': 'application/json'
      }
    });
  }
});
