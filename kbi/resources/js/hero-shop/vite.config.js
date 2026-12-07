import { defineConfig } from 'vite';
import { writeFileSync, mkdirSync } from 'node:fs';
import { resolve, basename } from 'node:path';

// Local render tool for the home hero; it is not part of the site build. It saves only into public/images/shop and resources/js/hero.
// Run `npx vite --config resources/js/hero-shop/vite.config.js`, open http://127.0.0.1:8125, then call
// hero.json(), hero.layers(400), hero.rooms(400) and hero.turns() in the browser console; hero.check() compares the layers with a full render.
const root = import.meta.dirname, kbi = resolve(root, '../../..');
export default defineConfig({
    root, cacheDir: resolve(kbi, 'node_modules/.vite-hero-shop'), server: { host: '127.0.0.1', port: 8125, strictPort: true },
    plugins: [{
        name: 'save', configureServer(s) { s.middlewares.use('/save', (req, res) => {
            const name = basename(decodeURIComponent(req.url.slice(1))), dir = name === 'hero-shop.json' ? resolve(kbi, 'resources/js/hero') : resolve(kbi, 'public/images/shop');
            if (req.method !== 'POST' || !/^[a-z0-9-]+\.(webp|json)$/.test(name)) { res.statusCode = 400; return res.end(); }
            const parts = []; req.on('data', (d) => parts.push(d)); req.on('end', () => { mkdirSync(dir, { recursive: true }); writeFileSync(resolve(dir, name), Buffer.concat(parts)); res.end('ok'); });
        }); },
    }],
});
