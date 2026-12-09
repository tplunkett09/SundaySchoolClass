# Sunday School Notes

A small website where your class can post what stood out to them, questions for Sunday, cross-references and prayer requests for each week's chapter. It also has a live group chat with photos, reactions and a **⭐ Save to Sunday** button. A **Sunday** tab collects everything into a discussion list you can show on a TV.

It runs for free: **GitHub Pages** hosts the site and **Supabase** stores the posts. A GroupMe bot can optionally notify your existing GroupMe group whenever something new is posted.

**Try it first:** open `index.html` in a browser before changing anything. It runs in demo mode. Use the class passcode `demo` and the leader code `leader`. In demo mode, posts are saved only in that browser.

---

## What's in this folder

| File | What it is |
|---|---|
| `index.html` | The whole website. Change the 3 settings lines near the top of the `<script>` section. |
| `schema.sql` | Database setup. Run it once in Supabase. |
| `manifest.webmanifest`, `icons/` | Let people add the site to their phone's home screen like an app. |

---

## Setup (about 30 minutes)

### 1. Create the Supabase project
1. Go to **supabase.com**, sign up (free), and create a **New project**. Pick any name and database password, and the region closest to you.
2. When it finishes, go to **Authentication → Sign In / Providers** (or **Authentication → Settings** on older dashboards) and turn on **Allow anonymous sign-ins**.
   This lets people join with just their name and the class passcode, with no email or password.

### 2. Create the database
1. Open `schema.sql` and change the two passcodes in **STEP 1**:
   - `CHANGE-ME-class-passcode`: what everyone in the class types to join
   - `CHANGE-ME-leader-code`: only for teachers/leaders, who can add chapters, delete any post, and check off questions
2. In Supabase, open **SQL Editor → New query**, paste the whole file, and click **Run**. You should see "Success. No rows returned."

### 3. Connect the website to Supabase
1. In Supabase, open **Project Settings → API** (on some dashboards, **Data API** and **API Keys**).
2. Copy the **Project URL** and the **anon / public** key.
3. In `index.html`, near the top of the `<script>` section, fill in:
   ```js
   const CONFIG = {
     CLASS_NAME: "Grace Fellowship Adult Class",
     SUPABASE_URL: "https://abcdefgh.supabase.co",
     SUPABASE_ANON_KEY: "eyJhbGciOi...",
   };
   ```
   The anon key is designed to be public, so it's safe to put in a public GitHub repo. The database security rules and passcode are what protect your data. **Never** use the `service_role` key here.

### 4. Put it on GitHub Pages
1. On **github.com**, create a **New repository**, for example `sunday-school`. On a free account, Pages requires the repo to be **Public**.
2. Click **Add file → Upload files** and drag in everything from this folder, including the `icons` folder. Click **Commit changes**.
3. Go to **Settings → Pages**. Under *Build and deployment*, choose **Deploy from a branch**, branch **main**, folder **/ (root)**, then **Save**.
4. After a minute or two, the site will be at `https://YOUR-USERNAME.github.io/sunday-school/`.

### 5. Join as the leader and add the first chapter
Open the site, enter your name and the class passcode, expand **"I'm a class leader"**, and enter the leader code. Then tap **+ New chapter**, for example *James 1*, with this Sunday's date.

Share the link and the class passcode with your class. That's it!

---

## Connect GroupMe (optional, recommended)

This makes your GroupMe group get a message like:

> ❓ New question for Sunday (James 1) from Linda R.:
> What does "count it all joy" look like in a hard season?
> https://you.github.io/sunday-school/

1. Go to **dev.groupme.com** and sign in with your GroupMe account.
2. Click **Bots → Create Bot**. Choose your class group, give it a name (e.g. "Class Notes") and optionally an avatar. Leave *Callback URL* blank. Submit.
3. Copy the **Bot ID**.
4. In Supabase **SQL Editor**, run (with your values):
   ```sql
   update public.settings
   set groupme_bot_id = 'PASTE-BOT-ID-HERE',
       site_url       = 'https://YOUR-USERNAME.github.io/sunday-school/';
   ```

**Choose what gets sent to GroupMe:**
```sql
-- Only questions and prayer requests:
update public.settings set notify_sections = array['question','prayer'];

-- Also send website chat messages to GroupMe (off by default):
update public.settings set notify_chat = true;

-- Turn GroupMe off:
update public.settings set groupme_bot_id = null;
```

---

## Everyday use

- **Members** post on the **Study** tab under the four headings. They can react 👍 ❤️ 🙏 🙌 and delete their own posts.
- **Chat** works like a group text, with replies, photos and reactions. **⭐ Save to Sunday** copies a chat message into this week's questions.
- **Sunday tab:** questions are sorted by most reactions. The leader can check them off as discussed. **📺 Present on a TV** shows a large, distraction-free view (press Esc to exit).
- **Leaders** add each week's chapter with **+ New chapter**. The site automatically opens to the upcoming Sunday's chapter.

**Add it to your phone's home screen:**
- **iPhone:** open the site in Safari → Share button → **Add to Home Screen**
- **Android:** open it in Chrome → ⋮ menu → **Add to Home screen** / **Install app**

---

## Handy admin commands (Supabase SQL Editor)

```sql
-- Change the class passcode (people already joined stay joined)
update public.settings set class_passcode = 'new-passcode';

-- See who has joined
select display_name, is_leader, joined_at from public.members order by joined_at;

-- Make someone a leader
update public.members set is_leader = true where display_name = 'Tom B.';

-- Remove someone
delete from public.members where display_name = 'Someone';
```

---

## Good to know

- **Privacy:** Only people with the class passcode can read or post. Anyone who has the passcode can join, so share it only with the class. You can change it anytime. Chat photos are stored at hard-to-guess but public web addresses, so avoid posting anything truly private as a photo. Prayer requests are sent to GroupMe if that's turned on (see above to turn that off).
- **Switching phones or clearing the browser:** people just join again with their name and the passcode.
- **Free tier:** Supabase may pause free projects that go unused for a while. A class that posts weekly normally keeps it active. If it ever pauses, click **Restore** in the Supabase dashboard.
- **Making changes:** edit `index.html` on GitHub (pencil icon) and commit. The site updates within a minute or two.
