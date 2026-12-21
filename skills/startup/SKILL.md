---
name: startup
description: "Set up one checkout of a Laravel + Vue project for local development: start the Docker services (Redis, MinIO, optional MySQL), create the .env files, install the backend and frontend dependencies, migrate and seed the database, and check that the app answers. Gives a second worktree its own ports and tenant database. Use on a fresh clone, a fresh machine or a new worktree of such a project."
argument-hint: "[worktree number: optional]"
arguments: [worktree]
allowed-tools: Bash(git *) Bash(docker *) Bash(docker-compose *) Bash(php *) Bash(composer *) Bash(npm *) Bash(node *) Bash(cp *) Bash(scoop *) Bash(gh *) Bash(claude *) Bash(winget *) Bash(powershell *) Bash(sed *) Bash(openssl *) Bash(grep *) Bash(ls *) Bash(which *) Bash(nc *) Bash(curl *) Agent AskUserQuestion Read Grep Glob Edit Write
---

# startup

Set up one checkout of a project for local development.

**Done means** the app answers on its URL, with the database migrated and seeded. When a part
cannot be finished (Docker is not running, a login only the developer can complete), report which
part and what is left. Do not report the setup as complete.

**Written for one stack:** a Laravel backend in `backend/`, a Vue frontend built by Vite in
`frontend/`, and a `docker-compose.yml` at the repo root with Redis, MinIO and an optional MySQL.
A project on another stack takes the order and the traps from this skill and replaces the commands.

## Before the first step

Setup changes things that cannot be taken back: a full reset drops the database. When the developer
typed `/startup` themselves, that is the go-ahead. When another skill or agent started this skill,
ask the developer before the first step.

These values are already resolved. Do not run the commands again.

- **Worktrees:** !`git worktree list`
- **Current branch:** !`git branch --show-current`
- **Docker:** !`docker compose ps 2>&1 | head -5 || echo "docker not available"`
- **Skill dir:** `${CLAUDE_SKILL_DIR}`

## What the project decides

Read these from the project. Do not assume them.

- **Docker services.** The compose file defines `redis` and `minio` with health checks, a one-shot
  `minio-init` service that creates the app's bucket, and a `mysql` service behind the `mysql`
  Compose profile. With no compose file, tell the developer and stop: the rest needs these services.
- **Multi-tenancy.** `stancl/tenancy` in `backend/composer.json` means one central database plus
  one database per tenant. Without the package, skip every tenant part.
- **Passport.** `laravel/passport` in `backend/composer.json` means the OAuth keys must be generated
  after `composer install`.
- **Reverb.** `laravel/reverb` in `backend/composer.json` means a WebSocket server and its port.
  Without the package, skip every Reverb part.
- **A dev-reset command.** Some projects ship an artisan command (often `dev:reset`) that drops,
  migrates and seeds the central and the tenant databases together. `php ./backend/artisan list`
  and the project's `CLAUDE.md` show it. Prefer it over the generic commands.
- **MCP servers.** The project's `.mcp.json` and `CLAUDE.md` name them.

`<app>` stands for `APP_NAME` in `backend/.env`, in lower case and as a slug (`APP_NAME=Acme` gives
`acme`). Hostnames, tenant database names and the bucket name come from it.

## The checkout and its number

The skill sets up one checkout: the one the session stands in, unless the developer names another.
The first line of the worktree list is the primary checkout. Run every command from the root of
the checkout you set up.

Each checkout has a number N. The number gives it its own ports, so several checkouts can run at
the same time.

| Service | N=1 (primary) | N>=2 |
|---|---|---|
| Frontend (Vite) | 3000 | `3000 + N` |
| Backend (`artisan serve`) | 8000 | `8000 + N` |
| Reverb (WebSocket) | 6001 | `6001 + N - 1` |

- The primary is N=1.
- A worktree takes `$worktree` when the developer gave a number. Otherwise it takes the lowest
  number from 2 up that no other worktree uses. A worktree that was set up before holds its number
  in `SERVER_PORT` in its `backend/.env` (`8000 + N`).

**A new worktree is cut by the `worktree` skill of the core-skills plugin, not here.** That skill
decides where a worktree lives and which branch it starts from. By default it also copies the
primary's `.env` files into the worktree and installs the dependencies. Cut the worktree with it,
then run this skill inside the worktree. What is left here is the ports, the database and the tenant.
In a project without that plugin, ask the developer where the worktree should live.

## The database choice

Ask the developer once, before the installs, how to treat the database. A helper agent in the
background cannot ask.

- **Full reset**: drop, migrate and seed. Recommend it for the first setup of the primary.
- **Migrate only**: run the pending migrations and keep the data. Recommend it in a worktree. A
  worktree's `.env` names the primary's database (in a multi-tenant project: the primary's central
  database), so a full reset in a worktree also wipes the primary's data.
- **Skip**: do not touch the database. Right when it is already migrated and seeded.

`references/backend.md` holds the command for each choice.

## The order

The order matters, because each part needs the one before it.

1. **Docker services** (below). A worktree reuses the primary's containers.
2. **The `.env` files**: `references/env.md`. Do this in the main conversation. `APP_KEY` must be
   set before `composer install`, because the post-install hook boots the app.
3. **Ports, in a worktree only**: the first part of `references/alt-ports.md`. Do it before the
   installs and the migrations, so that everything after it reads the right ports.
4. **Installs**: the backend (`references/backend.md`), the frontend (`references/frontend.md`)
   and the machine's tooling (`references/mcp.md`). The three do not depend on each other.
5. **Database**: the developer's choice, in `references/backend.md`.
6. **Tenant database, in a worktree of a multi-tenant project**: the second part of
   `references/alt-ports.md`. It runs artisan, so it needs `vendor/` from step 4.
7. **The check** (below).

On a new Windows machine without Scoop, PHP and Node, do `references/mcp.md` first. It installs
Scoop, and the other installs need Scoop.

### When a helper agent pays

Starting a helper agent has a fixed cost: its own system prompt, the project's `CLAUDE.md`, the
tool list and a report back. That cost pays off when independent installs each take minutes, such
as `composer install` beside the machine's tooling on a fresh machine. For one short install, such
as `npm install` in a warm cache, run it yourself. The choice is the session's.

A helper agent that runs in the background cannot ask for a permission and cannot ask the developer
a question. So keep the `.env` edits and every login in the main conversation, and give a helper
the database choice in its prompt. Tell each helper which reference file to follow, as
`${CLAUDE_SKILL_DIR}/references/<file>`, and what is outside its scope.

## Docker services

When the Docker value above reads `docker not available`, ask the developer to start Docker and
stop. Nothing after this works without it.

**In the primary**, start the services when `redis` and `minio` are not listed as healthy:

```bash
docker compose up -d
docker compose ps
```

`minio-init` creates the `<app>` bucket and exits. An exited `minio-init` is normal. When the
compose file has no `minio-init` service, create the bucket once, with the `MINIO_ROOT_USER` and
`MINIO_ROOT_PASSWORD` values from `docker-compose.yml`:

```bash
docker compose exec minio mc alias set local http://localhost:9000 <user> <password>
docker compose exec minio mc mb --ignore-existing local/<app>
```

**In a worktree**, do not run `docker compose up`. Redis, MinIO and MySQL bind fixed host ports
(6379, 9000, 3306), so a second stack fails to bind them. Check that the primary's stack is healthy
(`docker ps` shows its `redis` and `minio` containers as healthy). When it is not running, start it
from the primary checkout.

**MySQL** sits behind the `mysql` Compose profile, so that a developer with a system MySQL is not
affected. Check whether something already answers on the port:

```bash
nc -z 127.0.0.1 3306 2>/dev/null && echo "reachable" || echo "unreachable"
```

- **Reachable**: MySQL already runs. Do not start the container. The check proves only that the
  port answers, not that the login works. When the system MySQL has another login than the one in
  `docker-compose.yml`, set `DB_USERNAME` and `DB_PASSWORD` in `backend/.env` to the system's.
- **Unreachable**: start the container and wait until it is healthy, with the root password from
  `docker-compose.yml`:

  ```bash
  docker compose --profile mysql up -d mysql
  until docker compose exec mysql mysqladmin ping -h 127.0.0.1 -uroot -p<root-password> --silent 2>/dev/null; do sleep 3; done
  ```

## The check

Start the servers in the background:

| Service | Primary | Worktree N |
|---|---|---|
| Frontend | `npm run dev --prefix frontend` | the same: the port is in the Vite config |
| Backend | `php ./backend/artisan serve` | `php ./backend/artisan serve --port={8000+N}` |
| Reverb, when the project uses it | `php ./backend/artisan reverb:start` | `php ./backend/artisan reverb:start --port={6001+N-1}` |

Then request the frontend URL and the backend URL from `backend/.env` (`FRONTEND_URL`, `APP_URL`).
The setup is done when both answer without a server error. When one does not, read that server's
output and fix the cause before you report.

## The report

Tell the developer:

- the checkout, its number and its ports;
- the URLs that answered, and that the servers keep running in the background;
- what the database choice did;
- in a worktree: the tenant host and tenant database, when the project is multi-tenant;
- every part that was skipped or could not be finished, with what is left to do.
