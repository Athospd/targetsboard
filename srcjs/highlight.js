// Colours R code, SQL and Stan in the board: a <pre class="language-r">,
// "language-sql" or "language-stan" anywhere on the page, whenever it appears (Shiny replaces
// outputs as they update). Only highlight.js's core and its R, SQL and
// Stan grammars are bundled; the colours are in
// index.css, from the theme, so they follow dark mode.
import hljs from 'highlight.js/lib/core';
import r from 'highlight.js/lib/languages/r';
import sql from 'highlight.js/lib/languages/sql';
import stan from 'highlight.js/lib/languages/stan';

hljs.registerLanguage('r', r);
hljs.registerLanguage('sql', sql); // a lazy table's query (#299)
hljs.registerLanguage('stan', stan); // a Stan model (#443)
hljs.configure({ ignoreUnescapedHTML: true });

const SELECTOR = ['r', 'sql', 'stan'].map((l) => `pre.language-${l}:not([data-highlighted])`).join(', ');

function highlightIn(root) {
  if (root.matches?.(SELECTOR)) hljs.highlightElement(root);
  root.querySelectorAll?.(SELECTOR).forEach((el) => hljs.highlightElement(el));
}

let pending = false;
const observer = new MutationObserver(() => {
  if (pending) return;
  pending = true;
  requestAnimationFrame(() => {
    pending = false;
    highlightIn(document.body);
  });
});

function start() {
  highlightIn(document.body);
  observer.observe(document.body, { childList: true, subtree: true });
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
else start();

window.targetsboardHighlight = hljs;
