// Imagens das telas + lista de textos cortados.
// Uso: node tools/ui-preview/shot.js <pasta> <cena,cena> [en]
const { execFile } = require("child_process");
const { promisify } = require("util");
const { chromium } = require("playwright");
const run = promisify(execFile);
const [dir, scenes, lang = "pt"] = process.argv.slice(2);
const SIZES = [["pc", "1280x720"], ["fone", "844x390", "touch"], ["tablet", "1024x768", "touch"]];
(async () => {
	const browser = await chromium.launch();
	await Promise.all(scenes.split(",").flatMap((scene) => SIZES.map(async ([name, size, ...rest]) => {
		const base = `${dir}/${scene}-${name}`;
		try {
			await run("lune", ["run", "tools/ui-preview/preview", scene, `${base}.html`, size, ...rest, lang]);
		} catch (e) {
			console.log(scene, name, "ERRO", (e.stderr || e.message).slice(0, 900));
			return;
		}
		const [width, height] = size.split("x").map(Number);
		const page = await browser.newPage({ viewport: { width, height } });
		await page.goto(`file://${require("path").resolve(base)}.html`);
		const cut = await page.evaluate(() => {
			const bad = [];
			for (const t of document.querySelectorAll(".t")) {
				const s = t.firstChild;
				const over = () => s.offsetHeight > t.clientHeight + 3 || s.offsetWidth > t.clientWidth + 2 || t.scrollWidth > t.clientWidth + 2;
				if (t.classList.contains("fit")) {
					let px = +t.dataset.max;
					t.style.fontSize = px + "px";
					while (px > 5 && over()) t.style.fontSize = --px + "px";
					if (px < 9) bad.push(`miúdo ${px}px: ${s.textContent}`);
				} else if (over()) bad.push(`cortado: ${t.parentElement.dataset.n} "${s.textContent.slice(0, 60)}"`);
			}
			return [...new Set(bad)];
		});
		await page.screenshot({ path: `${base}.png` });
		console.log(scene, name, cut.length ? cut.join("\n    ") : "ok");
	})));
	await browser.close();
})();
