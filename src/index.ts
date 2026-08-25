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
