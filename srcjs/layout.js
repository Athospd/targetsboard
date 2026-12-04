import { familyOf } from './FamilyBoxes';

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

// Where each target sits across the flow, when the graph has families
// (#507): each family in a band of its own, shared by every column, so its
// box (FamilyBoxes.js) holds only its own targets. Families are ordered by
// their members' mean place after the sweeps; the targets in no family
// fill the stretches between the bands, stacked in each column as before.
// Null when there are no families: each column is then centred on its own.
const FAMILY_GAP = 50; // between a band and what's next: its box's padding and header
const familyBands = (columns, byId, extent) => {
  const family = (id) => (byId.has(id) ? familyOf(byId.get(id)) : null);
  const place = new Map();
  columns.forEach((col) => col.forEach((id, i) => place.set(id, (i + 0.5) / col.length)));
  const members = new Map();
  columns.flat().forEach((id) => {
    const f = family(id);
    if (f) members.set(f, [...(members.get(f) ?? []), id]);
  });
  if (!members.size) return null;
  const mean = (ids) => ids.reduce((sum, id) => sum + place.get(id), 0) / ids.length;
  const families = [...members.keys()].sort((a, b) => mean(members.get(a)) - mean(members.get(b)));
  const rank = new Map(families.map((f, i) => [f, i]));

  // The blocks, in order: the loners before the first family, the first
  // family, the loners after it, and so on; each a list of ids per column.
  const blockOf = (id) => {
    const f = family(id);
    if (f) return 2 * rank.get(f) + 1;
    return 2 * families.filter((g) => mean(members.get(g)) < place.get(id)).length;
  };
  const blocks = Array.from({ length: 2 * families.length + 1 }, () => columns.map(() => []));
  columns.forEach((col, c) => col.forEach((id) => blocks[blockOf(id)][c].push(id)));
  const stack = (ids) => ids.reduce((sum, id) => sum + extent(id), 0) + SIBLING_GAP * Math.max(0, ids.length - 1);

  const across = new Map();
  let cursor = 0;
  let previous = null; // the last block laid: a family's or not
  blocks.forEach((block, b) => {
    const height = Math.max(...block.map(stack));
    if (height <= 0) return;
    const isFamily = b % 2 === 1;
    if (previous !== null) cursor += isFamily || previous ? FAMILY_GAP : SIBLING_GAP;
    block.forEach((ids) => {
      let at = cursor;
      ids.forEach((id) => { across.set(id, at); at += extent(id) + SIBLING_GAP; });
    });
    cursor += height;
    previous = isFamily;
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
      const at = bands ? bands.get(id) : across;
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
