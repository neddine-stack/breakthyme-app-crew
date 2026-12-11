# BreakThyme Crew Flow

A mobile-friendly event crew app backed by Supabase. Admins can manage published job listings, approve crew applications, record attendance and payments, and search persistent job history. Crew accounts can apply for work and see their own completed history.

## Connect the app to Supabase

1. In Supabase, open **SQL Editor**, create a query, paste all of `supabase/schema.sql`, and run it.
2. In **Authentication → URL Configuration**, set the Site URL to `https://neddine-stack.github.io/breakthyme-app/` and add that URL to the redirect allow-list.
3. Enable **Authentication → Sign In / Providers → Email**. For production, email confirmation is recommended.
4. Open **Project Settings → API Keys** and ensure the publishable key in `index.html` matches your project's `sb_publishable_...` key. A publishable key is intended for browser use; never commit a service-role/secret key.
5. Create your account in the app, confirm the email if prompted, then sign in.
6. Promote the account you control to admin. In Supabase **SQL Editor**, run this statement after replacing the email:

   ```sql
   update public.profiles
   set role = 'admin'
   where id = (select id from auth.users where email = 'YOUR_ADMIN_EMAIL');
   ```

   Admin role changes are intentionally not available to users inside the browser app. All new accounts start as crew.
7. Refresh the app. Admins can create jobs, choose required crew and positions, publish/unpublish, edit, duplicate, delete, review applications, and record crew attendance hours and payment amounts/status. Mark jobs **Completed** to retain them in searchable history.

## Data and access

Jobs, applications, attendance, payment records, and profiles persist in Supabase and are loaded again after sign-in. Row Level Security limits crew to published jobs, their own application/history information, and their own attendance/payment records. Only an admin profile can create/manage jobs, review applications, or write attendance/payment records. Deleting a job is permanent and cascades to its dependent records; the app asks for confirmation first.

## Deploy

The project is static HTML and works on GitHub Pages at `https://neddine-stack.github.io/breakthyme-app/`. Commit/push the files to the Pages source branch and confirm the Pages deployment in the repository's **Actions** tab.

## Important

This version stores scheduled event details, approved crew assignments, attendance status/hours, and payment amount/status. It does not process payments or provide legally compliant payroll. Clock-in/out fields are available in the database schema but this UI currently records hours directly by an admin. Use HTTPS and keep the Supabase service-role/secret key private.
