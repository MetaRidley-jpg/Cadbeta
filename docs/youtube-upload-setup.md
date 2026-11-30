# YouTube upload setup (T's one-time steps, checked 2026-11-30)

T: "Links to what I need to do" / "Refine and research".
Goal: GitHub Actions renders a short and uploads it to T's channel. Secrets live only in GitHub, never in chat.

## Steps
1. Channel: https://www.youtube.com/create_channel
2. Cloud project: https://console.cloud.google.com/projectcreate
3. Enable **YouTube Data API v3**: https://console.cloud.google.com/apis/library/youtube.googleapis.com
4. Consent screen (Google Auth Platform): https://console.cloud.google.com/auth/overview — External. Then Audience page -> **Publish app** (In production): https://console.cloud.google.com/auth/audience. In Testing, tokens die after 7 days.
5. OAuth client: https://console.cloud.google.com/auth/clients — type **Web application**.
   - **Authorized JavaScript origins: leave EMPTY.** (An origin may not have a path; the Playground URL there gives "Invalid Origin".)
   - **Authorized redirect URIs:** `https://developers.google.com/oauthplayground` (no trailing `/`).
   - On Create: tap **Download JSON** at once. Some guides say the full secret shows only at creation; Google's own docs disagree. Do not gamble. If lost: open the client -> **Add secret**.
6. OAuth Playground: https://developers.google.com/oauthplayground
   - Gear icon: tick **Use your own OAuth credentials**, paste ID + secret. (Without your own credentials the Playground revokes the token after 24 h.)
   - Same panel: OAuth flow **Server-side**, Access type **Offline**, Force prompt **Consent Screen** (forces a refresh token).
   - Step 1 box: `https://www.googleapis.com/auth/youtube.upload` -> **Authorize APIs**. If the channel is a Brand Account, pick the channel (not the personal profile) on the account chooser. Accept the "unverified app" warning (Advanced -> Go to app).
   - Step 2: **Exchange authorization code for tokens** -> copy the **Refresh token**.
7. GitHub secrets: https://github.com/MetaRidley-jpg/Cadbeta/settings/secrets/actions — `YT_CLIENT_ID`, `YT_CLIENT_SECRET`, `YT_REFRESH_TOKEN`.
8. Audit (lifts the private-only lock): https://support.google.com/youtube/contact/yt_api_form
9. After step 7 works: remove the Playground redirect URI from the client (Google's advice).

## Known limits
- Unaudited projects (created after 28 Jul 2020): API uploads are locked **private**. Until the audit passes, T posts from the YouTube app.
- Max 100 refresh tokens per account per client; a new one silently kills the oldest. Do step 6 once, not again and again.
- A token can still die on a password change or ~6 months unused. The Action must fail loudly.
- Default quota is reported as ~100 uploads/day per project (secondary sources). Not a limit for 4/week.
