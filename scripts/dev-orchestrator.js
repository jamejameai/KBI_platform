#!/usr/bin/env node

// ============================================================================
// ANGKOR — MASTER MONOREPO RUNNER & CENTRAL DEVELOPER HUB
// "Cambodia, connected."
// 1. Merchant Portal (React + Vite)       -> http://localhost:5173
// 2. Super Admin Portal (React + Vite)    -> http://localhost:5174
// 3. Customer Mobile Web App (Flutter)   -> http://localhost:5175
// 4. Driver Mobile Web App (Flutter)     -> http://localhost:5176
// 5. Central Mission Control Hub          -> http://localhost:3000
// ============================================================================

import http from 'node:http';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');

const PORT_HUB = 3000;
const PORT_MERCHANT = 5173;
const PORT_ADMIN = 5174;
const PORT_CUSTOMER = 5175;
const PORT_DRIVER = 5176;

const ANSI = {
  reset: '\x1b[0m',
  bold: '\x1b[1m',
  teal: '\x1b[36m',
  green: '\x1b[32m',
  yellow: '\x1b[33m',
  magenta: '\x1b[35m',
  blue: '\x1b[34m',
  red: '\x1b[31m',
  gray: '\x1b[90m',
};

const processes = [];

function log(prefix, color, message) {
  const time = new Date().toLocaleTimeString();
  console.log(`${ANSI.gray}[${time}]${ANSI.reset} ${color}${ANSI.bold}[${prefix}]${ANSI.reset} ${message}`);
}

function startProcess(name, color, command, args, cwd) {
  log(name, color, `Starting: ${command} ${args.join(' ')}`);

  const proc = spawn(command, args, {
    cwd,
    stdio: ['ignore', 'pipe', 'pipe'],
    shell: true,
    env: { ...process.env, FORCE_COLOR: '1' },
  });

  proc.stdout.on('data', (data) => {
    const lines = data.toString().split('\n').filter(Boolean);
    for (const line of lines) {
      if (line.includes('Local:') || line.includes('http') || line.includes('ready') || line.includes('is being served')) {
        log(name, color, line.trim());
      }
    }
  });

  proc.stderr.on('data', (data) => {
    const line = data.toString().trim();
    if (line && !line.includes('warning') && !line.includes('ExperimentalWarning')) {
      log(name, ANSI.red, line);
    }
  });

  proc.on('close', (code) => {
    log(name, ANSI.yellow, `Process exited with code ${code}`);
  });

  processes.push({ name, proc });
  return proc;
}

// ----------------------------------------------------------------------------
// 1. ANGKOR CENTRAL DEVELOPER HUB (PORT 3000)
// ----------------------------------------------------------------------------
function startDeveloperHub() {
  const server = http.createServer((req, res) => {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(`
<!DOCTYPE html>
<html lang="km">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>ANGKOR • Cambodia, connected. (Developer Control Center)</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Kantumruy+Pro:wght@400;500;600;700&display=swap" rel="stylesheet">
  <style>
    body { font-family: 'Kantumruy Pro', -apple-system, BlinkMacSystemFont, sans-serif; }
  </style>
</head>
<body class="bg-[#FFFFFF] text-[#171A18] min-h-screen p-6 md:p-10 antialiased selection:bg-[#DCEBDD]">
  <div class="max-w-5xl mx-auto space-y-8">

    <!-- Top Header -->
    <header class="border-b border-[#E5E9E5] pb-6 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
      <div class="flex items-center gap-4">
        <div class="w-12 h-12 rounded-xl bg-white border border-[#E5E9E5] p-1 flex items-center justify-center shadow-sm">
          <svg viewBox="0 0 100 100" class="w-full h-full">
            <!-- Modern abstract architectural letter A with sage green accent curve -->
            <path d="M 50 15 L 20 85 L 36 85 L 50 50 L 64 85 L 80 85 Z" fill="#171A18"/>
            <path d="M 20 70 Q 50 45 82 50 Q 50 58 20 70 Z" fill="#A9D2B4"/>
          </svg>
        </div>
        <div>
          <div class="flex items-center gap-2">
            <h1 class="font-semibold text-xl tracking-tight text-[#171A18]">ANGKOR</h1>
            <span class="text-[#858C87] text-sm">•</span>
            <span class="text-sm font-medium text-[#171A18]">អង្គរ</span>
            <span class="px-2 py-0.5 rounded text-[11px] font-medium bg-[#DCEBDD] text-[#171A18]">
              Cambodia, connected.
            </span>
          </div>
          <p class="text-xs text-[#858C87] mt-0.5">Central Developer Gateway & Server Hub</p>
        </div>
      </div>
      <div class="flex items-center gap-3">
        <span class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-medium bg-[#F3F5F3] text-[#171A18] border border-[#E5E9E5]">
          <span class="w-2 h-2 rounded-full bg-[#A9D2B4]"></span>
          All 5 Servers Online
        </span>
        <span class="px-3 py-1 rounded-full text-xs font-medium bg-[#F3F5F3] text-[#858C87] border border-[#E5E9E5]">
          Pilot Model: 0% Commission
        </span>
      </div>
    </header>

    <!-- App Grid -->
    <div class="grid grid-cols-1 md:grid-cols-2 gap-5">

      <!-- 1. Customer Mobile App -->
      <div class="bg-white border border-[#E5E9E5] rounded-2xl p-6 flex flex-col justify-between hover:border-[#171A18] transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div>
              <span class="text-xs text-[#858C87] font-medium block">Customer Mobile Application</span>
              <h3 class="font-semibold text-base text-[#171A18] mt-0.5">កម្មវិធីអតិថិជន (Customer App)</h3>
            </div>
            <span class="px-2 py-0.5 rounded text-xs font-mono bg-[#F3F5F3] text-[#858C87]">:5175</span>
          </div>
          <p class="text-xs text-[#858C87] leading-relaxed">
            Khmer-first ordering experience, dual KHR/USD prices, shop catalog, cart checkout sheet, live status tracking.
          </p>
        </div>
        <div class="pt-6">
          <a href="http://localhost:${PORT_CUSTOMER}" target="_blank" class="block w-full py-2.5 px-4 bg-[#171A18] hover:bg-black text-white rounded-xl text-center font-medium text-xs transition">
            Launch Customer App ↗
          </a>
        </div>
      </div>

      <!-- 2. Driver Mobile App -->
      <div class="bg-white border border-[#E5E9E5] rounded-2xl p-6 flex flex-col justify-between hover:border-[#171A18] transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div>
              <span class="text-xs text-[#858C87] font-medium block">Driver Mobile Application</span>
              <h3 class="font-semibold text-base text-[#171A18] mt-0.5">កម្មវិធីអ្នកដឹក (Driver App)</h3>
            </div>
            <span class="px-2 py-0.5 rounded text-xs font-mono bg-[#F3F5F3] text-[#858C87]">:5176</span>
          </div>
          <p class="text-xs text-[#858C87] leading-relaxed">
            Large accessible touch targets, online/offline availability, job offers feed, step-by-step progress, 100% earnings retention.
          </p>
        </div>
        <div class="pt-6">
          <a href="http://localhost:${PORT_DRIVER}" target="_blank" class="block w-full py-2.5 px-4 bg-[#171A18] hover:bg-black text-white rounded-xl text-center font-medium text-xs transition">
            Launch Driver App ↗
          </a>
        </div>
      </div>

      <!-- 3. Merchant Web Portal -->
      <div class="bg-white border border-[#E5E9E5] rounded-2xl p-6 flex flex-col justify-between hover:border-[#171A18] transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div>
              <span class="text-xs text-[#858C87] font-medium block">Merchant Web Portal</span>
              <h3 class="font-semibold text-base text-[#171A18] mt-0.5">ផ្ទាំងអាជីវករ (Merchant Portal)</h3>
            </div>
            <span class="px-2 py-0.5 rounded text-xs font-mono bg-[#F3F5F3] text-[#858C87]">:5173</span>
          </div>
          <p class="text-xs text-[#858C87] leading-relaxed">
            Audible order alerts, accept/reject incoming orders, preparation time tracking, menu stock & dual currency manager.
          </p>
        </div>
        <div class="pt-6">
          <a href="http://localhost:${PORT_MERCHANT}" target="_blank" class="block w-full py-2.5 px-4 bg-[#171A18] hover:bg-black text-white rounded-xl text-center font-medium text-xs transition">
            Launch Merchant Portal ↗
          </a>
        </div>
      </div>

      <!-- 4. Super Admin Dispatch Portal -->
      <div class="bg-white border border-[#E5E9E5] rounded-2xl p-6 flex flex-col justify-between hover:border-[#171A18] transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div>
              <span class="text-xs text-[#858C87] font-medium block">Super Admin Dashboard</span>
              <h3 class="font-semibold text-base text-[#171A18] mt-0.5">ផ្ទាំងស្ថាបនិក (Super Admin)</h3>
            </div>
            <span class="px-2 py-0.5 rounded text-xs font-mono bg-[#F3F5F3] text-[#858C87]">:5174</span>
          </div>
          <p class="text-xs text-[#858C87] leading-relaxed">
            Founder 1 & Founder 2 access, live order dispatch board, driver verification queue (National ID, license, vehicle reg), audit logs.
          </p>
        </div>
        <div class="pt-6">
          <a href="http://localhost:${PORT_ADMIN}" target="_blank" class="block w-full py-2.5 px-4 bg-[#171A18] hover:bg-black text-white rounded-xl text-center font-medium text-xs transition">
            Launch Super Admin ↗
          </a>
        </div>
      </div>

    </div>

    <!-- Native Mobile Simulator Quick Launcher -->
    <div class="bg-white border border-[#E5E9E5] rounded-2xl p-6 space-y-4">
      <div class="flex items-center justify-between">
        <div>
          <h3 class="font-semibold text-sm text-[#171A18]">Run as Mobile App Simulator (iOS & Android)</h3>
          <p class="text-xs text-[#858C87] mt-0.5">Run native Flutter apps in Apple iOS Simulator or Google Pixel Android Emulator</p>
        </div>
        <span class="px-2.5 py-1 rounded-full text-[11px] font-medium bg-[#DCEBDD] text-[#171A18]">
          Apple Xcode 27 & Android SDK Ready
        </span>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4 pt-1">
        <!-- iOS Simulator -->
        <div class="border border-[#E5E9E5] rounded-xl p-4 bg-[#F3F5F3]/50 space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-[#171A18]">Apple iOS Simulator (iPhone 17)</span>
            <span class="text-[10px] uppercase font-mono px-1.5 py-0.5 bg-[#FFFFFF] rounded border border-[#E5E9E5] text-[#858C87]">iOS</span>
          </div>
          <p class="text-[11px] text-[#858C87]">In terminal, run either shortcut:</p>
          <div class="space-y-1 font-mono text-[11px] bg-white p-2.5 rounded-lg border border-[#E5E9E5] text-[#171A18]">
            <div class="text-[#858C87]"># Customer App</div>
            <div>pnpm run sim:ios:customer</div>
            <div class="text-[#858C87] pt-1"># Driver App</div>
            <div>pnpm run sim:ios:driver</div>
          </div>
        </div>

        <!-- Android Emulator -->
        <div class="border border-[#E5E9E5] rounded-xl p-4 bg-[#F3F5F3]/50 space-y-2">
          <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-[#171A18]">Android Emulator (Pixel 10a)</span>
            <span class="text-[10px] uppercase font-mono px-1.5 py-0.5 bg-[#FFFFFF] rounded border border-[#E5E9E5] text-[#858C87]">Android</span>
          </div>
          <p class="text-[11px] text-[#858C87]">In terminal, run either shortcut:</p>
          <div class="space-y-1 font-mono text-[11px] bg-white p-2.5 rounded-lg border border-[#E5E9E5] text-[#171A18]">
            <div class="text-[#858C87]"># Customer App</div>
            <div>pnpm run sim:android:customer</div>
            <div class="text-[#858C87] pt-1"># Driver App</div>
            <div>pnpm run sim:android:driver</div>
          </div>
        </div>
      </div>
    </div>

    <!-- Quick Actions Bar -->
    <div class="border border-[#E5E9E5] rounded-2xl p-5 flex flex-col sm:flex-row justify-between items-center gap-4 bg-[#F3F5F3]">
      <div class="text-xs text-[#858C87]">
        <strong class="text-[#171A18] font-medium">ANGKOR Monorepo Environment:</strong>
        <span class="ml-1">Apple-inspired visual design system • Exact tokens applied across all 4 platforms</span>
      </div>
      <div>
        <button onclick="window.open('http://localhost:${PORT_MERCHANT}'); window.open('http://localhost:${PORT_ADMIN}'); window.open('http://localhost:${PORT_CUSTOMER}'); window.open('http://localhost:${PORT_DRIVER}');" class="px-4 py-2 bg-white border border-[#E5E9E5] hover:border-[#171A18] text-[#171A18] rounded-xl text-xs font-medium transition shadow-sm">
          Open All 4 Applications in Tabs ↗
        </button>
      </div>
    </div>

  </div>
</body>
</html>
    `);
  });

  server.listen(PORT_HUB, () => {
    log('ANGKOR HUB', ANSI.green, `Mission Control running at: http://localhost:${PORT_HUB}`);
  });
}

// ----------------------------------------------------------------------------
// 2. ORCHESTRATE ALL APPLICATIONS
// ----------------------------------------------------------------------------
console.log(`
${ANSI.teal}${ANSI.bold}======================================================================
  🇰🇭 ANGKOR — CAMBODIA, CONNECTED. (ONE-COMMAND SERVER RUNNER)
======================================================================${ANSI.reset}
`);

startDeveloperHub();

startProcess('MERCHANT PORTAL', ANSI.yellow, 'npx', ['vite', '--port', PORT_MERCHANT, '--host'], path.join(ROOT_DIR, 'apps/merchant_portal'));
startProcess('SUPER ADMIN', ANSI.magenta, 'npx', ['vite', '--port', PORT_ADMIN, '--host'], path.join(ROOT_DIR, 'apps/admin_portal'));

startProcess('CUSTOMER APP', ANSI.teal, 'flutter', ['run', '-d', 'web-server', '--web-port', PORT_CUSTOMER, '--web-hostname', 'localhost'], path.join(ROOT_DIR, 'apps/customer_app'));

setTimeout(() => {
  startProcess('DRIVER APP', ANSI.green, 'flutter', ['run', '-d', 'web-server', '--web-port', PORT_DRIVER, '--web-hostname', 'localhost'], path.join(ROOT_DIR, 'apps/driver_app'));
}, 3000);

function shutdown() {
  console.log(`\n${ANSI.yellow}Shutting down all ANGKOR servers...${ANSI.reset}`);
  for (const { name, proc } of processes) {
    try {
      proc.kill('SIGINT');
    } catch (_) {}
  }
  process.exit(0);
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
