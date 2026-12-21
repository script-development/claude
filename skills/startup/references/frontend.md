# Frontend

Goal: the frontend's dependencies are installed. Done means `npm install` ended without an error
and `frontend/.env` exists.

Run every command from the root of the checkout.

## What must be true first

- `frontend/package.json` exists. When it does not, this is not the checkout's root, or the project
  keeps its frontend elsewhere: ask the developer for the path.
- **Node** at the version that `engines.node` in `frontend/package.json` asks for. `which node`
  shows which binary runs. Install a missing Node with the machine's package manager (on Windows
  the team uses Scoop; [mcp.md](mcp.md) installs Scoop).

## Install

```bash
npm install --prefix ./frontend
```

When it fails:

- on the Node version: install the version `engines.node` asks for;
- on the network: ask the developer about their connection or proxy;
- on a permission error: run it from a normal shell, not an administrator shell.

## `.env`

[env.md](env.md) creates `frontend/.env` when it is missing. Never copy over one that exists.

## Report

Say that the dependencies are installed, or name the error that stopped the install.
