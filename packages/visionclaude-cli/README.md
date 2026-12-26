# visionclaude-v2

Sets up the [VisionClaude v2](https://github.com/weisser-dev/visionclaude-v2) channel server on your computer, so
the phone app (or Meta glasses) talks to **your own Claude Code session**: Claude sees what you see, hears you,
answers by voice and can use all your MCP tools and skills.

Nothing runs in the cloud. Claude Code uses your own Claude login (Pro/Max or API).

## Requirements

- Node.js 18+, [Bun](https://bun.sh) and [Claude Code](https://docs.claude.com/en/docs/claude-code)
  (`npm install -g @anthropic-ai/claude-code`, then run `claude` once to log in)
- The VisionClaude app on your phone
- Optional: [Tailscale](https://tailscale.com) on the computer and the phone, to connect from anywhere

## Install

```bash
npx visionclaude-v2 setup --lang de-DE --model sonnet
npx visionclaude-v2 start
```

`start` opens Claude Code with the channel. Claude Code asks on every start to confirm
"Loading development channels" (it is a research preview feature): choose **1** and press Enter, then leave
the window open.

In the app enter the computer's address, port `18790` and the token:

```bash
npx visionclaude-v2 token
npx visionclaude-v2 status
```

## From anywhere with Tailscale

1. Install Tailscale on the computer and the phone, log in to the same tailnet.
2. In the Tailscale admin console enable **MagicDNS** and **HTTPS certificates**.
3. Serve the channel with a certificate inside your tailnet:

   ```bash
   npx visionclaude-v2 tailscale --apply
   ```

4. In the app: host `<computer>.<tailnet>.ts.net`, port `443`, token as above. The app then uses
   `https`/`wss`.

Only devices in your tailnet can reach it. `/token` only answers requests from the computer itself, never
through `tailscale serve`. Without `serve` you can also use the Tailscale IP (`100.x.y.z`) with port 18790.

## Commands

| Command | What it does |
|---|---|
| `setup [--dir] [--lang] [--model]` | Copies the channel to `~/.visionclaude`, runs `bun install`, writes the Claude Code workspace |
| `start [--dir]` | Starts Claude Code with the channel in that workspace |
| `token` | Prints the channel token |
| `status` | Checks the channel server and lists LAN addresses |
| `tailscale [--apply]` | Shows or runs `tailscale serve` for TLS in your tailnet |

The model can also be switched in the app (Settings → Claude Model).
