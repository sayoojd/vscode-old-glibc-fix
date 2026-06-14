# VS Code Server & Antigravity IDE GLIBC Compatibility Wrapper

This project provides an automated, user-space workaround to run modern versions of **VS Code Server** and **Antigravity IDE Server** (which require GLIBC >= 2.28 and GLIBCXX >= 3.4.25) on older Linux distributions (e.g., Ubuntu 18.04 LTS, Debian 9, or CentOS 7) **without requiring root/sudo privileges**.

---

## The Problems It Solves

### 1. Hard Dependency on GLIBC 2.28
Modern VS Code Server builds (since version 1.86) require GLIBC 2.28+. Running the server on older environments results in:
`libc.so.6: version 'GLIBC_2.28' not found (required by node)`

### 2. ELF Patching Limitation on Older Kernels
Normally, setting up a user-space GLIBC involves using `patchelf` to modify the Node binary's interpreter and `rpath`. However, modifying precompiled Node ELF headers on older Linux kernels (e.g., kernel 4.15) often leads to segmentation faults.
* **Solution**: A custom `mock-patchelf` script intercepts the installation calls, moves the real Node binary to `node.real`, and generates a lightweight wrapper script.

### 3. The `process.execPath` Spawning Bug
When running a Node.js process by invoking a dynamic linker directly (`ld.so --library-path ... node`), `/proc/self/exe` points to the dynamic linker, not the Node executable. 
* As a result, Node.js resolves `process.execPath` to `ld.so`.
* When the server subsequently spawns child processes (like the Extension Host, File Watcher, or Pty Host) via `child_process.fork()`, it attempts to run `ld.so` directly with the child's arguments, omitting the Node executable and causing exit code `127`.
* **Solution**: A preloaded `spawn-patch.js` monkey-patches `ChildProcess.prototype.spawn` and `child_process.spawnSync` to rewrite process parameters so that child processes run via the wrapper script recursively.

### 4. Non-Interactive Shell early-returns
VS Code Remote-SSH boots the server via non-interactive SSH connections. By default, most `~/.bashrc` profiles return early for non-interactive shells:
```bash
# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) return;;
esac
```
* **Solution**: This project automatically adds the required environment variables at the **very top** of `~/.bashrc` to ensure they are parsed before the early return check.

---

## Quick Start

### 1. Clone this Repository on the Remote Host
```bash
git clone https://github.com/<your-username>/vscode-old-glibc-fix.git
cd vscode-old-glibc-fix
```

### 2. Run the Installer
```bash
chmod +x install.sh
./install.sh
```

The installer script will:
* Verify system prerequisites (`ar`, `tar`, `curl`, `sed`).
* Create `~/bin` and download the precompiled Ubuntu Focal `libc6` (GLIBC 2.31) package.
* Unpack the dynamic linker and libraries into `~/opt/glibc-2.31`.
* Copy the `mock-patchelf` utility and `spawn-patch.js` hook into `~/bin`.
* Prepend the custom environment variables to your `~/.bashrc`.
* Create requirements check bypass flags.

### 3. Reconnect
Restart your SSH connection or reconnect using your VS Code or Antigravity IDE client. The server installation will automatically use `mock-patchelf` to wrap the Node.js installation and boot successfully!

---

## Architecture Overview

```mermaid
graph TD
    Client[VS Code / Antigravity Client] -->|Connect via SSH| SSH[Non-interactive SSH Session]
    SSH -->|Read variables at top| Bashrc[~/.bashrc Exports]
    Bashrc -->|Sets| Patchelf[VSCODE_SERVER_PATCHELF_PATH]
    SSH -->|Extracts Server & Runs patchelf| MockPatchelf[mock-patchelf Script]
    MockPatchelf -->|Moves Node to node.real| NodeWrapper[node Wrapper Script]
    NodeWrapper -->|Preloads| SpawnPatch[spawn-patch.js Hook]
    NodeWrapper -->|Executes via Linker| RealNode[ld-2.31.so + node.real]
    RealNode -->|Spawns children| SpawnPatch
    SpawnPatch -->|Intercepts & Reroutes| NodeWrapper
```

---

## License
MIT
