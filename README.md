# DBS Quest

Interactive training game for dried blood spot (DBS) collection in newborn screening.
A single-page site (`index.html`) hosted on **Vercel**, with accounts and progress stored in **Supabase**.

## Files
| File | What it is |
|---|---|
| `index.html` | The whole game (no build step needed) |
| `vercel.json` | Vercel settings (security headers, clean URLs) |
| `supabase/schema.sql` | Database tables, sign-up trigger and security rules — run once |

## One-time setup

### 1. Supabase
1. Create a project at supabase.com (region: Singapore `ap-southeast-1`).
2. **SQL Editor → New query** → paste all of `supabase/schema.sql` → **Run**.
3. **Authentication → Sign In / Providers → Email**: keep *Email* enabled. For a pilot you may turn **off** "Confirm email".
4. **Project Settings → API**: copy the **Project URL** and the **publishable / anon key**.
   (Never use the `service_role` / secret key in the site.)

### 2. Connect the game to Supabase
Open `index.html`, find this line near the top and paste in your two values:
```js
window.DBS_CONFIG = { supabaseUrl: '', supabaseAnonKey: '' };
```
The publishable key is designed to be public; the database security rules in `schema.sql` protect the data.

### 3. GitHub → Vercel
1. Create a new GitHub repository (e.g. `dbs-quest`) and upload these files (**Add file → Upload files**).
2. In Vercel: **Add New… → Project → Import** the repository. Framework preset: **Other**. No build command. **Deploy**.
3. Every later change pushed to GitHub redeploys automatically.

### 4. Tell Supabase where the site lives
**Authentication → URL Configuration**: set **Site URL** to your Vercel address (e.g. `https://dbs-quest.vercel.app`) and add it under **Redirect URLs**. This makes password-reset links come back to the game.

### 5. Make yourself an admin
Register in the game with your email, then in Supabase **SQL Editor** run:
```sql
update public.profiles set is_admin = true where email = 'you@example.com';
```
Sign out and back in — an **Admin** button appears. Admins see every trainee, all results, and can upload the partner logo for everyone.

## Notes
- Leaving `DBS_CONFIG` empty runs the game fully offline with accounts saved in that browser only (handy for demos).
- Supabase's built-in email sender allows only a few emails per hour — fine for a pilot. For wider rollout, add your own SMTP under **Authentication → Emails → SMTP settings**.
