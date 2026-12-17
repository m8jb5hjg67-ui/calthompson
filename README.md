# TABLE & TERRAIN

An independent culinary and culture publication. The public site is a static HTML application; Supabase provides authentication, the editorial database, reader interactions, and the optional Pantry AI endpoint.

## Deploying the website

1. Open this repository's **Settings → Pages**.
2. Under **Build and deployment → Source**, select **GitHub Actions**.
3. Push changes to `main`. The workflow at `.github/workflows/pages.yml` copies the root `index.html` into a Pages artifact and publishes it.
4. Check the **Actions** tab for the deployment result. The expected project-site address is `https://m8jb5hjg67-ui.github.io/calthompson/`.

The public site is a single-page app and uses hash routes, for example `#recipes` and `#story=your-entry-id`, so navigation and refreshes stay under the repository subpath.

## Supabase

Project URL: `https://feypygknzoihgggnmipi.supabase.co`

The browser uses the project's publishable key. Never put a Supabase secret/service-role key or an OpenAI API key in `index.html`, the repository, or any other public file.

The database schema, grants, and row-level security policies are documented in `supabase/setup.sql`. It includes:
- Private owner-only editorial publishing.
- Public Community submissions and article comments.
- Private Dispatch newsletter subscribers and unsubscribe processing.
- The Test Kitchen poll and Reader Dish Log.

## Pantry AI assistant

The Pantry feature performs its recipe matching in the browser using published structured recipes. It can optionally request a short editorial note from the Supabase Edge Function at:

`/functions/v1/pantry-assistant`

The function source is in `supabase/functions/pantry-assistant/index.ts` and is deployed to Supabase. The function keeps the OpenAI key server-side.

To enable AI-generated notes:
1. Open the Supabase project dashboard.
2. Go to **Edge Functions → Secrets**.
3. Add a secret named `OPENAI_API_KEY` with the OpenAI API key.
4. Save the secret. The function reads it at runtime; it does not need the key in the GitHub repository or browser code.

Until that secret exists, the local ingredient matcher still works and the AI note area explains that the optional service is not configured.

## Editing content

Sign in to the Publication Studio at the bottom of the website using the authorized Supabase owner account. Create recipes with structured ingredients, time, difficulty, pantry staples, substitutions, and recommended sides. Only published entries appear to public readers.

## Newsletter

The Dispatch form stores explicit opt-ins in Supabase. The owner can view, remove, and back up the subscriber list as a CSV in Studio. The repository currently stores subscribers; automated newsletter delivery is not configured yet. Do not describe the form as a delivered mailing-list service until an email provider and sending workflow are connected.

## Privacy and operational notes

- Supabase RLS limits subscriber email visibility to the owner.
- The Pantry AI function sends only the ingredients and compact recipe matches needed for the request to OpenAI. Do not submit personal or sensitive information as pantry ingredients.
- Browser-local voter IDs and database uniqueness constraints reduce repeat poll/dish logs per browser. They are not an identity-verification mechanism.
- Keep real API secrets in Supabase Edge Function Secrets, never in GitHub.
