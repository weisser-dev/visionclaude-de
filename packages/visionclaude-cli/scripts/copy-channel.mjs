// Bundles ClaudeVision/channel into the npm package (without node_modules).
import { cpSync, rmSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
const here = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const src = resolve(here, '../../ClaudeVision/channel')
const dest = join(here, 'channel')
rmSync(dest, { recursive: true, force: true })
cpSync(src, dest, { recursive: true, filter: p => !p.includes('node_modules') })
console.log(`channel copied from ${src}`)
