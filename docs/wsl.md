# WSL: `/tmp` on the disk, Docker Desktop up to date

The standard of this stack for a machine with WSL 2 (Windows Subsystem for Linux): `/tmp` lives on the disk, not in memory, and Docker Desktop, if you use it, is 4.101.0 or later. The rest of the setup is the Linux one in the [README](../README.md#quick-start).

**Why.** Since 24.10, Ubuntu mounts `/tmp` as a tmpfs, a folder kept in memory ([release notes](https://discourse.ubuntu.com/t/oracular-oriole-release-notes/44878)), and so does [Debian 13](https://www.debian.org/releases/trixie/release-notes/issues.en.html). It can take up to half of the memory. A coding agent fills it: Claude Code keeps its scratchpads there, and test runs leave copies of the repo. WSL has only a share of the machine's memory, so a full `/tmp` pushes everything else into swap. On one machine (2026-12-31, Ubuntu 26.04, 15 GB for WSL) `/tmp` reached 7.3 GB, 99% full, and Windows programs called from Linux began to fail with `UtilAcceptVsock: accept4 failed 110`, because the kernel had no contiguous 512 KB block left ([microsoft/WSL#40650](https://github.com/microsoft/WSL/issues/40650)). Emptying `/tmp` took the memory available to Linux to 12 GB, but free blocks of that size stayed scarce. The likely cause of that is an old Docker Desktop ([below](#docker-desktop-41010-or-later)).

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

3. Open Linux again and check: `df -hT /tmp` shows `ext4`.
4. Put back what you saved before you open an agent, and check the owner of Claude Code's folder: `ls -ld /tmp/claude-*` shows your user.

   If it shows root: Docker Desktop starts again by itself, and for a container that mounts a file of `/tmp` not there yet, an empty folder can show up in place of the file, with the folders above it owned by root (seen on 2027-01-01). Claude Code cannot write there. Stop the container, remove the empty folder, take the folders above it back, and then copy the file:

   ```zsh
   sudo rmdir /tmp/claude-<uid>/<path of the file>    # removes only an empty folder
   sudo chown "$USER": /tmp/claude-<uid>               # the same for each folder down to the file
   chmod 700 /tmp/claude-<uid>
   ```

   To avoid it, keep a file that a container mounts outside `/tmp`.

To go back: `sudo systemctl unmask tmp.mount` and `wsl --shutdown`. Copy `/tmp` first here too: the mount in memory hides what is on the disk.

Tested on 2027-01-01 on one machine: Ubuntu 26.04.1, WSL 3.0.5, Docker Desktop 4.103.0. The X11 socket of WSLg (the part of WSL that shows Linux windows), in `/tmp/.X11-unix`, still answers. **Not tested:** opening a Linux program with a window, and going back.

## Docker Desktop 4.101.0 or later

**Why.** Each connection that Windows opens into WSL, as for a new terminal or when Linux calls a Windows program, needs a contiguous 512 KB block of memory ([microsoft/WSL#41690](https://github.com/microsoft/WSL/pull/41690)). Every distribution shares one kernel, and Docker Desktop before 4.101.0 turned off, for all of them, the two settings that help keep such blocks free ([release notes](https://docs.docker.com/desktop/release-notes/), [docker/desktop-feedback#809](https://github.com/docker/desktop-feedback/issues/809)). Windows programs called from Linux can then fail, however little `/tmp` holds.

In Linux (without systemd, use `sudo dmesg` in place of `journalctl -k -b`):

```zsh
sysctl vm.compaction_proactiveness vm.watermark_boost_factor    # expected: 20 and 15000; 0 and 0: turned off
journalctl -k -b | grep -c 'order:7'                            # failures since WSL started; expected: 0
```

With 0 and 0, update Docker Desktop and then run `wsl --shutdown` in PowerShell, with the same care as [above](#move-it-to-the-disk): it stops every distribution, terminal and container, and empties a `/tmp` that is in memory. On the machine above the update alone left the zeros, because the same kernel kept running. Setting them in `/etc/sysctl.d` does not help with an older Docker Desktop, which writes the zeros after it starts.

On the machine above, 4.99.0 showed 0 and 0, with 69 failures in 8 days. After the update and the restart it showed 20 and 15000, with no failure in the first 15 minutes, too short to compare. The failure should be less likely, not gone: a mitigation in WSL itself, the pull request #41690 linked above, was still open on 2027-01-01.

## Afterwards

- systemd removes from `/tmp` what stays 10 days unused (`/usr/lib/tmpfiles.d/tmp.conf`), on the disk too, and a restart no longer empties it. What has to last goes to a folder of yours.
- Cannot change the system, or want only Claude Code's files out of memory? Set [`CLAUDE_CODE_TMPDIR`](https://code.claude.com/docs/en/env-vars) to an absolute path on the disk, under `env` in `~/.claude/settings.json` (project settings ignore it). The [rm guard](../README.md#rm-guard) follows it. The test runs and other programs keep using `/tmp`.
