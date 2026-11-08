#!/usr/bin/env node

// ============================================================================
// CAMBODIA SUPER APP — UNIFIED MONOREPO RUNNER & DEVELOPER HUB GATEWAY
// Starts and hosts all apps with ONE command:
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
// 1. DEVELOPER MISSION CONTROL GATEWAY (PORT 3000)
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
  <title>🇰🇭 Cambodia Super App — Central Developer Hub</title>
  <script src="https://cdn.tailwindcss.com"></script>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Battambang:wght@400;700&family=Kantumruy+Pro:wght@400;500;600;700&display=swap" rel="stylesheet">
  <style>
    body { font-family: 'Kantumruy Pro', sans-serif; }
    .font-heading { font-family: 'Battambang', sans-serif; }
  </style>
</head>
<body class="bg-gray-900 text-gray-100 min-h-screen p-6 antialiased">
  <div class="max-w-6xl mx-auto space-y-6">

    <!-- Top Header -->
    <header class="bg-gray-800/80 border border-gray-700 backdrop-blur rounded-2xl p-6 shadow-xl flex flex-col md:flex-row md:items-center justify-between gap-4">
      <div class="flex items-center gap-4">
        <span class="w-14 h-14 rounded-2xl bg-teal-600 flex items-center justify-center text-3xl shadow-lg">🇰🇭</span>
        <div>
          <div class="flex items-center gap-2">
            <h1 class="font-heading font-bold text-2xl text-white">Cambodia Super App</h1>
            <span class="px-2.5 py-0.5 rounded-full text-xs font-bold bg-teal-500/20 text-teal-400 border border-teal-500/30">
              Delivery MVP
            </span>
          </div>
          <p class="text-sm text-gray-400">Unified Developer Control Center & Multi-App Host</p>
        </div>
      </div>
      <div class="flex items-center gap-3">
        <span class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-semibold bg-emerald-500/20 text-emerald-400 border border-emerald-500/30">
          <span class="w-2 h-2 rounded-full bg-emerald-400 animate-pulse"></span>
          All 5 Servers Online
        </span>
        <span class="px-3 py-1 rounded-full text-xs font-bold bg-amber-500/20 text-amber-300 border border-amber-500/30">
          Commission: $0 (0%)
        </span>
      </div>
    </header>

    <!-- App Cards Grid -->
    <div class="grid grid-cols-1 md:grid-cols-2 gap-6">

      <!-- 1. Customer Mobile App -->
      <div class="bg-gray-800 border border-gray-700 rounded-2xl p-6 shadow-lg flex flex-col justify-between hover:border-teal-500/50 transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <span class="text-2xl p-2.5 bg-teal-500/10 text-teal-400 rounded-xl border border-teal-500/20">📱</span>
              <div>
                <h3 class="font-heading font-bold text-lg text-white">កម្មវិធីអតិថិជន (Customer App)</h3>
                <p class="text-xs text-gray-400">Flutter Mobile + Web • Riverpod • Kantumruy Pro</p>
              </div>
            </div>
            <span class="px-2 py-0.5 rounded text-[11px] font-mono bg-gray-700 text-teal-400">:5175</span>
          </div>
          <p class="text-xs text-gray-300 leading-relaxed">
            Khmer-first ordering experience, dual KHR/USD prices, shop browsing, cart, and live order status tracker.
          </p>
        </div>
        <div class="pt-5 flex items-center gap-3">
          <a href="http://localhost:${PORT_CUSTOMER}" target="_blank" class="flex-1 py-2.5 px-4 bg-teal-600 hover:bg-teal-500 text-white rounded-xl text-center font-bold text-xs shadow transition">
            Launch Customer App ↗
          </a>
        </div>
      </div>

      <!-- 2. Driver Mobile App -->
      <div class="bg-gray-800 border border-gray-700 rounded-2xl p-6 shadow-lg flex flex-col justify-between hover:border-emerald-500/50 transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <span class="text-2xl p-2.5 bg-emerald-500/10 text-emerald-400 rounded-xl border border-emerald-500/20">🛵</span>
              <div>
                <h3 class="font-heading font-bold text-lg text-white">កម្មវិធីអ្នកដឹក (Driver App)</h3>
                <p class="text-xs text-gray-400">Flutter Mobile + Web • Large Accessible Controls</p>
              </div>
            </div>
            <span class="px-2 py-0.5 rounded text-[11px] font-mono bg-gray-700 text-emerald-400">:5176</span>
          </div>
          <p class="text-xs text-gray-300 leading-relaxed">
            Online/offline availability, incoming delivery job broadcast, cash collection reconciliation, 0% platform commission retention.
          </p>
        </div>
        <div class="pt-5 flex items-center gap-3">
          <a href="http://localhost:${PORT_DRIVER}" target="_blank" class="flex-1 py-2.5 px-4 bg-emerald-600 hover:bg-emerald-500 text-white rounded-xl text-center font-bold text-xs shadow transition">
            Launch Driver App ↗
          </a>
        </div>
      </div>

      <!-- 3. Merchant Web Portal -->
      <div class="bg-gray-800 border border-gray-700 rounded-2xl p-6 shadow-lg flex flex-col justify-between hover:border-amber-500/50 transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <span class="text-2xl p-2.5 bg-amber-500/10 text-amber-400 rounded-xl border border-amber-500/20">🏪</span>
              <div>
                <h3 class="font-heading font-bold text-lg text-white">ផ្ទាំងគ្រប់គ្រងហាង (Merchant Portal)</h3>
                <p class="text-xs text-gray-400">React + TypeScript + Vite + Tailwind</p>
              </div>
            </div>
            <span class="px-2 py-0.5 rounded text-[11px] font-mono bg-gray-700 text-amber-400">:5173</span>
          </div>
          <p class="text-xs text-gray-300 leading-relaxed">
            Audible order alerts, accept/reject incoming orders, preparation time tracking, menu stock & dual currency manager.
          </p>
        </div>
        <div class="pt-5 flex items-center gap-3">
          <a href="http://localhost:${PORT_MERCHANT}" target="_blank" class="flex-1 py-2.5 px-4 bg-amber-600 hover:bg-amber-500 text-white rounded-xl text-center font-bold text-xs shadow transition">
            Launch Merchant Portal ↗
          </a>
        </div>
      </div>

      <!-- 4. Super Admin Dispatch Portal -->
      <div class="bg-gray-800 border border-gray-700 rounded-2xl p-6 shadow-lg flex flex-col justify-between hover:border-purple-500/50 transition">
        <div class="space-y-3">
          <div class="flex items-center justify-between">
            <div class="flex items-center gap-3">
              <span class="text-2xl p-2.5 bg-purple-500/10 text-purple-400 rounded-xl border border-purple-500/20">⚡</span>
              <div>
                <h3 class="font-heading font-bold text-lg text-white">ផ្ទាំងស្ថាបនិក (Super Admin)</h3>
                <p class="text-xs text-gray-400">Founder 1 & Founder 2 Central Mission Control</p>
              </div>
            </div>
            <span class="px-2 py-0.5 rounded text-[11px] font-mono bg-gray-700 text-purple-400">:5174</span>
          </div>
          <p class="text-xs text-gray-300 leading-relaxed">
            Live dispatch board, driver verification queue (National ID, license, vehicle reg), merchant approvals, operational audit logs.
          </p>
        </div>
        <div class="pt-5 flex items-center gap-3">
          <a href="http://localhost:${PORT_ADMIN}" target="_blank" class="flex-1 py-2.5 px-4 bg-purple-600 hover:bg-purple-500 text-white rounded-xl text-center font-bold text-xs shadow transition">
            Launch Super Admin ↗
          </a>
        </div>
      </div>

    </div>

    <!-- Quick Links & System Info -->
    <div class="bg-gray-800/60 border border-gray-700 rounded-2xl p-6 flex flex-col md:flex-row justify-between items-center gap-4 text-xs text-gray-400">
      <div class="space-y-1">
        <p class="font-bold text-gray-200">🚀 Monorepo Environment Ready</p>
        <p>Phnom Penh Pilot Cluster (BKK1 & Chamkarmon) • Supabase PostgreSQL • 23 Relational Tables • RLS Enforced</p>
      </div>
      <div class="flex items-center gap-2">
        <button onclick="window.open('http://localhost:${PORT_MERCHANT}'); window.open('http://localhost:${PORT_ADMIN}'); window.open('http://localhost:${PORT_CUSTOMER}'); window.open('http://localhost:${PORT_DRIVER}');" class="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-xl font-bold transition">
          Open All 4 Apps in Tabs ↗
        </button>
      </div>
    </div>

  </div>
</body>
</html>
    `);
  });

  server.listen(PORT_HUB, () => {
    log('DEVELOPER HUB', ANSI.green, `Mission Control running at: http://localhost:${PORT_HUB}`);
  });
}

// ----------------------------------------------------------------------------
// 2. ORCHESTRATE ALL APPLICATIONS
// ----------------------------------------------------------------------------
console.log(`
${ANSI.teal}${ANSI.bold}======================================================================
  🇰🇭 CAMBODIA SUPER APP — DELIVERY MVP: ALL-IN-ONE ORCHESTRATOR
======================================================================${ANSI.reset}
`);

// Start Developer Hub
startDeveloperHub();

// Start Merchant Portal
startProcess('MERCHANT PORTAL', ANSI.yellow, 'npx', ['vite', '--port', PORT_MERCHANT, '--host'], path.join(ROOT_DIR, 'apps/merchant_portal'));

// Start Super Admin Portal
startProcess('SUPER ADMIN', ANSI.magenta, 'npx', ['vite', '--port', PORT_ADMIN, '--host'], path.join(ROOT_DIR, 'apps/admin_portal'));

// Start Customer Mobile App (Web Server)
startProcess('CUSTOMER APP', ANSI.teal, 'flutter', ['run', '-d', 'web-server', '--web-port', PORT_CUSTOMER, '--web-hostname', 'localhost'], path.join(ROOT_DIR, 'apps/customer_app'));

// Stagger Driver App by 3 seconds to avoid concurrent flutter lock contention
setTimeout(() => {
  startProcess('DRIVER APP', ANSI.green, 'flutter', ['run', '-d', 'web-server', '--web-port', PORT_DRIVER, '--web-hostname', 'localhost'], path.join(ROOT_DIR, 'apps/driver_app'));
}, 3000);

// Graceful Shutdown
function shutdown() {
  console.log(`\n${ANSI.yellow}Shutting down all Cambodia Super App servers...${ANSI.reset}`);
  for (const { name, proc } of processes) {
    try {
      proc.kill('SIGINT');
    } catch (_) {}
  }
  process.exit(0);
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
