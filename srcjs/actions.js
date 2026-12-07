// The board's buttons and links that tell the server something, or act in
// the page. R writes what they do as data attributes (R/actions.R), and
// these listeners, on the whole page, do it: so they work for any element
// Shiny adds later.
//
//   data-tb-input="id" data-tb-value="JSON", on a button or a link: a click
//     sends the value as input `id`, as an event (the same value twice is
//     sent twice).
//   data-tb-input="id", on <input type="number">: a change sends its value,
//     rounded, if it's within the input's min and max.
//   data-tb-input, data-tb-value and data-tb-output="id", on <details>:
//     opened the first time, it gets a Shiny output `id`, bound, and sends
//     the value, for the server to fill it.
//   data-tb-toggle="id" data-tb-value="JSON", on <details>: each open or
//     close sends {value, open} as input `id`, as an event.
//   data-tb-more="n", on a button: shows the next n hidden <details> of the
//     list just before it, and goes when none is left.
//   data-tb-cell="JSON", on a list-column cell's button (#298): a click
//     sends the JSON as the input that the closest data-tb-cell-input names:
//     the Value pane's, or the cell dialog's, where a table has no ns.
//   data-copy="text", on a button: copies the text. A .tb-copy-code button
//     shows a check for a moment (index.css), and a tooltip "Copied!".
//   data-tb-enter="id", on a text input: Enter clicks button `id`, as in a
//     browser's address bar. The input's text goes first: Shiny sends a
//     text input's value only after a pause in typing.
//   data-tb-suggest="id", on a text input: a list under it of the <option>s
//     of <datalist id>. Focused, it shows them all; typing filters them.
//     Arrow keys and Enter, or a click, pick one, which then goes as Enter
//     does. A browser's own datalist shows only the options matching the
//     text already there: none, with a whole path in the field.

import { copyText } from './clipboard';

const FEEDBACK_MS = 1500;

function send(id, value) {
  window.Shiny?.setInputValue?.(id, value, { priority: 'event' });
}

// Says how a copy went, for a moment: a check in the icon's place, and
// Bootstrap's tooltip, "Copied!" or "Copy failed" (#358).
function copied(button, ok) {
  clearTimeout(button._tbCopied);
  const state = ok ? 'tb-copied' : 'tb-copy-failed';
  const text = ok ? 'Copied!' : 'Copy failed';
  button.classList.remove('tb-copied', 'tb-copy-failed');
  button.classList.add(state);
  button.dataset.tbCopyState = text;
  const Tooltip = window.bootstrap?.Tooltip;
  const tip = Tooltip && Tooltip.getOrCreateInstance(button, { title: text, trigger: 'manual', placement: 'left' });
  tip?.setContent({ '.tooltip-inner': text });
  tip?.show();
  button._tbCopied = setTimeout(() => {
    button.classList.remove(state);
    delete button.dataset.tbCopyState;
    tip?.hide();
  }, FEEDBACK_MS);
}

// The clipboard API, or the older route where IDE viewers refuse it
// (clipboard.js).
function copy(button) {
  copyText(button.dataset.copy, button).then(
    () => copied(button, true),
    () => copied(button, false)
  );
}

function showMore(button) {
  const list = button.previousElementSibling;
  const hidden = list.querySelectorAll(':scope > details[hidden]');
  const n = Number(button.dataset.tbMore);
  hidden.forEach((details, i) => {
    if (i < n) details.hidden = false;
  });
  if (hidden.length <= n) button.remove();
}

document.addEventListener('click', (event) => {
  const el = event.target.closest('[data-copy], [data-tb-more], [data-tb-input], [data-tb-cell]');
  if (!el || el.matches('input, details')) return;
  if (el.matches('a')) event.preventDefault();
  if (el.dataset.copy !== undefined) copy(el);
  else if (el.dataset.tbMore !== undefined) showMore(el);
  else if (el.dataset.tbCell !== undefined) {
    const input = el.closest('[data-tb-cell-input]')?.dataset.tbCellInput;
    if (input) send(input, JSON.parse(el.dataset.tbCell));
  } else send(el.dataset.tbInput, JSON.parse(el.dataset.tbValue));
});

document.addEventListener('change', (event) => {
  const input = event.target;
  if (!input.matches?.('input[type="number"][data-tb-input]')) return;
  const value = Math.round(Number(input.value));
  if (value >= Number(input.min) && value <= Number(input.max)) send(input.dataset.tbInput, value);
});

// A modal hiding with focus inside: the browser warns that aria-hidden is
// blocked (#353). The focus leaves it first.
document.addEventListener('hide.bs.modal', (event) => {
  if (event.target.contains(document.activeElement)) document.activeElement.blur();
});

// toggle doesn't bubble: heard on its way down instead.
document.addEventListener('toggle', (event) => {
  const el = event.target;
  if (!el.matches?.('details[data-tb-toggle]')) return;
  send(el.dataset.tbToggle, { value: JSON.parse(el.dataset.tbValue), open: el.open });
}, true);

document.addEventListener('toggle', (event) => {
  const details = event.target;
  if (!details.matches?.('details[data-tb-output]') || !details.open) return;
  if (details.querySelector('.shiny-html-output')) return;
  // Sections can share an output (a failing branch's Inputs, #227): one
  // open at a time, the output moves to the one opened.
  const other = document.getElementById(details.dataset.tbOutput);
  if (other) {
    window.Shiny?.unbindAll?.(other);
    other.closest('details[data-tb-output]')?.removeAttribute('open');
    other.remove();
  }
  const output = document.createElement('div');
  output.id = details.dataset.tbOutput;
  output.className = 'shiny-html-output tb-preview-file-body';
  details.appendChild(output);
  window.Shiny?.bindAll?.(details);
  send(details.dataset.tbInput, JSON.parse(details.dataset.tbValue));
}, true);

// The suggestions: one list at a time, for the focused input.
function suggestions(input) {
  const list = document.getElementById(input.dataset.tbSuggest);
  return list ? Array.from(list.options, (o) => o.value) : [];
}

function closeSuggestions(input) {
  input._tbSuggest?.remove();
  input._tbSuggest = null;
  input.setAttribute('aria-expanded', 'false');
}

// `filter`: only those containing the typed text, case aside.
function showSuggestions(input, filter) {
  const text = filter ? input.value.toLowerCase() : '';
  const paths = suggestions(input).filter((p) => p.toLowerCase().includes(text));
  closeSuggestions(input);
  if (paths.length === 0) return;
  const menu = document.createElement('ul');
  menu.className = 'tb-suggestions list-unstyled';
  menu.setAttribute('role', 'listbox');
  paths.forEach((path) => {
    const item = document.createElement('li');
    item.className = 'tb-suggestion';
    item.setAttribute('role', 'option');
    item.textContent = path;
    item.title = path; // the whole path, when it is cut short
    item.dataset.value = path;
    if (path === input.value) item.classList.add('tb-current');
    menu.appendChild(item);
  });
  // Keep the focus in the input; the click picks.
  menu.addEventListener('mousedown', (event) => event.preventDefault());
  menu.addEventListener('click', (event) => {
    const item = event.target.closest('.tb-suggestion');
    if (item) pick(input, item.dataset.value);
  });
  input.closest('.input-group')?.appendChild(menu) ?? input.after(menu);
  input._tbSuggest = menu;
  input.setAttribute('aria-expanded', 'true');
}

function pick(input, value) {
  input.value = value;
  closeSuggestions(input);
  window.Shiny?.setInputValue?.(input.id, value);
  if (input.dataset.tbEnter) document.getElementById(input.dataset.tbEnter)?.click();
}

function moveActive(menu, step) {
  const items = Array.from(menu.children);
  const at = items.findIndex((i) => i.classList.contains('tb-active'));
  const next = at < 0 ? (step > 0 ? 0 : items.length - 1) : (at + step + items.length) % items.length;
  items[at]?.classList.remove('tb-active');
  items[next].classList.add('tb-active');
  items[next].scrollIntoView({ block: 'nearest' });
}

const SUGGEST = 'input[data-tb-suggest]';
document.addEventListener('focusin', (event) => {
  if (event.target.matches?.(SUGGEST)) showSuggestions(event.target, false);
});
document.addEventListener('focusout', (event) => {
  if (event.target.matches?.(SUGGEST)) closeSuggestions(event.target);
});
document.addEventListener('input', (event) => {
  if (event.target.matches?.(SUGGEST)) showSuggestions(event.target, true);
});
// A click on the focused input opens a list closed by Escape or a pick.
document.addEventListener('click', (event) => {
  const input = event.target;
  if (input.matches?.(SUGGEST) && !input._tbSuggest) showSuggestions(input, false);
});
// Before the Enter listener below: Enter on a highlighted suggestion picks it.
document.addEventListener('keydown', (event) => {
  const input = event.target;
  if (!input.matches?.(SUGGEST)) return;
  const menu = input._tbSuggest;
  if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
    event.preventDefault();
    if (!menu) showSuggestions(input, false);
    if (input._tbSuggest) moveActive(input._tbSuggest, event.key === 'ArrowDown' ? 1 : -1);
  } else if (event.key === 'Escape') {
    closeSuggestions(input);
  } else if (event.key === 'Enter') {
    const active = menu?.querySelector('.tb-active');
    if (active) input.value = active.dataset.value;
    closeSuggestions(input);
  }
});

document.addEventListener('keydown', (event) => {
  const input = event.target;
  if (event.key !== 'Enter' || !input.matches?.('input[data-tb-enter]')) return;
  event.preventDefault();
  window.Shiny?.setInputValue?.(input.id, input.value);
  document.getElementById(input.dataset.tbEnter)?.click();
});

// The theme picker (R/mod_theme.R): the browser remembers the pick and the
// user's mode, which the server stores here (tb-theme-remember: a name, a
// mode, or both) and asks for on load (tb-theme-saved: sent back as the
// given input, {theme, mode}). Shiny keeps nothing in the browser itself.
const THEME_KEY = 'targetsboard.theme';
const MODE_KEY = 'targetsboard.mode';

function storage(fn) {
  try { return fn(window.localStorage); } catch (e) { return null; }
}

// The Control Panel, open or collapsed to its icon rail (#403): the
// browser remembers it, per viewer, from a tablet's width up (a phone
// keeps bslib's overlay, closed at first). bslib's own toggle does the
// collapsing; the rail's status dot clicks it to open the panel.
const SIDEBAR_KEY = 'targetsboard.sidebar';
const PANEL = '.bslib-page-sidebar > .bslib-sidebar-layout';
const railWide = () => window.matchMedia('(min-width: 576px)').matches;

document.addEventListener('click', (event) => {
  const toggle = event.target.closest(`${PANEL} > .collapse-toggle`);
  if (toggle) {
    // bslib switches the class in its own click handler: read it after.
    setTimeout(() => {
      if (!railWide()) return;
      const collapsed = toggle.parentElement.classList.contains('sidebar-collapsed');
      storage((s) => s.setItem(SIDEBAR_KEY, collapsed ? 'collapsed' : 'open'));
    });
    return;
  }
  if (event.target.closest(`${PANEL}.sidebar-collapsed .tb-run-summary`)) {
    document.querySelector(`${PANEL} > .collapse-toggle`)?.click();
  }
});

// targetsboard.sidebar, set in R, starts it its way instead (#636).
function restoreSidebar() {
  const wanted = window.tbStart?.sidebar ?? storage((s) => s.getItem(SIDEBAR_KEY));
  if (!railWide() || wanted !== 'collapsed') return;
  const layout = document.querySelector(PANEL);
  if (layout && !layout.classList.contains('sidebar-collapsed')) {
    layout.querySelector(':scope > .collapse-toggle')?.click();
  }
}

// A theme set while the page is open (session$setCurrentTheme()) appends
// its CSS to <head>, after ours. Some of our rules win by coming after
// Bootstrap's (index.css: the body's font, --bslib-spacer, the main area's
// padding), so ours go last again, in order, as on load.
const THEME_CSS = /(bootstrap(\.min)?|components|shiny-sass|bslib-component-css(\.min)?)\.css/;

function oursLast() {
  const sheets = [...document.head.querySelectorAll('link[rel="stylesheet"], style')];
  sheets
    .filter((el) => !(el.href && (el.href.includes('restyle=') || THEME_CSS.test(el.href))))
    .forEach(moveLast);
}

// A moved <style> is parsed again from its text. Rules added by insertRule()
// (reactable's emotion styles: its table theme) aren't in the text: put them
// back, or the theme's row lines go reactable's near-white (#355).
function moveLast(el) {
  const rules = el.tagName === 'STYLE' && el.sheet ? [...el.sheet.cssRules].map((r) => r.cssText) : [];
  document.head.appendChild(el);
  const sheet = el.sheet;
  if (!sheet || sheet.cssRules.length >= rules.length) return;
  while (sheet.cssRules.length) sheet.deleteRule(0);
  rules.forEach((r, i) => sheet.insertRule(r, i));
}

// Shiny removes a theme's old CSS once the new has loaded, but two picks
// close together can leave the older one: its rules (a preset's canvas)
// would still apply. Once a theme's file loads, any older one of the same
// dependency (its folder) goes.
function restyleStamp(link) {
  return Number(new URL(link.href).searchParams.get('restyle')) || 0;
}

function folder(link) {
  const path = new URL(link.href).pathname;
  return path.slice(0, path.lastIndexOf('/'));
}

function dropStale(link) {
  document.head.querySelectorAll('link[rel="stylesheet"]').forEach((el) => {
    if (el !== link && folder(el) === folder(link) && restyleStamp(el) < restyleStamp(link)) el.remove();
  });
}

new MutationObserver((records) => {
  const added = records.flatMap((r) => [...r.addedNodes]).filter(
    (n) => n.tagName === 'LINK' && n.href.includes('restyle=')
  );
  if (!added.length) return;
  added.forEach((link) => link.addEventListener('load', () => dropStale(link), { once: true }));
  oursLast();
}).observe(document.head, { childList: true });

// The search box (R/mod_search.R, #381): a selectize whose options are the
// server's hits. Typing sends the query; the server answers with
// tb-search-hits, which replace the options as they are: the box's own
// filter is off. A pick goes as an event; the query stays, and the next
// target's hit becomes the active one, so Enter steps through the matches.
const searchSpec = () => document.querySelector('[data-tb-search]')?.dataset;
const searchBox = () => document.getElementById(searchSpec()?.tbSearch ?? '')?.selectize;

function setUpSearch(box, spec) {
  if (box._tbSearch) return;
  box._tbSearch = true;
  box.settings.score = () => () => 1;
  // The target, a badge for where it matched (its full field as the
  // tooltip: "function clean_rows"), the snippet, and "+N" for where else.
  box.settings.render.option = (item, escape) => {
    const also = item.also ? item.also.split(', ') : [];
    const more = also.length
      ? `<span class="tb-search-more" title="Also in: ${escape(item.also)}">+${also.length}</span>`
      : '';
    return `<div class="tb-search-hit"><span class="tb-search-name">${escape(item.name)}</span>` +
      `<span class="badge rounded-pill text-body-secondary bg-body-tertiary border tb-search-field" title="${escape(item.field)}">` +
      `${escape(item.field.split(' ')[0])}</span>` +
      `<span class="tb-search-where">${escape(item.snippet)}</span>${more}</div>`;
  };
  let query = '';
  box.on('type', (typed) => {
    query = typed;
    send(spec.tbQuery, typed);
  });
  box.on('item_add', (value) => {
    const name = value.split('\n')[0];
    send(spec.tbPicked, name);
    box.clear(true);
    box.setTextboxValue(query);
    box.refreshOptions(true);
    const hits = box.$dropdown_content.find('[data-selectable]').toArray();
    const at = hits.findIndex((hit) => hit.dataset.value === value);
    const next = hits.slice(at + 1).concat(hits.slice(0, at + 1)).find((hit) => hit.dataset.value.split('\n')[0] !== name);
    if (next) box.setActiveOption(window.jQuery(next));
  });
  // Leaving the box ends the search: the graph comes back whole.
  box.on('blur', () => send(spec.tbQuery, ''));
}

window.jQuery(document).on('shiny:bound', (event) => {
  const spec = searchSpec();
  if (spec && event.target.id === spec.tbSearch && event.target.selectize) setUpSearch(event.target.selectize, spec);
});

// / (not while typing elsewhere) or Ctrl+F jumps to the search box.
document.addEventListener('keydown', (event) => {
  const box = searchBox();
  if (!box || event.altKey) return;
  const typing = event.target.closest?.('input, textarea, select, [contenteditable="true"]');
  const slash = event.key === '/' && !typing && !event.ctrlKey && !event.metaKey;
  const find = event.key === 'f' && (event.ctrlKey || event.metaKey) && !event.shiftKey;
  if (!slash && !find) return;
  event.preventDefault();
  box.focus();
});

window.jQuery(document).on('shiny:connected', () => {
  window.Shiny.addCustomMessageHandler('tb-search-hits', ({ id, hits }) => {
    const box = document.getElementById(id)?.selectize;
    if (!box) return;
    box.clearOptions();
    (hits ?? []).forEach((hit) => box.addOption(hit));
    box.refreshOptions(box.isFocused);
  });
});

window.jQuery(document).on('shiny:connected', () => {
  // A control Shiny can't disable from the server, such as a select: with
  // the reason as its box's tooltip (the Project field, R/projects.R).
  window.Shiny.addCustomMessageHandler('tb-disable', ({ id, disabled, title }) => {
    const el = document.getElementById(id);
    if (!el) return;
    el.disabled = disabled;
    const box = el.closest('.tb-project') || el;
    if (title) box.title = title;
    else box.removeAttribute('title');
  });
  // The run summary's numbers, in place (R/mod_run_summary.R): its block is
  // drawn again only when its shape changes, so nothing blinks or restarts.
  window.Shiny.addCustomMessageHandler('tb-run-summary', ({ id, counts, bar, done, total, elapsed, left }) => {
    const root = document.getElementById(id);
    if (!root) return;
    Object.entries(counts).forEach(([key, n]) => {
      const count = root.querySelector(`[data-count="${key}"]`);
      if (!count) return;
      count.querySelector('b').textContent = n;
      if (count.dataset.activeClass) count.classList.toggle(count.dataset.activeClass, n > 0);
    });
    const progress = root.querySelector('.tb-run-bar');
    if (progress) {
      Object.entries(bar).forEach(([part, width]) => {
        const span = progress.querySelector(`.tb-run-bar-${part}`);
        if (span) span.style.width = `${width}%`;
      });
      progress.setAttribute('aria-valuenow', done);
      progress.setAttribute('aria-valuemax', total);
    }
    const clock = root.querySelector('.tb-run-elapsed');
    if (clock && elapsed) clock.textContent = elapsed;
    const timeLeft = root.querySelector('.tb-run-left');
    if (timeLeft && left) timeLeft.textContent = left;
  });
  window.Shiny.addCustomMessageHandler('tb-theme-remember', ({ name, mode }) => {
    if (name) storage((s) => s.setItem(THEME_KEY, name));
    if (mode) storage((s) => s.setItem(MODE_KEY, mode));
  });
  restoreSidebar();
  window.Shiny.addCustomMessageHandler('tb-theme-saved', ({ input }) => {
    const theme = storage((s) => s.getItem(THEME_KEY));
    const mode = storage((s) => s.getItem(MODE_KEY));
    if (theme || mode) window.Shiny.setInputValue(input, { theme, mode });
  });
});
