import React, { createContext, useContext } from 'react';
import { NodeToolbar, Position, useStore } from '@xyflow/react';
import { headerClearance } from './FamilyBoxes';

const zoomOf = (s) => s.transform[2];

// A toolbar above targets; above their family box's header too when it's
// right there (#610), at a distance that follows the zoom. Only that one
// reads the zoom: the others don't draw again on every zoom frame (#352).
const ClearOfHeader = (props) => {
  const zoom = useStore(zoomOf);
  return <NodeToolbar isVisible position={Position.Top} offset={headerClearance(zoom)} {...props} />;
};
const TopToolbar = ({ clearHeader = false, ...props }) =>
  clearHeader ? <ClearOfHeader {...props} /> : <NodeToolbar isVisible position={Position.Top} {...props} />;

// What every node needs to draw the toolbar of the focused target: which one
// is focused (null while a group is selected: the group has its own
// toolbar), the toolbar's actions ([{id, label}]) and what to do with one;
// and the unfolded pattern's branches (#147), with what a click on one does.
export const NodeActionsContext = createContext({
  focusId: null,
  actions: [],
  onAction: () => {},
  unfold: null,
  onBranch: () => {},
  queued: new Set(),
});

// A group action's label, with `{n}` as the number of targets: "1 target",
// not "1 targets".
export const groupLabel = (label, n) =>
  (n === 1 ? label.replace(/\{n\} (\w+)s\b/g, '1 $1') : label).replace(/\{n\}/g, String(n));

// Functions and globals (targets_only = FALSE) are drawn with the targets,
// but aren't targets: no run counts, no Run or Invalidate (#305).
export const isTarget = (node) => !['function', 'object'].includes(node?.data?.target_type);
const TARGET_ACTIONS = ['run', 'invalidate'];

// An action's label on nodes: Run and Invalidate count only the targets
// among them, `targetIds` (#353). Run on targets all in the run queue takes
// them out of it, and says so (#106).
export const actionLabel = (action, ids, queued, targetIds = ids) => {
  const counted = TARGET_ACTIONS.includes(action.id) ? targetIds : ids;
  const label = ids.length > 1 ? groupLabel(action.label, counted.length) : action.label;
  return action.id === 'run' && counted.length > 0 && counted.every((id) => queued?.has(id)) ? 'Unqueue' : label;
};

// The ids of the targets among `nodes`.
export const targetIds = (nodes) => nodes.filter(isTarget).map((node) => node.id);
// The actions a menu or a toolbar offers on `nodes`: Run and Invalidate
// only when one of them is a target.
export const actionsOn = (actions, nodes) =>
  nodes.some(isTarget) ? actions : actions.filter((action) => !TARGET_ACTIONS.includes(action.id));

// Buttons over the focused target. Shown only when there are actions.
// A pattern's toolbar also unfolds it into its branches, or folds it.
export const FocusedNodeToolbar = ({ id, pattern = false, target = true }) => {
  const { focusId, actions: all, onAction, unfold, queued, underHeader } = useContext(NodeActionsContext);
  const actions = target ? all : actionsOn(all, []);
  // Mounted on the focused target only: a NodeToolbar follows the viewport
  // even hidden, so one per target re-rendered them all on each pan (#352).
  if (!actions.length || focusId !== id) return null;
  return (
    <TopToolbar clearHeader={!!underHeader?.has(id)} className="tb-node-toolbar">
      {actions.map((action) => (
        <button key={action.id} data-action={action.id} onClick={() => onAction(action.id, id, [id])}>
          {actionLabel(action, [id], queued)}
        </button>
      ))}
      {pattern && (
        <button data-action="unfold" onClick={() => onAction('unfold', id, [id])}>
          {unfold?.pattern === id ? 'Fold' : 'Branches'}
        </button>
      )}
    </TopToolbar>
  );
};

// The unfolded pattern's branches, under it: a small node each, in its
// status's colours, failing ones first; past the cap, how many more (#147).
// Each reads as its input when that's short (#479), else as its number.
// Faded while another target is focused (#525).
export const UnfoldedBranches = ({ id }) => {
  const { focusId, unfold, onBranch } = useContext(NodeActionsContext);
  if (unfold?.pattern !== id) return null;
  const branches = unfold.branches ?? [];
  return (
    <NodeToolbar isVisible position={Position.Bottom} className={focusId && focusId !== id ? 'tb-branches tb-branches-faded' : 'tb-branches'}>
      {branches.length === 0 && <span className="tb-branches-none">No branches built yet</span>}
      {branches.map((b) => (
        <button
          key={b.name}
          type="button"
          className={`tb-branch tb-status-${b.status}`}
          data-branch={b.name}
          title={`${b.label ? `${b.label}: ` : ''}${b.name} (branch ${b.position}): ${b.status}`}
          onClick={() => onBranch(id, b.position)}
        >
          {b.label ?? b.position}
        </button>
      ))}
      {unfold.more > 0 && <span className="tb-branches-more">+{unfold.more} more</span>}
      {unfold.pending && branches.length > 0 && (
        <span className="tb-branches-pending">Labels once the script is read...</span>
      )}
    </NodeToolbar>
  );
};

// Buttons over a selected group of targets, centred over all of them.
// `node` is the one the action is reported on: the focused target, if in
// the group.
// `at`: the nodes it sits over, a folded family's node for its targets (#606).
export const GroupToolbar = ({ ids, at = ids, targets, node, actions, onAction, queued, underHeader = false }) => {
  if (!ids || !actions.length) return null;
  return (
    <TopToolbar clearHeader={underHeader} nodeId={at} className="tb-node-toolbar tb-group-toolbar">
      {actions.map((action) => (
        <button key={action.id} data-action={action.id} onClick={() => onAction(action.id, node, ids)}>
          {actionLabel(action, ids, queued, targets)}
        </button>
      ))}
    </TopToolbar>
  );
};
