# Brickyard
Unofficial LEGO fan photo-sharing community.

## Setup
1. Create a dedicated Supabase project in Singapore. Run `supabase/schema.sql` in the SQL editor before creating any accounts.
2. Set the project URL and publishable key in `config.js` (never use a service-role key).
3. In Supabase Auth URL Configuration, set Site URL to the production Vercel domain and add the same domain to allowed redirect URLs. Keep email confirmation enabled.
4. Push to the default branch to redeploy. Register the intended administrator before sharing the site publicly; the first auth account is permanently assigned admin by the database trigger.

Posts and photos are public; sign-in required for publishing, comments and reactions. Admin can delete posts and comments. Mentions are clickable username searches, not notifications. Initial feed is limited to 100 posts and 1,000 related records per table. No automated moderation, recovery UI, or end-to-end tests included yet.
