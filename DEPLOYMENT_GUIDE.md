# Production Deployment Guide: 180° ProjectOS

This guide covers everything you need to migrate your application to your own production Vercel and Supabase accounts.

## 1. Database Setup (Supabase)

1. Go to [Supabase](https://supabase.com) and create a new project.
2. Navigate to the **SQL Editor** in the left sidebar of your Supabase dashboard.
3. Open the `supabase_setup.sql` file included in this repository.
4. Copy the entire contents of `supabase_setup.sql` and paste it into the Supabase SQL Editor.
5. Click **Run**. This will create all the necessary tables, views, triggers, and Row Level Security (RLS) policies.
6. Enable **Email Authentication**:
   - Go to **Authentication > Providers > Email**.
   - Ensure Email authentication is enabled.
   - Disable "Confirm email" if you want users to log in immediately without verifying their email address.

## 2. Environment Variables & Connection Strings

Your React application is already designed to securely read Supabase credentials from environment variables. 

To connect the application to your new database, you need two values from your Supabase Dashboard (**Project Settings > API**):
- **Project URL**
- **Project API Keys (anon / public)**

## 3. Application Deployment (Vercel)

1. Create a GitHub/GitLab repository and push this extracted source code to it.
2. Log in to [Vercel](https://vercel.com) and click **Add New... > Project**.
3. Import your Git repository.
4. In the **Configure Project** step, Vercel will automatically detect that it's a Vite (React) project.
5. Expand the **Environment Variables** section and add the following two variables:
   - `VITE_SUPABASE_URL`: (Paste your Supabase Project URL)
   - `VITE_SUPABASE_ANON_KEY`: (Paste your Supabase anon/public key)
6. Click **Deploy**. Vercel will build your application and provide a production URL.
   *(Note: The project already includes `vercel.json` with aggressive caching configurations and SPA routing rules).*

## 4. Export Configuration & Data Backups

Your data is hosted securely on Supabase (PostgreSQL), which handles production backups natively:

- **Automated Daily Backups:** Supabase automatically backs up your database every day. Point-in-Time Recovery (PITR) is available on the Pro plan and above.
- **Manual Backups:** 
  - You can manually trigger a backup from **Database > Backups** in the Supabase Dashboard.
- **Data Export:** 
  - To export CSVs, go to the **Table Editor**, select any table, and click "Export to CSV".
  - For full database SQL dumps, you can use the Supabase CLI:
    `supabase db dump -f db_backup.sql`
- **Asset Export:** Any uploaded documents and images are stored in Supabase Storage. You can manage or download these via the **Storage** dashboard.

## 5. Security Notes
- Row Level Security (RLS) is strictly enabled across all tables.
- The `anon` key is perfectly safe to expose to the frontend. It is restricted by the RLS policies you installed via `supabase_setup.sql`. Users can only read/write data associated with their `company_id`.