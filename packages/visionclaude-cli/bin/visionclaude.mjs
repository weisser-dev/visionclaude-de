#!/usr/bin/env node
// VisionClaude v2 installer: sets up the channel server for Claude Code on this computer.
// No dependencies; needs Node 18+, Bun and Claude Code.
import { spawnSync } from 'node:child_process'
import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { homedir, networkInterfaces } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const PKG_DIR = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const PORT = Number(process.env.VISIONCLAUDE_PORT ?? 18790)
const STATE_DIR = join(homedir(), '.claude', 'channels', 'visionclaude')
const MODELS = ['sonnet', 'opus', 'haiku']

const HELP = `visionclaude: VisionClaude v2 on this computer (channel mode)

  npx visionclaude-v2 setup [--dir <path>] [--lang de-DE] [--model sonnet]
      Copies the channel server to <dir> (default ~/.visionclaude), installs it with Bun and
      creates a Claude Code workspace that loads it.
  npx visionclaude-v2 start [--dir <path>]
      Starts Claude Code with the channel. Claude Code asks once per start to confirm
      "Loading development channels": choose 1 and press Enter.
  npx visionclaude-v2 token        Prints the channel token for the app.
  npx visionclaude-v2 status       Checks whether the channel server answers.
  npx visionclaude-v2 tailscale    Shows how to reach the server from your phone over Tailscale (TLS).
      --apply runs "tailscale serve" for you.
`

function parseArgs(argv) {
  const args = { _: [] }
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i]
    if (a.startsWith('--')) {
      const key = a.slice(2)
      const next = argv[i + 1]
      if (next === undefined || next.startsWith('--')) args[key] = true
      else { args[key] = next; i++ }
    } else args._.push(a)
  }
  return args
}

function has(cmd) {
  const r = spawnSync(process.platform === 'win32' ? 'where' : 'which', [cmd], { stdio: 'ignore' })
  return r.status === 0
}

function bunPath() {
  if (has('bun')) return 'bun'
  const fallback = join(homedir(), '.bun', 'bin', process.platform === 'win32' ? 'bun.exe' : 'bun')
  return existsSync(fallback) ? fallback : null
}

function fail(msg) {
  console.error(`✗ ${msg}`)
  process.exit(1)
}

function workDir(args) {
  return resolve(String(args.dir ?? join(homedir(), '.visionclaude')))
}

function setup(args) {
  const dir = workDir(args)
  const lang = String(args.lang ?? Intl.DateTimeFormat().resolvedOptions().locale ?? 'en-US')
  if (!/^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$/.test(lang)) fail(`--lang must look like de-DE, got "${lang}"`)
  const model = args.model ? String(args.model) : null
  if (model && !MODELS.includes(model)) fail(`--model must be one of ${MODELS.join(', ')}`)

  if (!has('claude')) {
    fail('Claude Code is missing. Install it first: npm install -g @anthropic-ai/claude-code, then run "claude" once to log in.')
  }
  const bun = bunPath()
  if (!bun && !args['skip-install']) {
    fail('Bun is missing. Install it first: curl -fsSL https://bun.sh/install | bash (Windows: powershell -c "irm bun.sh/install.ps1 | iex")')
  }

  const channelSrc = join(PKG_DIR, 'channel')
  if (!existsSync(join(channelSrc, 'server.ts'))) fail(`channel server not found in the package (${channelSrc})`)
  const channelDir = join(dir, 'channel')
  const workspace = join(dir, 'workspace')
  mkdirSync(join(workspace, '.claude'), { recursive: true })
  cpSync(channelSrc, channelDir, { recursive: true, filter: src => !src.includes('node_modules') })
  console.log(`✓ Channel server copied to ${channelDir}`)

  if (!args['skip-install']) {
    const r = spawnSync(bun, ['install', '--no-summary'], { cwd: channelDir, stdio: 'inherit' })
    if (r.status !== 0) fail('bun install failed')
    console.log('✓ Dependencies installed')
  }

  const mcp = {
    mcpServers: {
      visionclaude: {
        command: bun ?? 'bun',
        args: ['run', join(channelDir, 'server.ts')],
        env: { VISIONCLAUDE_LANGUAGE: lang },
      },
    },
  }
  writeFileSync(join(workspace, '.mcp.json'), JSON.stringify(mcp, null, 2) + '\n')
  const settings = {
    ...(model ? { model } : {}),
    enableAllProjectMcpServers: true,
    enabledMcpjsonServers: ['visionclaude'],
    permissions: {
      allow: [
        'mcp__visionclaude__reply',
        'mcp__visionclaude__edit_message',
        'Read(~/.claude/channels/visionclaude/**)',
      ],
    },
  }
  writeFileSync(join(workspace, '.claude', 'settings.json'), JSON.stringify(settings, null, 2) + '\n')
  if (model) {
    mkdirSync(STATE_DIR, { recursive: true })
    writeFileSync(join(STATE_DIR, 'model'), model + '\n')
  }
  console.log(`✓ Workspace ready: ${workspace} (language ${lang}${model ? `, model ${model}` : ''})`)
  console.log('\nNext: npx visionclaude-v2 start')
}

function start(args) {
  const workspace = join(workDir(args), 'workspace')
  if (!existsSync(join(workspace, '.mcp.json'))) fail('not set up yet, run: npx visionclaude-v2 setup')
  let model = null
  try {
    const m = readFileSync(join(STATE_DIR, 'model'), 'utf8').trim()
    if (MODELS.includes(m)) model = m
  } catch {}
  const claudeArgs = [
    ...(model ? ['--model', model] : []),
    '--dangerously-load-development-channels', 'server:visionclaude',
    '--allowedTools', 'mcp__visionclaude__*',
  ]
  console.log('Starting Claude Code. Confirm "Loading development channels" with 1 and Enter.')
  console.log('Keep this window open; the phone app talks to this session.\n')
  const r = spawnSync('claude', claudeArgs, { cwd: workspace, stdio: 'inherit' })
  process.exit(r.status ?? 0)
}

function token() {
  try {
    console.log(readFileSync(join(STATE_DIR, '.channel-token'), 'utf8').trim())
  } catch {
    fail('no token yet: start the channel once with "npx visionclaude-v2 start"')
  }
}

async function status() {
  try {
    const r = await fetch(`http://127.0.0.1:${PORT}/health`, { signal: AbortSignal.timeout(3000) })
    const h = await r.json()
    console.log(`✓ Channel server answers on port ${PORT}: model ${h.model ?? 'default'}, ${h.clients} app(s) connected, TTS ${h.tts ? 'ElevenLabs' : 'phone voice'}`)
  } catch {
    fail(`nothing answers on port ${PORT}. Start it with "npx visionclaude-v2 start" and confirm the dev-channel prompt.`)
  }
  const ips = Object.values(networkInterfaces()).flat()
    .filter(i => i && i.family === 'IPv4' && !i.internal).map(i => i.address)
  if (ips.length) console.log(`  LAN: ${ips.map(ip => `${ip}:${PORT}`).join(', ')}`)
}

function tailscale(args) {
  if (!has('tailscale')) fail('Tailscale is not installed: https://tailscale.com/download')
  const st = spawnSync('tailscale', ['status', '--json'], { encoding: 'utf8' })
  let host = null
  try { host = JSON.parse(st.stdout).Self.DNSName.replace(/\.$/, '') } catch {}
  if (!host) fail('Tailscale is not running or not logged in: run "tailscale up"')
  const serveArgs = ['serve', '--bg', '--https=443', `http://127.0.0.1:${PORT}`]
  if (args.apply) {
    const r = spawnSync('tailscale', serveArgs, { stdio: 'inherit' })
    if (r.status !== 0) fail('tailscale serve failed (HTTPS certificates must be enabled for the tailnet)')
  } else {
    console.log(`Run this to serve the channel with a TLS certificate inside your tailnet:\n\n  tailscale ${serveArgs.join(' ')}\n`)
    console.log('(or: npx visionclaude-v2 tailscale --apply)\n')
  }
  console.log(`In the app: Host ${host}, Port 443, plus the token from "npx visionclaude-v2 token".`)
  console.log('Only devices in your tailnet can reach it. The token endpoint stays local-only.')
}

const args = parseArgs(process.argv.slice(2))
const cmd = args._[0]
if (!cmd || args.help || cmd === 'help') console.log(HELP)
else if (cmd === 'setup') setup(args)
else if (cmd === 'start') start(args)
else if (cmd === 'token') token()
else if (cmd === 'status') await status()
else if (cmd === 'tailscale') tailscale(args)
else fail(`unknown command "${cmd}"\n\n${HELP}`)
