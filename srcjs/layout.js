import { familyOf, foldFamilies, foldedMembers, standIns } from './FamilyBoxes';

// A layered layout for the pipeline graph, after the one tar_visnetwork()
// gets from vis.js: each target sits in the column of its level, and each
// column is stacked compactly and centred. Dagre spread dense pipelines (every
// target of a layer feeding every target of the next) into a wide diamond,
// because its coordinate step aligns targets with their median neighbours.

const LEVEL_GAP = 60;  // between columns, beyond the widest target
export const SIBLING_GAP = 20; // between targets of one column
const SWEEPS = 8;       // ordering passes to reduce edge crossings

// The level of each target: targets' own `level` when every target has one,
// else the longest path from a target with no dependencies.
const levelsOf = (nodes, edges) => {
  const given = new Map(nodes.map((n) => [n.id, Number(n.data?.level)]));
  if ([...given.values()].every((l) => Number.isFinite(l))) return given;

  const ids = new Set(nodes.map((n) => n.id));
  const parents = new Map(nodes.map((n) => [n.id, []]));
  edges.forEach((e) => {
    if (ids.has(e.source) && ids.has(e.target)) parents.get(e.target).push(e.source);
  });
  const level = new Map();
  const visiting = new Set();
  const visit = (id) => {
    if (level.has(id)) return level.get(id);
    if (visiting.has(id)) return 1; // a cycle: should not happen in a DAG
    visiting.add(id);
    const l = 1 + Math.max(0, ...parents.get(id).map(visit));
    visiting.delete(id);
    level.set(id, l);
    return l;
  };
  nodes.forEach((n) => visit(n.id));
  return level;
};

// Order the targets within each column to reduce edge crossings: alternately
// sort each column by the mean position of its neighbours in the columns
// before it, then after it (the barycenter heuristic).
const orderColumns = (columns, edges) => {
  const position = new Map();
  const renumber = () => columns.forEach((col) => col.forEach((id, i) => position.set(id, i / Math.max(1, col.length - 1))));
  renumber();

  const neighbours = new Map();
  const add = (a, b) => {
    if (!neighbours.has(a)) neighbours.set(a, []);
    neighbours.get(a).push(b);
  };
  edges.forEach((e) => { add(e.source, e.target); add(e.target, e.source); });

  const columnOf = new Map();
  columns.forEach((col, c) => col.forEach((id) => columnOf.set(id, c)));

  const sortColumn = (c, fromBefore) => {
    const score = new Map(columns[c].map((id) => {
      const near = (neighbours.get(id) ?? []).filter((n) =>
        fromBefore ? columnOf.get(n) < c : columnOf.get(n) > c);
      const mean = near.length
        ? near.reduce((sum, n) => sum + position.get(n), 0) / near.length
        : position.get(id); // no neighbour that side: keep its place
      return [id, mean];
    }));
    // Stable: ties keep their current order.
    columns[c] = columns[c]
      .map((id, i) => [id, i])
      .sort((a, b) => score.get(a[0]) - score.get(b[0]) || a[1] - b[1])
      .map(([id]) => id);
    columns[c].forEach((id, i) => position.set(id, i / Math.max(1, columns[c].length - 1)));
  };

  for (let sweep = 0; sweep < SWEEPS; sweep++) {
    if (sweep % 2 === 0) for (let c = 1; c < columns.length; c++) sortColumn(c, true);
    else for (let c = columns.length - 2; c >= 0; c--) sortColumn(c, false);
  }
  return columns;
};

// Where each target sits across the flow, when family boxes (FamilyBoxes.js)
// could meet (#507): each family's box spans its first to its last column,
// so families whose spans overlap get bands of their own, shared by those
// columns; families in columns apart share one. Bands follow their members'
// mean place after the sweeps; the targets in no family fill the stretches
// between them, each column centred in its stretch. A column no box spans
// is centred on its own, as without families. Null when there are none.
const FAMILY_GAP = 40; // above a band: its box's padding and header
const familyBands = (columns, byId, extent) => {
  const family = (id) => (byId.has(id) ? familyOf(byId.get(id)) : null);
  const place = new Map();
  const columnOf = new Map();
  columns.forEach((col, c) => col.forEach((id, i) => { place.set(id, (i + 0.5) / col.length); columnOf.set(id, c); }));
  const members = new Map();
  columns.flat().forEach((id) => {
    const f = family(id);
    if (f) members.set(f, [...(members.get(f) ?? []), id]);
  });
  if (!members.size) return null;
  const mean = (ids) => ids.reduce((sum, id) => sum + place.get(id), 0) / ids.length;
  const span = (ids) => [Math.min(...ids.map((id) => columnOf.get(id))), Math.max(...ids.map((id) => columnOf.get(id)))];

  // Families in order, each joining the last band unless its span meets one there.
  const bands = [];
  [...members.keys()].sort((a, b) => mean(members.get(a)) - mean(members.get(b))).forEach((f) => {
    const [lo, hi] = span(members.get(f));
    const last = bands[bands.length - 1];
    if (last && last.spans.every(([l, h]) => hi < l || lo > h)) {
      last.ids.push(...members.get(f));
      last.spans.push([lo, hi]);
    } else bands.push({ ids: [...members.get(f)], spans: [[lo, hi]] });
  });
  const spanned = (c) => bands.some((b) => b.spans.some(([lo, hi]) => c >= lo && c <= hi));
  const bandOf = new Map();
  bands.forEach((b, i) => b.ids.forEach((id) => bandOf.set(id, i)));
  const ranks = bands.map((b) => mean(b.ids));

  // The blocks, in order: the loners before the first band, the band, the
  // loners after it...; each a list of ids per column.
  const blockOf = (id) => (bandOf.has(id) ? 2 * bandOf.get(id) + 1 : 2 * ranks.filter((r) => r < place.get(id)).length);
  const blocks = Array.from({ length: 2 * bands.length + 1 }, () => columns.map(() => []));
  columns.forEach((col, c) => { if (spanned(c)) col.forEach((id) => blocks[blockOf(id)][c].push(id)); });
  const stack = (ids) => ids.reduce((sum, id) => sum + extent(id), 0) + SIBLING_GAP * Math.max(0, ids.length - 1);

  const across = new Map();
  let cursor = 0;
  let first = true;
  blocks.forEach((block, b) => {
    const height = Math.max(...block.map(stack));
    if (height <= 0) return;
    if (!first) cursor += b % 2 === 1 ? FAMILY_GAP : SIBLING_GAP;
    first = false;
    block.forEach((ids) => {
      let at = cursor + (height - stack(ids)) / 2; // centred in its stretch
      ids.forEach((id) => { across.set(id, at); at += extent(id) + SIBLING_GAP; });
    });
    cursor += height;
  });
  across.forEach((at, id) => across.set(id, at - cursor / 2)); // centred on the flow's axis
  return across;
};

// Lay out the whole graph. `direction` is 'LR' (columns left to right) or
// 'TB' (rows top to bottom). Nodes need their measured size; one not
// measured (off screen, when only visible targets are rendered) takes the
// size of one that is: all targets have the same width.
export const layoutGraph = (nodes, edges, { direction = 'LR' } = {}) => {
  nodes = Array.isArray(nodes) ? nodes : [];
  edges = Array.isArray(edges) ? edges : [];
  const horizontal = direction === 'LR';
  const known = nodes.find((n) => n.measured?.width && n.measured?.height)?.measured;
  const fallback = { w: known?.width ?? 0, h: known?.height ?? 0 };
  const size = (n) =>
    n.measured?.width && n.measured?.height ? { w: n.measured.width, h: n.measured.height } : fallback;

  const level = levelsOf(nodes, edges);
  const levels = [...new Set(level.values())].sort((a, b) => a - b);
  const byLevel = new Map(levels.map((l) => [l, []]));
  nodes.forEach((n) => byLevel.get(level.get(n.id)).push(n.id)); // keeps R's order to start
  const byId = new Map(nodes.map((n) => [n.id, n]));
  const columns = orderColumns(levels.map((l) => byLevel.get(l)), edges);

  // Along the flow: one step per column, as wide as the widest target.
  const step = Math.max(0, ...nodes.map((n) => (horizontal ? size(n).w : size(n).h))) + LEVEL_GAP;
  const position = new Map();
  const extent = (id) => (horizontal ? size(byId.get(id)).h : size(byId.get(id)).w);
  const bands = familyBands(columns, byId, extent);
  columns.forEach((col, c) => {
    const total = col.reduce((sum, id) => sum + extent(id), 0) + SIBLING_GAP * (col.length - 1);
    let across = -total / 2; // centred on the flow's axis
    col.forEach((id) => {
      const along = c * step;
      const at = bands?.has(id) ? bands.get(id) : across; // a column no box spans: centred alone
      position.set(id, horizontal ? { x: along, y: at } : { x: at, y: along });
      across += extent(id) + SIBLING_GAP;
    });
  });

  return {
    nodes: nodes.map((node) => ({
      ...node,
      position: position.get(node.id),
      sourcePosition: horizontal ? 'right' : 'bottom',
      targetPosition: horizontal ? 'left' : 'top',
    })),
    edges,
  };
};

// Tidy with families folded (#662): lay out what is shown, so a folded
// family takes one target's room, not its old columns' and rows'. Its
// hidden targets move with its node, keeping their shape for an unfold.
export const layoutFolded = (nodes, edges, folded, options = {}) => {
  if (!folded?.size) return layoutGraph(nodes, edges, options).nodes;
  const view = foldFamilies(nodes, edges, folded);
  const laid = new Map(layoutGraph(view.nodes.filter((n) => !n.hidden), view.edges, options).nodes.map((n) => [n.id, n]));
  const standIn = standIns(foldedMembers(view.nodes));
  const before = new Map(nodes.map((n) => [n.id, n.position]));
  return nodes.map((n) => {
    const own = laid.get(n.id);
    if (own) return { ...n, position: own.position, sourcePosition: own.sourcePosition, targetPosition: own.targetPosition };
    const stand = laid.get(standIn.get(n.id));
    const from = before.get(standIn.get(n.id));
    if (!stand || !from || !n.position) return n;
    return {
      ...n,
      position: { x: n.position.x + stand.position.x - from.x, y: n.position.y + stand.position.y - from.y },
      sourcePosition: stand.sourcePosition,
      targetPosition: stand.targetPosition,
    };
  });
};

// A nudge, like ggplot2's geom_jitter() (#550): each of `ids` moves by a
// random amount in [-a, a] on `axis` ('x', 'y' or 'both'), where `a` is
// NUDGE_SHARE of a target's spacing on that axis (its size plus the sibling
// gap). A move that would make it overlap another target shrinks, by halves,
// to none at worst. `random` returns [0, 1): Math.random, or a test's.
export const NUDGE_SHARE = 0.15;
export const nudgeNodes = (nodes, ids, axis = 'both', random = Math.random) => {
  const moving = new Set(ids);
  const size = (n) => ({ w: n.measured?.width ?? 0, h: n.measured?.height ?? 0 });
  const reach = {
    x: axis === 'y' ? 0 : NUDGE_SHARE * (Math.max(0, ...nodes.map((n) => size(n).w)) + SIBLING_GAP),
    y: axis === 'x' ? 0 : NUDGE_SHARE * (Math.max(0, ...nodes.map((n) => size(n).h)) + SIBLING_GAP),
  };
  const boxes = new Map(nodes.map((n) => [n.id, { ...n.position, ...size(n) }]));
  const overlaps = (id, box) =>
    [...boxes].some(([other, t]) =>
      other !== id && box.x < t.x + t.w && t.x < box.x + box.w && box.y < t.y + t.h && t.y < box.y + box.h);
  const moved = new Map();
  nodes.forEach((n) => {
    if (!moving.has(n.id)) return;
    const box = boxes.get(n.id);
    const dx = (2 * random() - 1) * reach.x;
    const dy = (2 * random() - 1) * reach.y;
    for (const scale of [1, 0.5, 0.25, 0.125]) {
      const to = { ...box, x: box.x + scale * dx, y: box.y + scale * dy };
      if (!overlaps(n.id, to)) {
        boxes.set(n.id, to);
        moved.set(n.id, { x: to.x, y: to.y });
        return;
      }
    }
  });
  return nodes.map((n) => (moved.has(n.id) ? { ...n, position: moved.get(n.id) } : n));
};
