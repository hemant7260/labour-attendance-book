# Labour Attendance Book

A web app for the site admin to record daily labour attendance, overtime, advances,
material costs and food, with an exact monthly account for every worker.

- **App:** `index.html` (one file, no build step). Hosted free on GitHub Pages.
- **Data:** stored in **Supabase** (Postgres). Deleting or changing the app never deletes data.
- **Security:** only the admin login can read or change data (Row Level Security).
- **History:** every edit or delete keeps the old version in the `history` table.

## How the money is calculated

All money is stored as whole **paise** (₹1 = 100 paise), so there are no decimal errors.

| Item | Formula |
|---|---|
| Day wages | days worked (0, ½, 1 … 4) × daily wage |
| Overtime | OT minutes × OT rate per hour ÷ 60 |
| Balance | previous balance + wages + OT + material − advance − salary paid |
| Food / Tea | recorded only, never added or deducted |

Each day keeps the wage and OT rate that applied on that day, so a rate change
never changes old months.

## One-time setup

### 1. Supabase (database)
1. Sign up at supabase.com and click **New project**. Pick the region closest to you (Mumbai).
2. **SQL Editor → New query** → paste all of `supabase/schema.sql` → **Run**.
3. **Authentication → Users → Add user → Create new user**: your admin email and a strong password.
4. **Authentication → Sign In / Providers**: turn **off** "Allow new users to sign up",
   so nobody else can make a login.
5. In the SQL Editor run (with your email):
   ```sql
   insert into public.admins (user_id)
   select id from auth.users where email = 'your-email@example.com'
   on conflict do nothing;
   ```
6. **Project Settings → API**: copy the **Project URL** and the **anon public** key
   into `config.js`. Never use the `service_role` key.

### 2. GitHub Pages (hosting)
1. Push this folder to a GitHub repository.
2. Repository **Settings → Pages → Source: Deploy from a branch → main / (root)** → Save.
3. After a minute the app is live at `https://<your-username>.github.io/<repo-name>/`.
4. On your phone, open that link → browser menu → **Add to Home screen**.

GitHub Pages on a free account needs a **public** repository. That is safe: the code and
the anon key are public by design. Your data stays private in Supabase behind the admin login.

### 3. Move old data (from the claude.ai version)
In the old app: **Backup → Download backup (.json)**. In this app: **Backup → Restore from backup**.

## Backups
- Download a backup from the **Backup** tab every month and keep it on Google Drive.
- Old versions of every changed day are also kept in the Supabase `history` table.
- Note: Supabase pauses free projects after 7 days with no use. Opening the app daily
  keeps it active; if it pauses, click **Restore** in the Supabase dashboard, no data is lost.
