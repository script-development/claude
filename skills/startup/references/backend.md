# Backend

Goal: the backend's dependencies are installed, and the database is in the state the developer
chose. Done means `composer install` and the migration command of that choice both ended without
an error.

Run every command from the root of the checkout.

## What must be true first

- **PHP** at the version that `require.php` in `backend/composer.json` asks for. `which php` shows
  which binary runs: an older PHP earlier on `PATH` hides a newer install.
- **Composer 2**, callable as `composer`. A local `composer.phar` alone is not enough, because the
  commands here call `composer`.
- **`backend/.env` with `APP_KEY`.** `composer install` ends with a hook that boots the app, and
  the app does not boot without the key.

  ```bash
  grep '^APP_KEY=base64:' ./backend/.env
  ```

  When the file or the key is missing, [env.md](env.md) creates it. Never copy `.env.example` over
  a `.env` that exists. A helper agent in the background cannot write the file: it reports the
  missing file or key and stops.

Install what is missing with the machine's package manager. On Windows the team uses Scoop;
[mcp.md](mcp.md) installs Scoop.

## Install

```bash
composer install --working-dir=./backend
```

When it fails on a missing PHP extension, enable the extension in the `php.ini` that `php --ini`
names. When it fails on a platform requirement, fix the platform. `--ignore-platform-reqs` skips
the check and leaves the mismatch in place, so use it only as a last resort and tell the developer.

**Passport, only when `laravel/passport` is in `backend/composer.json`:**

```bash
php ./backend/artisan passport:keys
```

It generates the OAuth encryption keys that Passport needs.

## Database

Use the developer's choice when the prompt gave it. Otherwise ask: full reset (drop, migrate,
seed), migrate only (keep the data), or skip. A helper agent in the background cannot ask: without
a choice it leaves the database alone and reports that.

| Choice | Generic | Project with a dev-reset command | Multi-tenant project |
|---|---|---|---|
| Full reset | `php ./backend/artisan migrate:fresh --seed` | that command, as the project's `CLAUDE.md` gives it (often `dev:reset --force`) | the dev-reset command, which usually resets the central and the tenant databases together |
| Migrate only | `php ./backend/artisan migrate` | the same | also `php ./backend/artisan tenant:migrate` |
| Skip | nothing | nothing | nothing |

Find a dev-reset command with:

```bash
php ./backend/artisan list | grep -E '^\s*dev:reset'
```

A full reset in a worktree also wipes the primary's data, because a worktree's `.env` names the
primary's database (in a multi-tenant project: its central database). Run a full reset in a
worktree only when the developer chose it knowing that.

When a migration fails on the connection, check that the database from `backend/.env` runs and
that the login is right. Ask the developer for the login when you cannot find it.

## Report

Say what was installed, whether the Passport keys were generated, and what the database choice
did. Name every part that failed or was left out, with the error.
