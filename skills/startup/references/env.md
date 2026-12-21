# The `.env` files

Goal: `backend/.env` and `frontend/.env` exist, with values that work on this machine. Done means
`APP_KEY` is set, the database login works and the storage keys match the MinIO container.

Do this in the main conversation. A helper agent in the background cannot get the permission to
write these files.

## Copy only when the file is missing

```bash
[ -f ./backend/.env ] || cp ./backend/.env.example ./backend/.env
[ -f ./frontend/.env ] || cp ./frontend/.env.example ./frontend/.env
```

Never copy `.env.example` over a `.env` that exists. An existing `.env` holds working values: the
developer's logins and keys, and in a worktree its ports. A copy wipes them.

An existing `.env` can lack a variable that `.env.example` gained later. List those:

```bash
grep -oE '^[A-Z0-9_]+=' ./backend/.env.example | sort -u \
  | grep -vxFf <(grep -oE '^[A-Z0-9_]+=' ./backend/.env | sort -u)
```

Add each listed variable to `.env` with its value from `.env.example`. Change nothing else in a
`.env` that existed, apart from an empty `APP_KEY`. The local defaults below are for a `.env` you
just created.

## `APP_KEY`, before `composer install`

`composer install` ends with a hook (`package:discover`) that boots the app, and the app does not
boot without `APP_KEY`. So set the key now. The command fills only an empty key and leaves a set
key alone:

```bash
sed -i "s|^APP_KEY=$|APP_KEY=base64:$(openssl rand -base64 32)|" ./backend/.env
grep '^APP_KEY=' ./backend/.env
```

The value is `base64:` followed by 44 characters. Without `openssl`, generate the value with
`php -r "echo 'base64:' . base64_encode(random_bytes(32));"` and write it into the file.

## Local defaults for a new `backend/.env`

When you edit, change only active lines. A name such as `DB_PASSWORD` can also stand in a commented
block (lines that start with `#`). Match the active line with enough context to leave the commented
one alone.

**Database login.** Set `DB_USERNAME=root` and `DB_PASSWORD=root`, or the login of the system MySQL
when the developer uses one.

**Central database, in a multi-tenant project only.** The central database is one registry
database. The name of its variable differs per project (often `CENTRAL_DB_DATABASE` or
`DB_DATABASE`); the project's `CLAUDE.md` says which. Set it to `<app>-central`. Tenant databases
need no variable: the app finds them through the central `tenants` table.

**Cache.** Set `CACHE_STORE=array`. The cache then lives in memory for one request. With
`CACHE_STORE=database` the first boot fails on "cache table not found", because the migrations have
not run yet. In a multi-tenant project the central cache table can be missing in the same way.

**Storage.** Replace every `AWS_` line with the MinIO block. Read the key and the secret from the
`minio` service in the project's `docker-compose.yml`. Do not assume them.

```
AWS_ACCESS_KEY_ID=<MINIO_ROOT_USER from docker-compose.yml>
AWS_SECRET_ACCESS_KEY=<MINIO_ROOT_PASSWORD from docker-compose.yml>
AWS_DEFAULT_REGION=eu-central-1
AWS_BUCKET=${APP_NAME}
AWS_ENDPOINT=http://localhost:9000
AWS_URL=http://localhost:9000/${APP_NAME}
AWS_USE_PATH_STYLE_ENDPOINT=true
```

`${APP_NAME}` is filled in from the same `.env` when the app reads the file, so the bucket name
follows the app's name.

## Report

Name the file you created, or say that it existed and which variables you added. Name the values
you set: the database login, the central database (when multi-tenant), `CACHE_STORE` and the
storage block. Do not print a secret that the developer's own `.env` held.
