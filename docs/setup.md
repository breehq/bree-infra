# Setting up Bree from scratch

This runbook takes a fresh machine to a working Bree: the appliance installed,
its GitHub App created, you signed in as its admin, an organization with a
connected repository, an environment built, and model access for tasks. It
uses the one-node appliance ([ADR 0029](https://github.com/breehq/bree/blob/main/docs/decisions/0029-installs.md));
the steps after installing are the same on any install.

Set aside about 30 minutes. You'll need a browser for a few steps: GitHub
creates the app and asks you to authorize it, and Bree asks you to approve
the CLI's sign-in.

## What you need

- **A Linux machine** with Docker and cgroup v2. Start at 16 vCPU and 64 GB
  of memory; each running agent takes one sandbox worker.
- **Tools on it:** kubectl, git, jq, curl, openssl and
  [yq](https://github.com/mikefarah/yq). The appliance fetches k3d, Helm and
  Agent Substrate's tools itself, at pinned versions with checksums.
- **A URL for Bree,** served over HTTPS by a reverse proxy you run, to
  `http://127.0.0.1:8480` on the machine, keeping the `Host` header. People's
  browsers and the CLI use it, and GitHub sends people back to it after they
  sign in.
- **A public URL for webhooks** (optional, but without it Bree doesn't hear
  pushes, pull requests or comments). It must be reachable from the internet,
  and proxied to the same port. It can be the same URL as Bree's.

  No reverse proxy or domain at hand? A tunnel gives you both URLs without
  opening a port: see [Public URLs with a tunnel](#public-urls-with-a-tunnel).
- **A GitHub account that may create apps** where the app should live: your
  own account, or an organization where you're an owner.
- **The `bree` CLI** on your own computer (macOS or Linux; Windows archives
  are on its [releases](https://github.com/breehq/bree-cli/releases)):

  ```bash
  curl -fsSL https://raw.githubusercontent.com/breehq/bree-cli/main/install.sh | sh
  ```

## 1. Install the appliance

On the machine, from a checkout of [bree-infra](https://github.com/breehq/bree-infra):

```bash
BREE_IMAGES=release \
BREE_PUBLIC_URL=https://bree.example.com \
BREE_WEBHOOK_URL=https://hooks.bree.example.com \
  appliance/appliance up
```

- `BREE_IMAGES=release` installs the images `release.yaml` pins. Without it,
  the appliance builds Bree from source checkouts beside bree-infra (the home
  repo's `bin/bootstrap` clones them).
- **The webhook URL:** the GitHub App is created with it in step 3. A URL on a
  private address (localhost, a private network, `.local` or `.internal`)
  creates the app without a webhook; once the install has a public one, set
  `BREE_WEBHOOK_URL`, run `appliance up` again, and add it with
  `bree git app webhook` (see [When something goes wrong](#when-something-goes-wrong)).
- **Sandbox workers:** each runs one agent at a time, so their number is how
  many agents work at once (suspended agents hold none). The appliance runs as
  many as the machine holds after Bree's own services, about 8 on 16 vCPU and
  64 GB; `BREE_WORKERS` sets it. When all are busy, the next message waits for
  one to free up, and the core logs how long (`wait_reason:no_room`).
- It ends with `readyz: 200`. `appliance/appliance status` shows the same
  later.

Check that your URL reaches it: `https://bree.example.com/signin` should say
"This install has no way to sign in yet".

## 2. Get the setup code

```bash
appliance/appliance setup-code
```

It prints a one-time code like `BCDF-GHJK-LMNP`. It works for 24 hours, and
is used up when you finish signing up. Running the command again issues a new
code and retires the old one.

The code makes whoever signs up with it the install's admin, so treat it like
a password.

## 3. Sign up, and create the GitHub App

On your computer:

```bash
bree auth signup --server https://bree.example.com --setup-code BCDF-GHJK-LMNP
```

It opens your browser (`--no-browser` prints the link instead). Then:

1. **Sign-in page:** it says "This install signs people in with its own
   GitHub App". If the app should belong to a GitHub organization, type its
   name; leave it empty for your own account. Click **Create the GitHub App**.
2. **Bree's confirmation:** check the name (`Bree <your host>`, which you can
   change on GitHub's page; app names are unique across GitHub), the webhook
   URL, and the permissions: contents, issues and pull requests (write),
   metadata (read). Click **Create on GitHub**.
3. **GitHub:** "Create GitHub App for …". Click **Create GitHub App**.
4. **Back on Bree, "Created …":** one more setting. GitHub doesn't let a new
   app ask for access to email addresses, and Bree needs it to read the
   verified emails people sign in with. Click **Open the app's permissions**;
   under **Account permissions**, set **Email addresses** to **Read-only**,
   and **Save changes**.
5. **Back on Bree,** click **Continue to sign in**, then **Authorize** on
   GitHub.
6. **Approve** the code the CLI showed. The CLI says you're signed in, as the
   install's admin.

The app's private key, client secret and webhook secret go straight from
GitHub to Bree, encrypted with the install's key. Nobody copies them.

**If the link expires** (it lasts 10 minutes): run the same `bree auth
signup` command again, with the same setup code, for a new link. What's done
stays done: if the app was created, the page offers **Continue with GitHub**
instead.

## 4. Create your organization

```bash
bree orgs create --name "Acme" --slug acme
```

You're its owner. Commands after this act in it (`--org acme` picks it when
you're in several).

## 5. Install the app where your repositories are

Open `https://github.com/apps/<app slug>/installations/new` (the "Created"
page in step 3 links the app; its slug is in its URL), choose the account or
organization, and the repositories Bree should work in.

## 6. Link your GitHub account

```bash
bree auth link github
```

Authorize in the browser. Bree acts in repositories as the person it's
working for, so everyone who works with Bree links their account; and it
shows Bree which installations you can reach.

## 7. Connect the installation, and add repositories

```bash
bree git connect github             # connects the installation you can reach
bree git repos add acme/api
bree git repos list
```

When you can reach more than one installation, `bree git connect github`
lists them; pick one with `--id <installation id>`. An installation belongs
to one organization.

## 8. Build an environment (optional)

A repository defines the workspace its tasks run in, in
`.bree/environments/<name>.yml`; one without definitions gets a generic
workspace. Tasks build what they need when they start; building ahead makes
them start sooner and shows why a definition fails:

```bash
bree environments validate                        # in a checkout of the repository
bree git repos build acme/api --environment web   # streams the build
```

## 9. Give the organization model access

```bash
bree secrets set anthropic    # paste an API key, or a token from `claude setup-token`
bree orgs show --wait         # waits until its runtime and model access are ready
```

## 10. Talk to Bree

```bash
bree conversations new --message "what can you do?"
bree tasks start acme/api "add a health check endpoint at /healthz"
bree tasks watch <task id>
```

## 11. Invite your team

```bash
bree invites create --email teammate@acme.com                  # prints their link
bree invites create --email teammate@acme.com --slack @teammate  # Bree sends it in Slack
```

They open the link, sign in with a GitHub account that has verified that
email, and join; the page then offers to link their Slack account. The link
works once, until the invitation expires in 14 days; inviting the same email
again gives a new link and retires the old one. Their Slack account doesn't
let them in: only the invited email does.

## 12. Slack (optional)

Slack needs Bree's webhook URL to be public. Generate an app configuration
token at https://api.slack.com/apps ("Your App Configuration Tokens") in the
workspace the app should belong to, then:

```bash
pbpaste | bree slack app create     # the token is read from stdin and not kept
bree slack connect                  # install it in your workspace
bree slack link                     # link your own Slack account; others link from the message Bree sends them, or after joining
```

## Public URLs with a tunnel

A tunnel runs on the machine, connects out to its provider, and serves an
HTTPS URL that reaches `http://127.0.0.1:8480`, keeping the `Host` header.
Pick a URL that will last: the GitHub App and the Slack app are created with
it, so a URL that changes (like Cloudflare's quick `trycloudflare.com`
tunnels) breaks them.

**Tailscale Funnel** (no domain needed). With the machine on your tailnet and
Funnel allowed in its policy:

```bash
tailscale funnel --bg 8480
tailscale funnel status          # shows https://<machine>.<tailnet>.ts.net
```

Use that URL for both `BREE_PUBLIC_URL` and `BREE_WEBHOOK_URL`. Funnel serves
one name per machine, so Bree's pages and its webhooks share it; signing in
still needs GitHub and an invitation.

**Cloudflare Tunnel** (a domain on Cloudflare). It can give webhooks their own
name, so Bree's pages can stay private (behind Cloudflare Access, say):

```bash
cloudflared tunnel login
cloudflared tunnel create bree
cloudflared tunnel route dns bree bree.example.com
cloudflared tunnel route dns bree hooks.bree.example.com
cat > ~/.cloudflared/config.yml <<CONFIG
tunnel: bree
credentials-file: $HOME/.cloudflared/<tunnel id>.json
ingress:
  - hostname: bree.example.com
    service: http://127.0.0.1:8480
  - hostname: hooks.bree.example.com
    service: http://127.0.0.1:8480
  - service: http_status:404
CONFIG
cloudflared tunnel run bree      # or install it as a service: cloudflared service install
```

Then `BREE_PUBLIC_URL=https://bree.example.com` and
`BREE_WEBHOOK_URL=https://hooks.bree.example.com`.

Either way, step 1's check (`/signin` from outside the machine) tells you the
tunnel works.

## When something goes wrong

| What you see | What it means |
|---|---|
| "This install has no way to sign in yet" | Nobody has signed up with the setup code yet. Do step 3. |
| "This install isn't set up yet" after GitHub | The sign-up link expired while you were on GitHub. Run `bree auth signup --setup-code …` again. |
| "GitHub didn't let Bree read your email addresses" | Step 3.4 was skipped. Grant **Email addresses: Read-only** at the link it gives, then sign in again. |
| GitHub: "Invalid GitHub App configuration" | Report it: Bree's manifest is wrong for GitHub. |
| "That account isn't the invited one" | The invitee signed in with a GitHub account that hasn't verified the invited email. |
| "This link doesn't work" | The invitation was accepted, re-sent (which replaces its link), revoked or expired. Run `bree invites create` again. |
| "link your github account first" | Do step 6. |
| "the app isn't installed anywhere you have access to" | Do step 5, with an account you can reach. |
| "that account is already connected to an organization" | Another organization on this install holds that installation. |
| Pushes and comments don't reach Bree | The app has no webhook: its webhook URL was private when it was created. With a public `BREE_WEBHOOK_URL`, run `bree git app webhook` and finish on the settings page it names. |
| `readyz` isn't 200 | `appliance/appliance status`, then `kubectl --context k3d-bree-appliance -n bree-system logs deploy/bree-core -c core`. |

## Starting over

`appliance/appliance down` deletes the install and everything in it. Delete
its GitHub App too, at `https://github.com/settings/apps` (or your
organization's settings): a new install creates a new app.
