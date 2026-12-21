# A worktree's ports and tenant

Goal: a worktree runs its own development stack beside the primary's, on its own ports and, in a
multi-tenant project, with its own tenant database. Done means the worktree's `backend/.env` and
Vite config hold the ports for its number N, and its tenant database is migrated and seeded.

The primary (N=1) keeps the default ports and needs none of this.

The work has two parts, and their place in the order differs. The ports come before the installs
and the migrations. The tenant database comes after `composer install`, because it runs artisan.

## The numbers

| Service | Default | Formula | N=2 | N=3 |
|---|---|---|---|---|
| Frontend (Vite) | 3000 | `3000 + N` | 3002 | 3003 |
| Backend (`artisan serve`) | 8000 | `8000 + N` | 8002 | 8003 |
| Reverb (WebSocket) | 6001 | `6001 + N - 1` | 6002 | 6003 |

In a multi-tenant project (`stancl/tenancy` in `backend/composer.json`) the tenant's names follow
N too. `<app>` is `APP_NAME` from `backend/.env`, in lower case and as a slug.

| | Primary (N=1) | N=2 | N=3 |
|---|---|---|---|
| Subdomain | `<app>` | `<app>2` | `<app>3` |
| Tenant name | `<App>` | `<App>-2` | `<App>-3` |
| Tenant database | `<app>` | `<app>-2` | `<app>-3` |
| Tenant host | `<app>.localhost` | `<app>2.localhost` | `<app>3.localhost` |
| Central host | the project's own (`<central>.localhost`) | `<central>2.localhost` | `<central>3.localhost` |

These names are the usual ones. The project's `CLAUDE.md` gives its real subdomain, host and
database names: use those when they differ.

## Part 1: ports, before the installs

`backend/.env` must exist ([env.md](env.md)). In a worktree it is often a copy of the primary's
file, so it still holds the primary's ports and hosts.

**In `backend/.env`**, set these variables, and add one that is missing. Leave every other
variable as it is.

| Variable | Value |
|---|---|
| `SERVER_PORT` | `8000 + N` |
| `REVERB_SERVER_PORT` | `6001 + N - 1`, only when the project uses Reverb |
| `REVERB_PORT` | `6001 + N - 1`, only when the project uses Reverb |

Then give every URL and host the worktree's subdomain and ports. Replace `<app>.localhost` with
`<app>{N}.localhost`. In a multi-tenant project with a central host, also replace
`<central>.localhost` with `<central>{N}.localhost`. For N=2 and `APP_NAME=Acme`:

| Variable | Value |
|---|---|
| `APP_URL` | `http://acme2.localhost:8002` |
| `FRONTEND_URL` | `http://acme2.localhost:3002` |
| `REVERB_HOST` | `acme2.localhost` |
| `CORS_ALLOWED_ORIGINS` | `http://acme2.localhost:3002,http://acme2.localhost:8002` |
| `SANCTUM_STATEFUL_DOMAINS` | `acme2.localhost:8002,acme2.localhost:3002,central2.localhost:8002,central2.localhost:3002` |

**In the Vite config** (`frontend/vite.config.mts`, `.ts` or `.js`), change `port` in the `server`
object from `3000` to `3000 + N`. Git tracks this file, so the changed port shows up as a local
change. Keep it out of commits.

## Part 2: tenant database, after `composer install`

Skip this part when the project does not use `stancl/tenancy`.

A worktree shares the central database with the primary and gets its own tenant database.

**Register the tenant** in the central database, with the worktree's artisan, when it is not there
yet. The models and their fields differ per project: read `backend/app/Models/` for the `Tenant`
and `Domain` models, and the project's `CLAUDE.md` for its own snippet. Most `stancl/tenancy`
projects leave `$fillable` unset on these models, so `create` and `firstOrCreate` throw
`MassAssignmentException`. Assign the properties one by one, as in this example:

```bash
php ./backend/artisan tinker --execute="
    \$tenant = \App\Models\Central\Tenant::where('database', '<app>-{N}')->first();
    if (!\$tenant) {
        \$tenant = new \App\Models\Central\Tenant();
        \$tenant->name = '<App>-{N}';
        \$tenant->database = '<app>-{N}';
        \$tenant->save();
    }
    \$domain = \App\Models\Central\Domain::where('domain', '<app>{N}')->first();
    if (!\$domain) {
        \$domain = new \App\Models\Central\Domain();
        \$domain->domain = '<app>{N}';
        \$domain->tenant_id = \$tenant->id;
        \$domain->save();
    }
    echo 'Tenant: ' . \$tenant->name . ' (ID: ' . \$tenant->id . '), domain: <app>{N}';
"
```

Adjust the namespaces to the project's models.

**Create and migrate the tenant database**, with the tenant ID the command printed:

```bash
php ./backend/artisan tenant:migrate --tenant={tenant_id}
```

It creates the `<app>-{N}` database and runs every tenant migration.

**Seed it:**

```bash
php ./backend/artisan tenant:seed --tenant={tenant_id}
```

- A tenant you just registered has an empty database: seed it.
- A tenant that already existed is seeded only when the developer chose "migrate only" and says
  yes to a seed. After a full reset it is seeded already, and "skip" means no change to a database.

## Report

Give the developer the worktree's values beside the primary's. Leave out the tenant rows in a
project without `stancl/tenancy`.

| | Primary | This worktree (N={N}) |
|---|---|---|
| Frontend | 3000 | `3000 + N` |
| Backend | 8000 | `8000 + N` |
| Reverb | 6001 | `6001 + N - 1` |
| Tenant host | `<app>.localhost` | `<app>{N}.localhost` |
| Central host | the project's own | `<central>{N}.localhost` |
| Tenant database | `<app>` | `<app>-{N}` |
| Central database | `<app>-central` | `<app>-central` (shared) |
