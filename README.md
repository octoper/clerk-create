# create-clerk-app

Clerk's current Next.js quickstart recommends the Clerk CLI for agent-driven onboarding. It can initialize Clerk in an existing project or scaffold a new Next.js project from an empty directory, including fully non-interactive runs.

## Recommended: use the Clerk CLI

Add Clerk to an existing project:

```bash
npx -y clerk@latest init
```

Create a new Next.js app from an empty directory:

```bash
mkdir my-clerk-app
cd my-clerk-app
npx -y clerk@latest init --framework next --pm npm
```

For an agent or another non-interactive environment, pass both agent mode and `--yes` explicitly:

```bash
mkdir my-clerk-app
cd my-clerk-app
npx -y clerk@latest --mode agent init -y --framework next --pm npm
```

After initialization, validate the setup:

```bash
npx -y clerk@latest doctor
```

See the [Clerk CLI documentation](https://clerk.com/docs/cli) and [Next.js App Router quickstart](https://clerk.com/docs/nextjs/getting-started/quickstart) for the current setup flow.

## Template scaffolder

This package remains available when you specifically want one of its bundled Next.js templates. Agents should use `clerk init` above unless the user explicitly requests a bundled template.

With npm:

```bash
npm create clerk-app@latest
```

With Yarn:

```bash
yarn create clerk-app
```

With pnpm:

```bash
pnpm create clerk-app
```

With Bun:

```bash
bun create clerk-app
```

Agent-safe usage:

```bash
npm create clerk-app@latest my-clerk-app -- --mode agent --yes
```

The generator also detects non-TTY environments and defaults to agent mode, so it will not block on interactive prompts.

### Options

- `-p, --project-path <path>`: Project directory.
- `-t, --template <template>`: Template preset.
- `-y, --yes`: Skip prompts and use defaults.
- `--mode <human|agent>`: Force interactive or non-interactive behavior.

Supported template presets:

- `nextjs-app-router` (default)
- `nextjs-pages-router`

After the template is copied, run `clerk init` in the generated project to configure Clerk and create local development keys.

## Credits

This project also contains code derived or copied from [Vite](https://github.com/vitejs/vite).

- https://github.com/sxzz/tsdown
- https://github.com/privatenumber/cleye

## License

[MIT](./LICENSE) License © 2025 [Vaggelis Yfantis](https://github.com/octoper)
