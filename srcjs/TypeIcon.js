import React from 'react';

// An icon for every node, by its kind, in a tinted tile at the node's left
// (#384): thin-stroke line icons in the node's text colour, drawn for the
// board (no icon font, no new dependency). A plain target has its own, a
// target mark. Each shape is a constant of this file, never data.
const ICONS = {
  target: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4"/><circle cx="12" cy="12" r="0.75"/>',
  pattern: '<circle cx="12" cy="5" r="2"/><path d="M12 7v4M5 11h14M5 11v4M12 11v4M19 11v4"/><circle cx="5" cy="17.5" r="2"/><circle cx="12" cy="17.5" r="2"/><circle cx="19" cy="17.5" r="2"/>',
  file: '<path d="M7 3h7l4 4v14H7z"/><path d="M14 3v4h4"/>',
  report: '<path d="M7 3h7l4 4v14H7z"/><path d="M14 3v4h4M10 12h5M10 15h5M10 18h3"/>',
  format: '<ellipse cx="12" cy="6" rx="7" ry="3"/><path d="M5 6v12c0 1.7 3.1 3 7 3s7-1.3 7-3V6M5 12c0 1.7 3.1 3 7 3s7-1.3 7-3"/>',
  rep: '<path d="M12 4l8 4-8 4-8-4z"/><path d="M4 12l8 4 8-4M4 16l8 4 8-4"/>',
  url: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
  group: '<rect x="4" y="4" width="16" height="4" rx="1"/><rect x="4" y="10" width="16" height="4" rx="1"/><rect x="4" y="16" width="16" height="4" rx="1"/>',
  function: '<path d="M9 4c-2 0-3 1-3 3v2c0 1.5-1 3-2 3 1 0 2 1.5 2 3v2c0 2 1 3 3 3M15 4c2 0 3 1 3 3v2c0 1.5 1 3 2 3-1 0-2 1.5-2 3v2c0 2-1 3-3 3"/>',
  object: '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z"/><path d="M4 7.5l8 4.5 8-4.5M12 12v9"/>',
  // Stan targets by their role (#443): a posterior's curve for a fit, in a
  // file for the model; the draws, the summary table, the sampler's pulse.
  'stan-fit': '<path d="M3 19h18"/><path d="M4 19c3.5 0 4.5-12 8-12s4.5 12 8 12"/>',
  'stan-model': '<path d="M7 3h7l4 4v14H7z"/><path d="M14 3v4h4"/><path d="M9 18c1.4 0 2-5 3.5-5s2.1 5 3.5 5"/>',
  'stan-data': '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z"/><path d="M4 7.5l8 4.5 8-4.5M12 12v9"/>',
  'stan-draws': '<circle cx="6" cy="16" r="1.3"/><circle cx="9" cy="11" r="1.3"/><circle cx="12" cy="7" r="1.3"/><circle cx="13" cy="13" r="1.3"/><circle cx="16" cy="9" r="1.3"/><circle cx="18" cy="15" r="1.3"/><circle cx="10" cy="17" r="1.3"/>',
  'stan-summary': '<rect x="4" y="5" width="16" height="14" rx="1"/><path d="M4 10h16M4 14.5h16M10 5v14"/>',
  'stan-diagnostics': '<path d="M3 12h4l2-5 4 10 2-5h6"/>',
  'stan-reps': '<path d="M12 4l8 4-8 4-8-4z"/><path d="M4 12l8 4 8-4M4 16l8 4 8-4"/>',
};

const TITLES = {
  target: 'Target',
  pattern: 'Pattern: dynamic branching',
  file: 'File target (format = "file")',
  quarto: 'Quarto report',
  rmarkdown: 'R Markdown report',
  function: 'Function',
  object: 'Global object',
  rep: 'Batched replications (tar_rep())',
  url: 'URL (format = "url")',
  group: 'Grouped data (iteration = "group")',
  'stan-fit': 'Stan fit (stantargets)',
  'stan-model': 'Stan model (stantargets)',
  'stan-data': 'Stan data (stantargets)',
  'stan-draws': 'Stan posterior draws (stantargets)',
  'stan-summary': 'Stan summary (stantargets)',
  'stan-diagnostics': 'Stan sampler diagnostics (stantargets)',
  'stan-reps': 'Stan rep study (stantargets)',
};

// A Stan target's role (target_kinds()'s "stan:<role>:<format>") by icon.
const STAN_ICONS = {
  model: 'stan-model', data: 'stan-data', batch: 'stan-data', draws: 'stan-draws',
  summary: 'stan-summary', diagnostics: 'stan-diagnostics', reps: 'stan-reps', results: 'stan-reps',
};

// The kind a target shows: a report first (a rendered document, even
// branched), then batched replications (a pattern too), a pattern, a file,
// a URL, grouped data, a storage format, a function or an object; a plain
// target has none. `type` is tar_visnetwork()'s; `kind` comes from the
// target's definition (target_kinds()): "format:qs" shows as 'format'.
export const targetKind = (type, kind) => {
  if (kind?.startsWith('stan:')) {
    const role = kind.split(':')[1];
    return role.startsWith('fit_') ? 'stan-fit' : (STAN_ICONS[role] ?? null);
  }
  if (kind === 'quarto' || kind === 'rmarkdown' || kind === 'rep') return kind;
  if (type === 'pattern') return 'pattern';
  if (kind === 'file' || kind === 'url' || kind === 'group') return kind;
  if (kind?.startsWith('format:')) return 'format';
  if (type === 'function' || type === 'object') return type;
  return null;
};

// What a node's subtitle names first (#384): how it is stored, or what it
// is when not a target. `raw` is target_kinds()'s; a plain target has none,
// so targets' default, rds.
export const nodeFormat = (type, raw) => {
  if (type === 'function') return 'function';
  if (type === 'object') return 'global';
  if (raw?.startsWith('format:')) return raw.slice('format:'.length);
  if (raw?.startsWith('stan:')) return raw.split(':')[2] || 'rds';
  if (raw === 'file' || raw === 'quarto' || raw === 'rmarkdown') return 'file';
  if (raw === 'url') return 'url';
  return 'rds';
};

// `kind`: targetKind()'s, null for a plain target. `raw`: target_kinds()'s,
// for the format's name.
const TypeIcon = ({ kind, raw }) => {
  const shown = kind || 'target';
  const shape = ICONS[shown === 'quarto' || shown === 'rmarkdown' ? 'report' : shown];
  const format = raw?.slice('format:'.length);
  const title = shown === 'format' ? (format === 'custom' ? 'Custom storage format (tar_format())' : `Stored as ${format}`) : TITLES[shown];
  return (
    <span className="tb-type-icon" data-kind={shown} title={title}>
      <svg
        viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" strokeWidth="1.5"
        strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"
        dangerouslySetInnerHTML={{ __html: shape }}
      />
    </span>
  );
};

export default TypeIcon;
