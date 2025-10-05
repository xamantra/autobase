# AutoBase - Supabase Anti-Pause

Simple anti-pause solution for Supabase projects. Free supabase projects gets paused automatically when there's no activity for 7 days.

## Setup

### 1. Create Edge Function
1. Go to your Supabase dashboard → Edge Functions
2. Create a new function (name it whatever you prefer)
3. Copy and paste the contents of `anti-pause.ts`
4. Deploy the function
5. **After deployment, disable authentication requirement** in the function settings
6. Copy the function URL (e.g., `https://your-project.supabase.co/functions/v1/your-function-name`)

### 2. Run SQL Script
1. Go to your Supabase dashboard → SQL Editor
2. Copy the contents of `anti-pause.sql`
3. **Replace the URL** in line 51 with your actual edge function URL:
   ```sql
   url := 'https://your-project.supabase.co/functions/v1/your-function-name';
   ```
4. Run the SQL script

That's it! Your supabase project will now ping itself every 5 minutes to prevent pausing.
