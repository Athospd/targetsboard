// tar_map() families on the canvas (#113): a labelled box around each
// family's targets, and its button folds the family into one node. R names
// each target's family (add_families()); the box follows the targets as
// they move, drawn over the canvas, so the layout and the saved positions
// never know about it.
import { useMemo } from 'react';
import { ViewportPortal, useStore } from '@xyflow/react';

const zoomOf = (s) => s.transform[2];

const PAD = 10; // between the box and its targets
// A folded family's node takes the status its targets would worry most about.
const WORST = ['errored', 'running', 'outdated', 'uptodate'];

// A tar_map() family (R's add_families()), else a stantargets call (#443).
export const familyOf = (node) => {
  const family = node.data?.family ?? node.data?.call;
  return typeof family === 'string' ? family : null;
};

// What a folded family folds into: one node per family, or, for a
// stantargets call, one per Stan model (#443); what a call's models share
// (its data, batches, combined results) stays as it is.
export const foldGroup = (n) => {
  const family = familyOf(n);
  if (!n.data?.call || n.data?.family) return family;
  return n.data.model ? `${family} ${n.data.model}` : null;
};

// The graph as shown with the families in `folded` folded: each group into
// its first target, which stands in for all of them, with their edges and
// their worst status; the others hidden.
export const foldFamilies = (nodes, edges, folded) => {
  if (!folded.size) return { nodes, edges };
  const members = new Map();
  nodes.forEach((n) => {
    const family = familyOf(n);
    const group = foldGroup(n);
    if (!family || !folded.has(family) || !group) return;
    if (!members.has(group)) members.set(group, []);
    members.get(group).push(n);
  });
  const standIn = new Map();
  members.forEach((list) => list.forEach((n) => standIn.set(n.id, list[0].id)));

  const shown = nodes.map((n) => {
    const stand = standIn.get(n.id);
    if (!stand) return n;
    if (stand !== n.id) return { ...n, hidden: true };
    const list = members.get(foldGroup(n));
    const type = WORST.find((status) => list.some((m) => m.type === status)) ?? n.type;
    // A Stan model's node says its model: its call's box says the rest.
    const name = n.data?.call && !n.data?.family ? n.data.model : foldGroup(n);
    const ids = list.map((m) => m.id);
    return { ...n, type, data: { ...n.data, label: `${name} (${list.length})`, folded: list.length, foldedAs: name, members: ids } };
  });

  const seen = new Set();
  const shownEdges = [];
  edges.forEach((e) => {
    const source = standIn.get(e.source) ?? e.source;
    const target = standIn.get(e.target) ?? e.target;
    if (source === target || seen.has(`${source}|${target}`)) return;
    seen.add(`${source}|${target}`);
    shownEdges.push(source === e.source && target === e.target ? e : { ...e, id: `${source}->${target}`, source, target });
  });
  return { nodes: shown, edges: shownEdges };
};

// A folded node stands for its targets (#606): its id (its first target's)
// to all of theirs.
export const foldedMembers = (nodes) =>
  new Map(nodes.filter((n) => !n.hidden && n.data?.members).map((n) => [n.id, n.data.members]));
// Each folded target to the node it is folded into.
export const standIns = (members) => {
  const out = new Map();
  members.forEach((ids, stand) => ids.forEach((id) => out.set(id, stand)));
  return out;
};
// Ids as the commands take them: a folded node is all its targets, once.
export const expandFolded = (ids, members) => [...new Set(ids.flatMap((id) => members.get(id) ?? [id]))];

// Fold or unfold the families of a selection at once (#661): the widget's
// own actions, each from the folded families to the new ones.
export const FOLD_ACTIONS = {
  fold_families: (folded, families) => new Set([...folded, ...families]),
  unfold_families: (folded, families) => new Set([...folded].filter((f) => !families.has(f))),
};
// Fold only when one of `nodes`' families is open, unfold when one is folded.
export const foldActionsOn = (actions, nodes, folded) => {
  const families = nodes.map(familyOf).filter(Boolean);
  const can = {
    fold_families: families.some((f) => !folded.has(f)),
    unfold_families: families.some((f) => folded.has(f)),
  };
  return actions.filter((action) => can[action.id] ?? true);
};

// React Flow's NodeToolbar: this far above its targets, in screen pixels.
const TOOLBAR_OFFSET = 10;

// Each family's box, around its shown targets, in the canvas' coordinates.
// A toolbar shown over targets of one family is part of them (#610): their
// box takes it in, so its header sits above the toolbar, not under it.
// `toolbar`: `{ids, width, height, zoom}`, its targets and its size on
// screen, or null.
export const familyBoxes = (nodes, toolbar = null) => {
  const boxes = new Map();
  nodes.forEach((n) => {
    const family = familyOf(n);
    const { width, height } = n.measured ?? {};
    if (!family || n.hidden || !width || !height || !n.position) return;
    const box = boxes.get(family) ?? { family, x0: Infinity, y0: Infinity, x1: -Infinity, y1: -Infinity, folded: 0 };
    box.x0 = Math.min(box.x0, n.position.x);
    box.y0 = Math.min(box.y0, n.position.y);
    box.x1 = Math.max(box.x1, n.position.x + width);
    box.y1 = Math.max(box.y1, n.position.y + height);
    box.folded = Math.max(box.folded, n.data?.folded ?? 0);
    boxes.set(family, box);
  });
  const owners = toolbar?.ids?.length ? nodes.filter((n) => toolbar.ids.includes(n.id) && !n.hidden && n.position && n.measured) : [];
  const families = new Set(owners.map(familyOf));
  const box = owners.length && families.size === 1 ? boxes.get(familyOf(owners[0])) : null;
  if (box && toolbar.zoom > 0) {
    // Centred over its targets, as NodeToolbar places it; sized on screen.
    const left = Math.min(...owners.map((n) => n.position.x));
    const right = Math.max(...owners.map((n) => n.position.x + n.measured.width));
    const top = Math.min(...owners.map((n) => n.position.y));
    const width = toolbar.width / toolbar.zoom;
    box.x0 = Math.min(box.x0, (left + right) / 2 - width / 2);
    box.x1 = Math.max(box.x1, (left + right) / 2 + width / 2);
    box.y0 = Math.min(box.y0, top - (toolbar.height + TOOLBAR_OFFSET) / toolbar.zoom);
  }
  return [...boxes.values()];
};

export default function FamilyBoxes({ nodes, onToggle, toolbar = null }) {
  // The boxes alone follow the zoom, for a toolbar's size on screen.
  const zoom = useStore(zoomOf);
  const boxes = useMemo(() => familyBoxes(nodes, toolbar && { ...toolbar, zoom }), [nodes, toolbar, zoom]);
  if (!boxes.length) return null;
  return (
    <ViewportPortal>
      {boxes.map((b) => (
        <div
          key={b.family}
          className={`tb-family${b.folded ? ' tb-family-folded' : ''}`}
          style={{
            transform: `translate(${b.x0 - PAD}px, ${b.y0 - PAD}px)`,
            width: b.x1 - b.x0 + 2 * PAD,
            height: b.y1 - b.y0 + 2 * PAD,
          }}
        >
          <div className="tb-family-header">
            <span className="tb-family-label">{b.family}</span>
            <button
              type="button"
              className="tb-family-toggle nodrag nopan"
              aria-expanded={!b.folded}
              title={b.folded ? `Unfold ${b.family}'s ${b.folded} targets` : `Fold ${b.family} into one node`}
              onClick={() => onToggle(b.family)}
            >
              {b.folded ? '+' : '−'}
            </button>
          </div>
        </div>
      ))}
    </ViewportPortal>
  );
}
