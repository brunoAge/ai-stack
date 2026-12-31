# WSL: keep `/tmp` on the disk

The standard of this stack for a machine with WSL 2 (Windows Subsystem for Linux): `/tmp` lives on the disk, not in memory. The rest of the setup is the Linux one in the [README](../README.md#quick-start).

**Why.** Since 24.10, Ubuntu mounts `/tmp` as a tmpfs, a folder kept in memory ([release notes](https://discourse.ubuntu.com/t/oracular-oriole-release-notes/44878)), and so does [Debian 13](https://www.debian.org/releases/trixie/release-notes/issues.en.html). It can take up to half of the memory. A coding agent fills it: Claude Code keeps its scratchpads there, and test runs leave copies of the repo. WSL has only a share of the machine's memory, so a full `/tmp` pushes everything else into swap. On one machine (2026-12-31, Ubuntu 26.04, 15 GB for WSL) `/tmp` reached 7.3 GB, 99% full, and Windows programs called from Linux began to fail with `UtilAcceptVsock: accept4 failed 110`, because the kernel had no contiguous 512 KB block left ([microsoft/WSL#40650](https://github.com/microsoft/WSL/issues/40650)). Emptying `/tmp` took the memory available to Linux to 12 GB.

**What it costs.** Files in `/tmp` are written to the disk, so work with many small files can be slower. On the disk they also count against the space of the WSL virtual disk.

## Is it in memory?

```zsh
df -hT /tmp    # tmpfs: in memory; ext4: already on the disk, nothing to do
```

## Move it to the disk

**The restart empties the `/tmp` that is in memory.** Save what you need first, outside `/tmp`, and close the agent sessions: `wsl --shutdown` stops every distribution, terminal and container.

1. In Linux, turn the mount off ([the way Debian documents](https://www.debian.org/releases/trixie/release-notes/issues.en.html)). It needs `systemd=true` in `/etc/wsl.conf`, the case where the mount exists:

   ```zsh
   sudo systemctl mask tmp.mount
   ```

2. In PowerShell, on Windows:

   ```powershell
   wsl --shutdown
   ```

3. Open Linux again and check: `df -hT /tmp` shows `ext4`. If you use Linux programs with a window (WSLg), open one: WSLg keeps its X11 socket in `/tmp/.X11-unix`.

To go back: `sudo systemctl unmask tmp.mount` and `wsl --shutdown`. Copy `/tmp` first here too: the mount in memory hides what is on the disk.

**Not tested yet:** steps 1 to 3 come from the documentation above and from reading the systemd units of Ubuntu 26.04. Nobody ran them on WSL for this guide.

## Afterwards

- systemd removes from `/tmp` what stays 10 days unused (`/usr/lib/tmpfiles.d/tmp.conf`), on the disk too. What has to last goes to a folder of yours.
- Cannot change the system, or want only Claude Code's files out of memory? Set [`CLAUDE_CODE_TMPDIR`](https://code.claude.com/docs/en/env-vars) to an absolute path on the disk, under `env` in `~/.claude/settings.json` (project settings ignore it). The [rm guard](../README.md#rm-guard) follows it. The test runs and other programs keep using `/tmp`.
