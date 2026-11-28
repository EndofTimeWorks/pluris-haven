# Pluris Haven website

Static SvelteKit site for Pluris Haven. GitHub Actions builds it and sends the
result to the server, which serves `website/build`.

## Commands

```sh
pnpm install --frozen-lockfile
pnpm check
pnpm build
pnpm preview
```

## SSH deploy

After successful `main` CI or a mobile release, GitHub Actions builds the site
with links to the latest published signed mobile release and sends it over
Tailscale and SSH. The server checks the served version and restores the
previous build if that check fails.

Configure these repository Actions secrets before enabling it:

- `WEBSITE_DEPLOY_HOST`
- `WEBSITE_DEPLOY_USER`
- `WEBSITE_DEPLOY_KEY`
- `WEBSITE_DEPLOY_KNOWN_HOSTS`
- `WEBSITE_DEPLOY_PATH` (required; absolute path to the checkout on the deploy host)
- `TS_OAUTH_CLIENT_ID`
- `TS_AUDIENCE`

The SSH key should be restricted to the deployment account and the known-hosts
value should be generated from the intended host out of band. The host must
already have repository access for `git pull` and a static web server.

If the website update fails after a mobile release, use the **Redeploy latest
website release** workflow with the latest published mobile tag. It checks the
tag and builds the site before replacing the served files.

Point nginx, Caddy, or another static file server at:

```text
$WEBSITE_DEPLOY_PATH/website/build
```

The build uses `@sveltejs/adapter-static` with precompressed `.gz` and `.br`
files. Configure the web server to serve those compressed files when supported.
It also publishes a `_headers` file for static hosts that recognise that
convention. For nginx, Caddy, or another generic server, configure the same
response headers at the server layer; serving `_headers` as a normal file does
not enable them.

## Routes

- `/` project overview
- `/download` Android build and Obtainium notes
- `/obtainium` direct Obtainium configuration
- `/docs` import help
- `/changelog` release notes
- `/support` issues and optional funding links
- `/privacy` privacy and minors safety notes
- `/terms` working terms draft
- `/account-deletion` account deletion information
- `/app` browser app availability
- `/distribution` automatic forwarding to downloads, kept for existing links

## Before enabling hosted accounts

Do not open public signups until the privacy, terms, age/consent, deletion,
export, abuse, and sync-retention rules are written and linked from the app.
