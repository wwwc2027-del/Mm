import { readFileSync } from "node:fs";
import vm from "node:vm";

const html = readFileSync(new URL("../index.html", import.meta.url), "utf8");
const blocks = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script\s*>/gi)];
let checked = 0;
for (let i = 0; i < blocks.length; i++) {
  const attrs = blocks[i][1] || "";
  const source = blocks[i][2] || "";
  if (/\bsrc\s*=/.test(attrs) || !source.trim()) continue;
  const type = attrs.match(/\btype\s*=\s*["']?([^\s"']+)/i)?.[1]?.toLowerCase();
  if (type && !["text/javascript", "application/javascript", "module"].includes(type)) continue;
  new vm.Script(source, { filename: "index.html:inline-script-" + (i + 1) });
  checked++;
}
if (!checked) throw new Error("No inline JavaScript blocks were checked.");
const mappedItemCodeGuard = /if\(old\.code!==code&&\(map\.inventory_account_code\|\|map\.issue_expense_account_code\)\)/.test(html);
if (!mappedItemCodeGuard) throw new Error("Mapped inventory item code protection is missing.");
console.log("Syntax and inventory guard OK: checked " + checked + " inline JavaScript blocks.");
