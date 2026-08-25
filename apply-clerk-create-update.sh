#!/usr/bin/env bash
set -euo pipefail

required=(
  'README.md'
  'src/index.ts'
  'templates/nextjs-app-router/README.md'
  'templates/nextjs-pages-router/README.md'
)

for file in "${required[@]}"; do
  if [[ ! -f "$file" ]]; then
    echo "Error: $file was not found." >&2
    echo "Run this script from the root of your clerk-create repository." >&2
    exit 1
  fi
done

cat > 'README.md' <<'__CLERK_CREATE_FILE_1__'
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
__CLERK_CREATE_FILE_1__

cat > 'src/index.ts' <<'__CLERK_CREATE_FILE_2__'
import fs from 'node:fs/promises'
import path from 'node:path'
import process from 'node:process'
import { fileURLToPath } from 'node:url'
import { cli } from 'cleye'
import fsExists from 'fs.promises.exists'
import pc from 'picocolors'
import prompts from 'prompts'
import task from 'tasuku'

const cliArgV = cli({
  name: 'create-clerk-app',
  flags: {
    projectPath: {
      type: String,
      alias: 'p',
      description: 'Project path',
    },
    template: {
      type: String,
      alias: 't',
      description: 'Template',
    },
    yes: {
      type: Boolean,
      alias: 'y',
      description: 'Skip prompts and use defaults',
    },
    mode: {
      type: String,
      description: 'Interaction mode: human or agent',
    },
  },
  parameters: ['[projectPath]'],
})

const cwd = process.cwd()

type Framework = {
  name: string
  display: string
  variants: FrameworkVariant[]
}
type FrameworkVariant = {
  name: string
  display: string
  customCommand?: string
}
type InteractionMode = 'human' | 'agent'

const FRAMEWORKS: Framework[] = [
  {
    name: 'nextjs',
    display: 'Next.js',
    variants: [
      {
        name: 'app-router',
        display: 'App router',
      },
      {
        name: 'pages-router',
        display: 'Pages router',
      },
    ],
  },
  // Add more templates
]

const DEFAULT_DIR = 'clerk-app'
const DEFAULT_TEMPLATE = 'nextjs-app-router'

async function copy(src: string, dest: string) {
  const stat = await fs.stat(src)
  if (stat.isDirectory()) {
    await copyDir(src, dest)
  } else {
    await fs.copyFile(src, dest)
  }
}

async function copyDir(srcDir: string, destDir: string) {
  await fs.mkdir(destDir, { recursive: true })
  for (const file of await fs.readdir(srcDir)) {
    const srcFile = path.resolve(srcDir, file)
    const destFile = path.resolve(destDir, file)
    await copy(srcFile, destFile)
  }
}

function formatTargetDir(targetDir: string | undefined) {
  return targetDir?.trim().replaceAll(/\/+$/g, '')
}

function resolveMode(mode: string | undefined): InteractionMode {
  if (mode === 'human' || mode === 'agent') {
    return mode
  }

  if (mode) {
    throw new Error(`${pc.red('✖')} Invalid mode "${mode}". Use "human" or "agent".`)
  }

  return process.stdin.isTTY ? 'human' : 'agent'
}

function resolveTemplate(template: string): {
  framework: Framework
  variant: FrameworkVariant
} {
  for (const framework of FRAMEWORKS) {
    const variant = framework.variants.find(
      (candidate) => `${framework.name}-${candidate.name}` === template,
    )

    if (variant) {
      return { framework, variant }
    }
  }

  const supportedTemplates = FRAMEWORKS.flatMap((framework) =>
    framework.variants.map((variant) => `${framework.name}-${variant.name}`),
  )
  throw new Error(
    `${pc.red('✖')} Unknown template "${template}". Supported templates: ${supportedTemplates.join(', ')}`,
  )
}

async function init() {
  const argTargetDir = formatTargetDir(
    cliArgV._.projectPath || cliArgV.flags.projectPath,
  )
  const argTemplate = cliArgV.flags.template

  if (cliArgV.flags.help) {
    cliArgV.showHelp()
    return
  }

  const mode = resolveMode(cliArgV.flags.mode)
  const nonInteractive = Boolean(cliArgV.flags.yes) || mode === 'agent'
  let targetDir = argTargetDir || DEFAULT_DIR
  let template = argTemplate || DEFAULT_TEMPLATE

  try {
    if (!nonInteractive && !argTargetDir) {
      const result: prompts.Answers<'projectPath'> = await prompts(
        {
          type: 'text',
          name: 'projectPath',
          message: 'Project path',
          initial: targetDir,
        },
        {
          onCancel: () => {
            throw new Error(`${pc.red('✖')} Operation cancelled`)
          },
        },
      )
      targetDir = formatTargetDir(result.projectPath) || DEFAULT_DIR
    }

    if (!nonInteractive && !argTemplate) {
      const result: prompts.Answers<'framework' | 'variant'> = await prompts(
        [
          {
            type: 'select',
            name: 'framework',
            message: 'Which framework do you want to use?',
            initial: 0,
            choices: FRAMEWORKS.map((framework) => ({
              title: framework.display,
              value: framework,
            })),
          },
          {
            type: 'select',
            name: 'variant',
            message: 'Which variant do you want to use?',
            choices: (prev: Framework) => {
              return prev.variants.map((variant: FrameworkVariant) => ({
                title: variant.display,
                value: variant,
              }))
            },
          },
          // Add package manager selection and install dependencies
        ],
        {
          onCancel: () => {
            throw new Error(`${pc.red('✖')} Operation cancelled`)
          },
        },
      )
      template = `${result.framework.name}-${result.variant.name}`
    }
  } catch (error) {
    console.log(error instanceof Error ? error.message : String(error))
    return
  }

  const { framework, variant } = resolveTemplate(template)
  const root = path.join(cwd, targetDir)
  const clerkInitCommand = nonInteractive
    ? 'npx -y clerk@latest --mode agent init -y'
    : 'npx -y clerk@latest init'

  const renameFiles: Record<string, string | undefined> = {
    _gitignore: '.gitignore',
  }

  await task(
    `Start creating a new Clerk app in ${root}...`,
    async ({ setTitle, setOutput }) => {
      const rootExists = await fsExists(root)

      setTitle(pc.bold('Initializing project...'))
      if (!rootExists) {
        await fs.mkdir(root, { recursive: true })
      }

      const templateDir = path.resolve(
        fileURLToPath(import.meta.url),
        '../..',
        `templates/${template}`,
      )
      const write = async (file: string, content?: string) => {
        const targetPath = path.join(root, renameFiles[file] ?? file)
        if (content) {
          await fs.writeFile(targetPath, content)
        } else {
          await copy(path.join(templateDir, file), targetPath)
        }
      }

      const files = await fs.readdir(templateDir)
      for (const file of files) {
        await write(file)
      }
      setOutput(`
Project ${framework.display} (${variant.display}) with Clerk 🍪 created in ${targetDir} directory 🚀

🔒 Next steps:

${pc.green('$')}  cd ${targetDir}
${pc.green('$')}  npm install
${pc.green('$')}  ${clerkInitCommand}
${pc.green('$')}  npx -y clerk@latest doctor
${pc.green('$')}  npm run dev
`)
    },
  )
}

init().catch((error) => {
  console.error(error instanceof Error ? error.message : error)
  process.exitCode = 1
})
__CLERK_CREATE_FILE_2__

cat > 'templates/nextjs-app-router/README.md' <<'__CLERK_CREATE_FILE_3__'
<p align="center">
  <a href="https://clerk.com?utm_source=github&utm_medium=clerk_docs" target="_blank" rel="noopener noreferrer">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="./public/light-logo.png">
      <img alt="Clerk Logo for light background" src="./public/dark-logo.png" height="64">
    </picture>
  </a>
  <br />
</p>
<div align="center">
  <h1>
    Clerk and Next.js App Router Quickstart
  </h1>
  <a href="https://www.npmjs.com/package/@clerk/clerk-js">
    <img alt="Downloads" src="https://img.shields.io/npm/dm/@clerk/clerk-js" />
  </a>
  <a href="https://discord.com/invite/b5rXHjAg7A">
    <img alt="Discord" src="https://img.shields.io/discord/856971667393609759?color=7389D8&label&logo=discord&logoColor=ffffff" />
  </a>
  <a href="https://twitter.com/clerkdev">
    <img alt="Twitter" src="https://img.shields.io/twitter/url.svg?label=%40clerkdev&style=social&url=https%3A%2F%2Ftwitter.com%2Fclerkdev" />
  </a>
  <br />
  <br />
  <img alt="Clerk Hero Image" src="./public/hero.png">
</div>
## Introduction

Clerk is a developer-first authentication and user management solution. It provides pre-built React components and hooks for sign-in, sign-up, user profile, and organization management. Clerk is designed to be easy to use and customize, and can be dropped into any React or Next.js application.

After following the quickstart you'll have learned how to:

- Install `@clerk/nextjs`
- Add `clerkMiddleware()`
- Add `<ClerkProvider />` and Clerk components
- Create your first user
## Deploy

Easily deploy the template to Vercel with the button below. You will need to set the required environment variables in the Vercel dashboard.
[![Deploy with Vercel](https://vercel.com/button)](https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2Fclerk%2Fclerk-nextjs-app-quickstart&env=NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY,CLERK_SECRET_KEY&envDescription=Clerk%20API%20keys&envLink=https%3A%2F%2Fclerk.com%2Fdocs%2Fquickstart%2Fnextjs&redirect-url=https%3A%2F%2Fclerk.com%2Fdocs%2Fquickstart%2Fnextjs)
## Running the template

Install the template dependencies:

```bash
npm install
```

Initialize Clerk. The CLI detects the existing Next.js project, configures the SDK, and writes local development keys:

```bash
npx -y clerk@latest init
```

For an agent or another non-interactive environment:

```bash
npx -y clerk@latest --mode agent init -y
```

Validate the setup and start the development server:

```bash
npx -y clerk@latest doctor
npm run dev
```

Open [http://localhost:3000](http://localhost:3000) and create your first user.

## Learn more

To learn more about Clerk and Next.js, check out the following resources:

- [Quickstart: Get started with Next.js and Clerk](https://clerk.com/docs/nextjs/getting-started/quickstart)

- [Clerk Documentation](https://clerk.com/docs?utm_source=DevRel&utm_medium=docs&utm_campaign=templates&utm_content=clerk-nextjs-app-quickstart)
- [Next.js Documentation](https://nextjs.org/docs)
## Found an issue or want to leave feedback

Feel free to create a support thread on our [Discord](https://clerk.com/discord). Our support team will be happy to assist you in the `#support` channel.

## Connect with us

You can discuss ideas, ask questions, and meet others from the community in our [Discord](https://discord.com/invite/b5rXHjAg7A).

If you prefer, you can also find support through our [Twitter](https://twitter.com/ClerkDev), or you can [email](mailto:support@clerk.dev) us!
__CLERK_CREATE_FILE_3__

cat > 'templates/nextjs-pages-router/README.md' <<'__CLERK_CREATE_FILE_4__'
<p align="center">
  <a href="https://clerk.com?utm_source=github&utm_medium=clerk_docs" target="_blank" rel="noopener noreferrer">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="./public/light-logo.png">
      <img alt="Clerk Logo for light background" src="./public/dark-logo.png" height="64">
    </picture>
  </a>
  <br />
</p>
<div align="center">
  <h1>
    Clerk and Next.js Pages Router Quickstart
  </h1>
  <a href="https://www.npmjs.com/package/@clerk/clerk-js">
    <img alt="Downloads" src="https://img.shields.io/npm/dm/@clerk/clerk-js" />
  </a>
  <a href="https://discord.com/invite/b5rXHjAg7A">
    <img alt="Discord" src="https://img.shields.io/discord/856971667393609759?color=7389D8&label&logo=discord&logoColor=ffffff" />
  </a>
  <a href="https://twitter.com/clerkdev">
    <img alt="Twitter" src="https://img.shields.io/twitter/url.svg?label=%40clerkdev&style=social&url=https%3A%2F%2Ftwitter.com%2Fclerkdev" />
  </a>
  <br />
  <br />
  <img alt="Clerk Hero Image" src="./public/hero.png">
</div>
## Introduction

Clerk is a developer-first authentication and user management solution. It provides pre-built React components and hooks for sign-in, sign-up, user profile, and organization management. Clerk is designed to be easy to use and customize, and can be dropped into any React or Next.js application.

After following the quickstart you'll have learned how to:

- Install `@clerk/nextjs`
- Configure Clerk and local development keys with the Clerk CLI
- Add Clerk's middleware
- Add `<ClerkProvider />` and Clerk components
## Deploy

Easily deploy the template to Vercel with the button below. You will need to set the required environment variables in the Vercel dashboard.
[![Deploy with Vercel](https://vercel.com/button)](https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2Fclerk%2Fclerk-nextjs-pages-quickstart&env=NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY,CLERK_SECRET_KEY&envDescription=Clerk%20API%20keys&envLink=https%3A%2F%2Fclerk.com%2Fdocs%2Fquickstart%2Fnextjs&redirect-url=https%3A%2F%2Fclerk.com%2Fdocs%2Fquickstart%2Fnextjs)
## Running the template

Install the template dependencies:

```bash
npm install
```

Initialize Clerk. The CLI detects the existing Next.js project, configures the SDK, and writes local development keys:

```bash
npx -y clerk@latest init
```

For an agent or another non-interactive environment:

```bash
npx -y clerk@latest --mode agent init -y
```

Validate the setup and start the development server:

```bash
npx -y clerk@latest doctor
npm run dev
```

Open [http://localhost:3000](http://localhost:3000) and create your first user.

## Learn more

To learn more about Clerk and Next.js, check out the following resources:

- [Quickstart: Get started with Next.js and Clerk](https://clerk.com/docs/getting-started/quickstart/pages-router)

- [Clerk Documentation](https://clerk.com/docs?utm_source=DevRel&utm_medium=docs&utm_campaign=templates&utm_content=clerk-nextjs-pages-quickstart)
- [Next.js Documentation](https://nextjs.org/docs)
## Found an issue?

If you have found an issue with the quickstart, please create an [issue](https://github.com/clerk/clerk-nextjs-pages-quickstart/issues).

If it's a quick fix, such as a misspelled word or a broken link, feel free to skip creating an issue.
Go ahead and create a [pull request](https://github.com/clerk/clerk-nextjs-pages-quickstart/pulls) with the solution. :rocket:
## Want to leave feedback?

Feel free to create an [issue](https://github.com/clerk/clerk-nextjs-pages-quickstart/issues) with the **feedback** label. Our team will take a look at it and get back to you as soon as we can!
## Connect with us

You can discuss ideas, ask questions, and meet others from the community in our [Discord](https://discord.com/invite/b5rXHjAg7A).

If you prefer, you can also find support through our [Twitter](https://twitter.com/ClerkDev), or you can [email](mailto:support@clerk.dev) us!
__CLERK_CREATE_FILE_4__

rm -f clerk-create-agent-onboarding.patch

echo 'Updated the four intended files:'
git status --short -- README.md src/index.ts templates/nextjs-app-router/README.md templates/nextjs-pages-router/README.md

git diff --check

script_path=$0
rm -f -- "$script_path"
echo
echo 'Done. Return to GitHub Desktop; it should show exactly four modified files.'
