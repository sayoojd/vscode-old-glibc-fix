const fs = require('fs');
const path = require('path');
const os = require('os');
const child_process = require('child_process');

const ChildProcess = child_process.ChildProcess;
const originalSpawn = ChildProcess.prototype.spawn;
const originalSpawnSync = child_process.spawnSync;

const homeDir = os.homedir();
const linkerPath = path.join(homeDir, 'opt/glibc-2.31/lib/x86_64-linux-gnu/ld-2.31.so');

function getWrapperScript() {
  // Option 1: Env variable set by the wrapper itself
  if (process.env.VSCODE_NODE_WRAPPER && fs.existsSync(process.env.VSCODE_NODE_WRAPPER)) {
    return process.env.VSCODE_NODE_WRAPPER;
  }
  
  // Option 2: process.argv[0] could point to node.real, and the wrapper is next to it
  if (process.argv[0] && process.argv[0].endsWith('.real')) {
    const candidate = process.argv[0].slice(0, -5); // remove '.real'
    if (fs.existsSync(candidate)) {
      return candidate;
    }
  }
  
  // Option 3: search for wrapper script based on any arguments containing .vscode-server or .antigravity-ide-server
  for (const arg of process.argv) {
    if (typeof arg === 'string' && (arg.includes('.antigravity-ide-server') || arg.includes('.vscode-server'))) {
      const match = arg.match(/(.*?\.(?:antigravity-ide|vscode)-server)\/bin\/([^/]+)/) ||
                    arg.match(/(.*?\.(?:antigravity-ide|vscode)-server)\/cli\/servers\/Stable-([^/]+)\/server/);
      if (match) {
        let wrapper = '';
        if (match[0].includes('/bin/')) {
          wrapper = path.join(match[1], 'bin', match[2], 'node');
        } else {
          wrapper = path.join(match[1], 'cli', 'servers', `Stable-${match[2]}`, 'server', 'node');
        }
        if (fs.existsSync(wrapper)) {
          return wrapper;
        }
      }
    }
  }

  // Fallback to absolute paths we expect under home directory
  const fallbacks = [
    path.join(homeDir, '.antigravity-ide-server/bin/2.0.4-def9583aef9852ff94cb0dea16ede9bb6b095b30/node'),
    path.join(homeDir, '.vscode-server/cli/servers/Stable-6928394f91b684055b873eecb8bc281365131f1c/server/node')
  ];
  for (const fb of fallbacks) {
    if (fs.existsSync(fb)) {
      return fb;
    }
  }
  
  return fallbacks[0];
}

ChildProcess.prototype.spawn = function(options) {
  if (options.file === linkerPath || options.file === 'node' || options.file === 'node.real' || options.file.endsWith('/node') || options.file.endsWith('/node.real') || options.file.endsWith('/ld-2.31.so')) {
    const wrapperScript = getWrapperScript();
    options.file = wrapperScript;
    if (options.args && options.args.length > 0) {
      options.args[0] = wrapperScript;
    }
  }
  return originalSpawn.call(this, options);
};

child_process.spawnSync = function(file, args, options) {
  if (file === linkerPath || file === 'node' || file === 'node.real' || file.endsWith('/node') || file.endsWith('/node.real') || file.endsWith('/ld-2.31.so')) {
    file = getWrapperScript();
  }
  return originalSpawnSync.call(this, file, args, options);
};
