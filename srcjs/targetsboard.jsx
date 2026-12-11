import { reactShinyInput } from 'reactR';
import ReactDOM from 'react-dom';
import { useEffect, useLayoutEffect, useCallback, useMemo, useRef, useState } from 'react';
import {
  ReactFlow,
  ReactFlowProvider,
  MiniMap,
  Background,
  BackgroundVariant,
  Controls,
  ControlButton,
  Panel,
  getNodesBounds,
  applyNodeChanges,
  applyEdgeChanges,
  getIncomers,
  useReactFlow,
} from '@xyflow/react';
import { toPng, toSvg } from 'html-to-image';
import { copyText } from './clipboard';
import '@xyflow/react/dist/style.css';
import './targetsboardCustomCSS.css';
import LayoutButtons from './LayoutButtons';
import StatusLegend, { readCostsShown, writeCostsShown } from './StatusLegend';
import { layoutFolded, nudgeNodes } from './layout';
import {
  rNames, handlePositions, placeNewNodes, anyOutsideView, upstreamOf, downstreamOf, lineageOf, neighboursOf,
} from './graph';
import { NodeActionsContext, GroupToolbar, actionLabel, actionsOn, targetIds } from './NodeActions';

import BaseNode from './BaseNode';
import FamilyBoxes, {
  foldFamilies, foldGroup, familyOf, foldedMembers, standIns, expandFolded, FOLD_ACTIONS, foldActionsOn,
} from './FamilyBoxes';

// One node component per status the board shows. Defined at module scope: a
// new object on every render makes React Flow re-mount all nodes (and warn
// about it).
const STATUSES = ['uptodate', 'outdated', 'errored', 'running'];
const nodeTypes = Object.fromEntries(
  STATUSES.map((status) => [status, (props) => <BaseNode {...props} status={status} />]),
);

// A status's colour: its token, as the nodes have it. For the minimap and
// the status legend.
const statusColor = (status) =>
  `var(--tb-status-${STATUSES.includes(status) ? status : 'outdated'})`;
const minimapColor = (node) => statusColor(node.type);

// Display options, as targetsboard_options() sets them in R.
const DEFAULT_OPTIONS = {
  color_mode: 'light',
  minimap: true,
  controls: true,
  legend: true, // the status legend, under the Tidy buttons
  background: 'dots',
  edge_type: 'default',
  only_render_visible: false,
  node_actions: [], // [{id, label}]: the right-click menu's items
  toolbar_actions: [], // [{id, label}]: the focused target's toolbar
  node_group_actions: [], // the menu of a selected group; `{n}` in a label: its size
  toolbar_group_actions: [], // the toolbar over a selected group
  download_image: false, // a download button in the zoom controls
};

// An image of the whole graph, whatever is in view: the viewport element,
// drawn at one pixel per unit with a margin, the toolbar left out. A data
// URL: PNG (at twice the resolution) or SVG.
const IMAGE_MARGIN = 40;
const graphImage = (wrapper, nodes, format, background) => {
  const viewport = wrapper?.querySelector('.react-flow__viewport');
  if (!viewport || nodes.length === 0) return Promise.reject(new Error('Nothing to draw.'));
  const bounds = getNodesBounds(nodes);
  const width = Math.ceil(bounds.width + 2 * IMAGE_MARGIN);
  const height = Math.ceil(bounds.height + 2 * IMAGE_MARGIN);
  const render = format === 'svg' ? toSvg : toPng;
  return render(viewport, {
    backgroundColor: background,
    width,
    height,
    pixelRatio: 2,
    // Leave the page's web fonts out: embedding them made an SVG of eight
    // targets weigh 5.6 MB. The labels fall back to the font stack's system fonts.
    skipFonts: true,
    filter: (el) => !el.classList?.contains('react-flow__node-toolbar'),
    style: {
      width: `${width}px`,
      height: `${height}px`,
      transform: `translate(${IMAGE_MARGIN - bounds.x}px, ${IMAGE_MARGIN - bounds.y}px) scale(1)`,
    },
  });
};

const downloadIcon = (
  <svg viewBox="0 0 24 24" width="12" height="12" aria-hidden="true">
    <path d="M12 3v11m0 0l-4-4m4 4l4-4M4 17v3h16v-3" fill="none" stroke="currentColor" strokeWidth="2.5" />
  </svg>
);

// Report an event to Shiny: with priority 'event', the same value twice
// (double-clicking the same target again) still reaches the server.
const sendEvent = (name, value) =>
  window.Shiny?.setInputValue?.(name, value, { priority: 'event' });

// The right-click menu of a target, or of the selected group it is part of
// (`menu.nodes`). `copy_name` and the selection actions are done here: the
// server can't reach the clipboard, and selecting is the widget's own. Every
// other action goes to Shiny as <id>_node_action.
function NodeMenu({ menu, actions, onAction, onClose, queued, targets }) {
  // Opened where the click was, then moved back inside the widget if it
  // overflows: measured once drawn, before the browser paints it.
  const ref = useRef(null);
  const [place, setPlace] = useState({ left: menu.x, top: menu.y });
  useLayoutEffect(() => {
    const el = ref.current;
    const parent = el?.offsetParent;
    if (!el || !parent) return;
    const maxLeft = parent.clientWidth - el.offsetWidth;
    const maxTop = parent.clientHeight - el.offsetHeight;
    setPlace({
      left: Math.max(0, Math.min(menu.x, maxLeft)),
      top: Math.max(0, Math.min(menu.y, maxTop)),
    });
  }, [menu.x, menu.y]);
  useEffect(() => {
    const onKey = (event) => event.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);
  return (
    <div className="tb-node-menu" role="menu" ref={ref} style={place}>
      {actions.map((action) => (
        <button
          key={action.id}
          role="menuitem"
          data-action={action.id}
          onClick={() => onAction(action.id, menu.node, menu.nodes)}
        >
          {actionLabel(action, menu.nodes, queued, targets)}
        </button>
      ))}
    </div>
  );
}
const BACKGROUND_VARIANTS = {
  dots: BackgroundVariant.Dots,
  lines: BackgroundVariant.Lines,
  cross: BackgroundVariant.Cross,
};

// 'system' follows the browser's preference.
const resolveColorMode = (mode) =>
  mode === 'system'
    ? window.matchMedia?.('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'
    : mode;

// The menu's selection actions: what to select, from the targets it covers.
const SELECT_ACTIONS = {
  select_upstream: upstreamOf,
  select_downstream: downstreamOf,
  select_lineage: lineageOf,
};

// Light updates from R arrive as Shiny custom messages: statuses
// (update_targetsboard_status()) and display options
// (update_targetsboard_options()). Each widget picks the ones addressed to
// its id.
const STATUS_EVENT = 'targetsboard:status';
const OPTIONS_EVENT = 'targetsboard:options';
// Commands from R: focus a target (update_targetsboard_focus()), select
// targets (update_targetsboard_selection()), fit the view to targets
// (targetsboard_fit_view()), draw an image (targetsboard_export_image()).
const COMMAND_EVENT = 'targetsboard:command';
if (window.Shiny && !window.__targetsboardStatusHandler) {
  window.__targetsboardStatusHandler = true;
  [STATUS_EVENT, OPTIONS_EVENT, COMMAND_EVENT].forEach((type) =>
    window.Shiny.addCustomMessageHandler(type, (message) => {
      window.dispatchEvent(new CustomEvent(type, { detail: message }));
    }),
  );
}

// Run `fn` once `el` is shown and sized: a widget in a hidden tab has no size
// to fit a view to, so wait (up to 5 s) for its tab to show, then give
// React Flow two frames to notice the new size.
const whenVisible = (el, fn, deadline = Date.now() + 5000) => {
  if (!el) return;
  if (el.offsetWidth > 0 && el.offsetHeight > 0) {
    requestAnimationFrame(() => requestAnimationFrame(fn));
  } else if (Date.now() < deadline) {
    setTimeout(() => whenVisible(el, fn, deadline), 50);
  }
};

const sortedKey = (ids) => [...ids].sort().join('|');
const structureKey = (nodes, edges) =>
  sortedKey(nodes.map((n) => n.id)) + '#' + sortedKey(edges.map((e) => e.id));

// Merge a fresh node list from R into the current React Flow nodes: keep what
// React Flow owns (position, measured size, selection), take status and data
// from R, add new targets and drop removed ones.
// Fields only the status message sets (why outdated, kind, time and size):
// a full update doesn't carry them, and can land after the patch that set
// them, so they are kept until a patch changes them.
const PATCHED_FIELDS = ['why', 'kind', 'cost'];
const syncNodes = (currentNodes, incomingNodes) => {
  const byId = new Map(currentNodes.map((n) => [n.id, n]));
  return incomingNodes.map((incoming) => {
    const current = byId.get(incoming.id);
    if (!current) return incoming;
    const kept = Object.fromEntries(
      PATCHED_FIELDS.filter((f) => current.data?.[f] != null && incoming.data?.[f] === undefined)
        .map((f) => [f, current.data[f]]),
    );
    return { ...current, type: incoming.type, style: incoming.style, data: { ...incoming.data, ...kept } };
  });
};

// The positions of a layout given by R (targetsboard(layout = )), checked:
// a Map of target id to {x, y}.
const savedPositions = (layout) =>
  new Map(
    Object.entries(layout?.positions ?? {}).filter(
      ([, p]) => Number.isFinite(p?.x) && Number.isFinite(p?.y),
    ).map(([id, p]) => [id, { x: p.x, y: p.y }]),
  );

function Flow({ configuration }) {
  const { fitView, getNodes, getViewport } = useReactFlow();
  const [nodes, setNodes] = useState(configuration.nodes ?? []);
  const [edges, setEdges] = useState(configuration.edges ?? []);
  // A saved layout is read once, when the widget is first drawn.
  const savedLayout = useRef(configuration.layout);
  const [direction, setDirection] = useState(
    ['LR', 'TB'].includes(configuration.layout?.direction) ? configuration.layout.direction : 'LR',
  );
  const directionRef = useRef(direction);
  directionRef.current = direction;
  const [focusId, setFocusId] = useState(null);
  // The search's matches while a query is typed (#381), or null.
  const [searchIds, setSearchIds] = useState(null);
  const [unfold, setUnfold] = useState(null); // {pattern, branches, more}: R's

  const focusRef = useRef(focusId);
  focusRef.current = focusId;
  const unfoldRef = useRef(unfold);
  unfoldRef.current = unfold;
  // tar_map() families folded into one node each (#113): open by default.
  const [folded, setFolded] = useState(() => new Set());
  const foldedRef = useRef(folded);
  foldedRef.current = folded;
  // What each folded node stands for (#606): set once the view is drawn.
  const membersRef = useRef(new Map());
  const [options, setOptions] = useState({ ...DEFAULT_OPTIONS, ...configuration.options });
  // Which parts of the targets' time and size badges show: the legend's
  // switches, off at first, as the browser remembers them.
  const [costsShown, setCostsShown] = useState(readCostsShown);
  const toggleCostShown = useCallback((part) => {
    setCostsShown((was) => {
      const now = { ...was, [part]: !was[part] };
      writeCostsShown(now);
      return now;
    });
  }, []);
  // Lay out once all nodes have been measured: everything ('all') on first
  // render and when a Tidy button is pressed; only the new targets ('new')
  // when the pipeline's structure changes. With a saved layout, the first
  // render puts the targets back where they were ('restore').
  const [layoutPending, setLayoutPending] = useState(
    savedPositions(configuration.layout).size > 0 ? 'restore' : 'all',
  );
  // Once the laid-out targets are drawn, fit the view to the graph, as the
  // Fit View button does: on first render, with a saved layout too, and
  // when another pipeline is loaded.
  const [fitPending, setFitPending] = useState(false);
  // Report the layout once the new positions are drawn.
  const [reportPending, setReportPending] = useState(false);
  const newIdsRef = useRef(new Set());
  // Whether the positions are the layout's own, untouched since: then
  // families that arrive after the graph (Stan calls, #443) lay it out again.
  const autoLaidOutRef = useRef(false);

  const nodesRef = useRef(nodes);
  const edgesRef = useRef(edges);
  nodesRef.current = nodes;
  edgesRef.current = edges;

  const onNodesChange = useCallback(
    (changes) => setNodes((nds) => applyNodeChanges(changes, nds)),
    [],
  );
  const onEdgesChange = useCallback(
    (changes) => setEdges((eds) => applyEdgeChanges(changes, eds)),
    [],
  );
  const [menu, setMenu] = useState(null); // {node, nodes, x, y}
  const menuRef = useRef(menu);
  menuRef.current = menu;
  const selectOnly = useCallback((ids) => {
    const chosen = new Set(ids);
    setNodes((nds) =>
      nds.map((n) => (!!n.selected === chosen.has(n.id) ? n : { ...n, selected: chosen.has(n.id) })),
    );
  }, []);
  const wrapperRef = useRef(null);
  const imageOf = useCallback(
    (format) =>
      graphImage(
        wrapperRef.current,
        getNodes(),
        format,
        // The canvas token, resolved: the image has no page around it.
        getComputedStyle(wrapperRef.current).getPropertyValue('--tb-canvas-bg').trim(),
      ),
    [getNodes],
  );
  const downloadImage = useCallback(() => {
    imageOf('png')
      .then((url) => {
        const link = document.createElement('a');
        link.download = 'targets-graph.png';
        link.href = url;
        link.click();
      })
      .catch(() => {});
  }, [imageOf]);
  const inputId = configuration.id;

  const onNodeClick = useCallback((_, node) => {
    setFocusId(node.id);
    setMenu(null);
  }, []);
  // A legend entry picks its status's targets. Two or more are a group,
  // highlighted as one; a single one is focused too, as a click on it would,
  // since a lone selected target has no mark of its own.
  const onLegendSelect = useCallback((ids) => {
    selectOnly(ids);
    setFocusId(ids.length === 1 ? ids[0] : null);
    setMenu(null);
  }, [selectOnly]);
  // Escape and a click on the empty canvas fold the unfolded pattern too
  // (#525): its own action, not the toggle, so a second one can't unfold it.
  const fold = useCallback(() => {
    const pattern = unfoldRef.current?.pattern;
    if (!pattern) return;
    setUnfold(null);
    sendEvent(`${inputId}_node_action`, { action: 'fold', node: pattern, nodes: [pattern] });
  }, [inputId]);
  const foldRef = useRef(fold);
  foldRef.current = fold;
  const onPaneClick = useCallback(() => {
    setFocusId(null);
    setMenu(null);
    fold();
  }, [fold]);
  // A double-click also focuses its target, whatever clicks came before.
  const onNodeDoubleClick = useCallback(
    (_, node) => {
      setFocusId(node.id);
      sendEvent(`${inputId}_double_clicked_node`, node.id);
    },
    [inputId],
  );
  // Right-click focuses the target, reports it, and opens the menu if R
  // gave it actions. On a target of a selected group, the menu is the
  // group's; on any other, that target alone becomes the selection.
  const onNodeContextMenu = useCallback(
    (event, node) => {
      event.preventDefault();
      const selected = nodesRef.current.filter((n) => n.selected).map((n) => n.id);
      const picked = selected.length > 1 && selected.includes(node.id) ? selected.sort() : [node.id];
      if (picked.length === 1) selectOnly(picked);
      // A folded node's menu is its targets' (#606).
      const nodes = expandFolded(picked, membersRef.current);
      setFocusId(node.id);
      sendEvent(`${inputId}_context_node`, node.id);
      const box = wrapperRef.current?.getBoundingClientRect() ?? { left: 0, top: 0 };
      setMenu({ node: node.id, nodes, x: event.clientX - box.left, y: event.clientY - box.top });
    },
    [inputId, selectOnly],
  );
  // Right-click on the box around a Shift-drag selection: the group's menu,
  // for the focused target if it is in the group.
  const onSelectionContextMenu = useCallback(
    (event, selection) => {
      const ids = selection.map((n) => n.id);
      if (ids.length === 0) return;
      onNodeContextMenu(event, { id: ids.includes(focusRef.current) ? focusRef.current : ids[0] });
    },
    [onNodeContextMenu],
  );
  // An action of a menu or a toolbar, on `node` or, for a group, on `nodes`.
  const onMenuAction = useCallback(
    (action, node, ids = [node]) => {
      setMenu(null);
      const nodes = expandFolded(ids, membersRef.current);
      if (action === 'copy_name') {
        copyText(rNames(nodes)).catch(() => {});
        return;
      }
      if (SELECT_ACTIONS[action]) {
        selectOnly([...SELECT_ACTIONS[action](nodes, edgesRef.current)]);
        return;
      }
      // Fold or unfold the families of the selection, all at once (#661).
      if (FOLD_ACTIONS[action]) {
        const families = new Set(nodesRef.current.filter((n) => nodes.includes(n.id)).map(familyOf).filter(Boolean));
        setFolded((current) => FOLD_ACTIONS[action](current, families));
        return;
      }
      sendEvent(`${inputId}_node_action`, { action, node, nodes });
    },
    [inputId, selectOnly],
  );
  const closeMenu = useCallback(() => setMenu(null), []);
  // Whether the view is still the board's own fit of the whole graph: the
  // canvas then refits when it changes size (#490). A pan or zoom by the
  // person (an event; the board's own moves have none) or a fit to some
  // targets ends that, until the next whole fit.
  const autoFitRef = useRef(true);
  const onMoveStart = useCallback((event) => {
    closeMenu();
    if (event) autoFitRef.current = false;
  }, [closeMenu]);
  // The layout, for R to keep: positions by target, the view, the direction.
  const reportLayout = useCallback(() => {
    const positions = {};
    getNodes().forEach((n) => {
      positions[n.id] = { x: n.position.x, y: n.position.y };
    });
    window.Shiny?.setInputValue?.(`${inputId}_layout`, {
      direction: directionRef.current,
      viewport: getViewport(),
      positions,
    });
  }, [inputId, getNodes, getViewport]);
  // A moved target: the positions are the author's now.
  const onNodeDragStop = useCallback(() => {
    autoLaidOutRef.current = false;
    reportLayout();
  }, [reportLayout]);
  // Where the view is, after each pan or zoom.
  const onMoveEnd = useCallback(
    (_, viewport) => {
      window.Shiny?.setInputValue?.(`${inputId}_viewport`, viewport);
      reportLayout();
    },
    [inputId, reportLayout],
  );

  const onLayout = useCallback((newDirection) => {
    setDirection(newDirection);
    setLayoutPending('all');
  }, []);

  // A nudge (#550): the selection, a folded family's targets included, or
  // every target, moved a little at random; saved as a drag is, once drawn.
  const [nudged, setNudged] = useState(0);
  const onNudge = useCallback((axis) => {
    const picked = nodesRef.current.filter((n) => n.selected).map((n) => n.id);
    setNodes((current) => {
      const ids = picked.length ? expandFolded(picked, membersRef.current) : current.map((n) => n.id);
      return nudgeNodes(current, ids, axis);
    });
    autoLaidOutRef.current = false;
    setNudged((k) => k + 1);
  }, []);
  useEffect(() => {
    if (nudged) reportLayout();
  }, [nudged, reportLayout]);

  // Our own nodes carry `measured` once React Flow has sized them (it comes
  // back through onNodesChange). useNodesInitialized() turned true one
  // render too early for nodes added later, so check the nodes directly.
  // Targets rendered only when visible are never measured off screen: then
  // one measured target is enough, the layout sizes the others like it.
  const isMeasured = (n) => n.measured?.width && n.measured?.height;
  const allMeasured = nodes.length > 0 &&
    (options.only_render_visible ? nodes.some(isMeasured) : nodes.every(isMeasured));

  useEffect(() => {
    if (!layoutPending || !allMeasured) return;
    const saved = layoutPending === 'restore' ? savedPositions(savedLayout.current) : null;
    const unsaved = saved && new Set(nodes.filter((n) => !saved.has(n.id)).map((n) => n.id));
    autoLaidOutRef.current = layoutPending === 'all' || unsaved?.size === nodes.length;
    if (autoLaidOutRef.current) {
      // From the nodes as they are now: a status patch (a Stan call) that
      // came with this layout's render must not be lost.
      setNodes((current) => layoutFolded(current, edges, foldedRef.current, { direction }));
      setFitPending(true);
    } else if (saved) {
      // Saved targets where they were; targets the layout doesn't know (new
      // in the pipeline since) next to their neighbours.
      const restored = nodes.map((n) =>
        saved.has(n.id) ? { ...n, position: saved.get(n.id), ...handlePositions(direction) } : n,
      );
      setNodes(unsaved.size ? placeNewNodes(restored, edges, unsaved, direction) : restored);
      setFitPending(true);
    } else {
      const placed = placeNewNodes(nodes, edges, newIdsRef.current, direction);
      setNodes(placed);
      // New targets out of sight go unnoticed: show them (#365). Otherwise
      // the view stays as the author left it.
      const pane = document.getElementById(inputId)?.querySelector('.react-flow');
      if (pane && anyOutsideView(placed, newIdsRef.current, getViewport(), pane.clientWidth, pane.clientHeight)) {
        setFitPending(true);
      } else {
        setReportPending(true);
      }
    }
    newIdsRef.current = new Set();
    setLayoutPending(null);
  }, [layoutPending, allMeasured, nodes, edges, direction, inputId, getViewport]);

  // Runs after the render that drew the new positions: React Flow's store,
  // updated by its own (child) effects, has them by now. Fitting in the next
  // animation frame instead raced that render, and now and then fitted the
  // targets still stacked at the origin: zoomed all the way in.
  useEffect(() => {
    if (!fitPending) return;
    fitView();
    autoFitRef.current = true;
    setFitPending(false);
    setReportPending(true);
  }, [fitPending, nodes, fitView]);

  // The canvas can change size after the board fitted it: a tab row that
  // loses a line when Workers hides, a font that loads (#490). While the
  // view is the board's own fit, fit again; never over the person's.
  useEffect(() => {
    const pane = wrapperRef.current;
    if (!pane || typeof ResizeObserver === 'undefined') return undefined;
    let last = null;
    const observer = new ResizeObserver(([entry]) => {
      const { width, height } = entry.contentRect;
      if (!width || !height) return; // a hidden tab
      const size = `${Math.round(width)}x${Math.round(height)}`;
      const changed = last !== null && size !== last;
      last = size;
      // React Flow reads the new size in its own observer: fit after it.
      if (changed && autoFitRef.current && nodesRef.current.length) {
        cancelAnimationFrame(frame);
        frame = requestAnimationFrame(() => { if (autoFitRef.current) fitView(); });
      }
    });
    let frame = 0;
    observer.observe(pane);
    return () => { observer.disconnect(); cancelAnimationFrame(frame); };
  }, [fitView]);

  useEffect(() => {
    if (!reportPending) return;
    setReportPending(false);
    requestAnimationFrame(reportLayout);
  }, [reportPending, reportLayout]);

  // New data from R (statuses every tick; sometimes a changed pipeline).
  useEffect(() => {
    const incomingNodes = configuration.nodes ?? [];
    const incomingEdges = configuration.edges ?? [];
    const structureChanged =
      structureKey(nodesRef.current, edgesRef.current) !==
      structureKey(incomingNodes, incomingEdges);

    setNodes((current) => syncNodes(current, incomingNodes));
    if (structureChanged) {
      const known = new Set(nodesRef.current.map((n) => n.id));
      const added = incomingNodes.filter((n) => !known.has(n.id)).map((n) => n.id);
      added.forEach((id) => newIdsRef.current.add(id));
      setEdges(incomingEdges);
      // Nothing placed yet, or another pipeline (no target in common): lay
      // out everything (or restore the saved layout), and fit. Otherwise
      // place only the new.
      const another = incomingNodes.length > 0 && added.length === incomingNodes.length;
      setLayoutPending((pending) =>
        pending === 'all' || pending === 'restore'
          ? pending
          : known.size === 0 || another ? 'all' : added.length ? 'new' : pending,
      );
    }
  }, [configuration.nodes, configuration.edges]);

  // Options sent with a whole new configuration replace the current ones;
  // without any, the current ones stay.
  useEffect(() => {
    if (configuration.options) setOptions({ ...DEFAULT_OPTIONS, ...configuration.options });
  }, [configuration.options]);

  // update_targetsboard_options() changes only the options it names.
  useEffect(() => {
    const onOptions = (event) => {
      if (event.detail?.id !== configuration.id) return;
      setOptions((current) => ({ ...current, ...event.detail.options }));
    };
    window.addEventListener(OPTIONS_EVENT, onOptions);
    return () => window.removeEventListener(OPTIONS_EVENT, onOptions);
  }, [configuration.id]);

  // Commands from R.
  useEffect(() => {
    const onCommand = (event) => {
      const message = event.detail;
      if (message?.id !== configuration.id) return;
      if (message.command === 'focus') {
        // A target folded out of sight unfolds its family first (#606).
        const stand = standIns(membersRef.current).get(message.node);
        const hidden = stand && stand !== message.node && nodesRef.current.find((n) => n.id === message.node);
        const family = hidden ? familyOf(hidden) : null;
        if (family) setFolded((current) => new Set([...current].filter((f) => f !== family)));
        // As a click does: the target alone is selected, so a group selected
        // before doesn't keep the highlighting and the toolbar from it.
        setFocusId(message.node ?? null);
        selectOnly(message.node ? [message.node] : []);
        setMenu(null);
      } else if (message.command === 'search') {
        // A query's matches light up and the rest dims; null ends it (#381).
        setSearchIds(Array.isArray(message.nodes) ? message.nodes : null);
      } else if (message.command === 'unfold') {
        // A pattern's branches, or null to fold it (#147).
        setUnfold(message.pattern ? message : null);
      } else if (message.command === 'select') {
        const known = new Set(nodesRef.current.map((n) => n.id));
        selectOnly((message.nodes ?? []).filter((id) => known.has(id)));
        setMenu(null);
      } else if (message.command === 'export_image') {
        // The image goes back to R as <id>_image, or the reason it failed.
        const format = message.format === 'svg' ? 'svg' : 'png';
        imageOf(format)
          .then((data_url) => sendEvent(`${configuration.id}_image`, { format, data_url }))
          .catch((e) => sendEvent(`${configuration.id}_image`, { format, error: String(e?.message ?? e) }));
      } else if (message.command === 'nudge') {
        onNudge(['x', 'y'].includes(message.axis) ? message.axis : 'both');
      } else if (message.command === 'fit_view') {
        const known = new Set(nodesRef.current.map((n) => n.id));
        const ids = (message.nodes ?? []).filter((id) => known.has(id));
        if (message.nodes && ids.length === 0) return; // none of them drawn
        autoFitRef.current = !message.nodes;
        const fit = () =>
          fitView({
            nodes: message.nodes ? ids.map((id) => ({ id })) : undefined,
            padding: message.padding,
            duration: message.duration,
            maxZoom: message.max_zoom,
          });
        whenVisible(wrapperRef.current, fit);
      }
    };
    window.addEventListener(COMMAND_EVENT, onCommand);
    return () => window.removeEventListener(COMMAND_EVENT, onCommand);
  }, [configuration.id, fitView, imageOf, selectOnly, onNudge]);

  // Escape closes the menu, if one is open (the menu does it); else it
  // clears the focus and the selection. Not while typing elsewhere on the
  // page, in a dialog, or in the value preview: there it leaves full-screen,
  // and clearing the focus would close the preview too.
  useEffect(() => {
    const onKey = (event) => {
      if (event.key !== 'Escape' || menuRef.current) return;
      if (event.target?.closest?.('input, textarea, select, [contenteditable="true"], .modal, .tb-preview')) return;
      // In full screen, Escape leaves it, and only that (#276): seen before
      // bslib's own listener leaves, hence the capture below.
      if (document.querySelector('.bslib-card[data-full-screen="true"]')) return;
      const unselect = (items) =>
        items.some((x) => x.selected) ? items.map((x) => (x.selected ? { ...x, selected: false } : x)) : items;
      setFocusId(null);
      setNodes(unselect);
      setEdges(unselect);
      foldRef.current();
    };
    window.addEventListener('keydown', onKey, true);
    return () => window.removeEventListener('keydown', onKey, true);
  }, []);

  // A focused target that left the pipeline is no longer focused.
  useEffect(() => {
    if (focusId && !nodes.some((n) => n.id === focusId)) setFocusId(null);
  }, [focusId, nodes]);

  // Patch statuses and warning marks in place: no new nodes, no re-layout.
  useEffect(() => {
    const onStatus = (event) => {
      const message = event.detail;
      if (message?.id !== configuration.id) return;
      const updates = new Map((message.nodes ?? []).map((u) => [u.id, u]));
      // `warnings`, when sent, lists every target that carries a warning mark.
      const warned = Array.isArray(message.warnings) ? new Set(message.warnings) : null;
      // `branches`, when sent, has the branch counts of every pattern that
      // shows one, by id; an empty one (which may arrive as []) clears them.
      const counts = message.branches == null ? null
        : (Array.isArray(message.branches) ? {} : message.branches);
      // `reasons`, when sent, has every target's tooltip (why it is
      // outdated), by id; an empty one (which may arrive as []) clears them.
      const reasons = message.reasons == null ? null
        : (Array.isArray(message.reasons) ? {} : message.reasons);
      // `kinds`, when sent, names every target that is a file or a report
      // (target_kinds()), for its icon; the others are neither.
      const kinds = message.kinds == null ? null
        : (Array.isArray(message.kinds) ? {} : message.kinds);
      // `costs`, when sent, has every built target's time and size badge
      // (target_costs()), by id; the others show none.
      const costs = message.costs == null ? null
        : (Array.isArray(message.costs) ? {} : message.costs);
      // `queued`, when sent, lists every target in the run queue (#106).
      const inQueue = Array.isArray(message.queued) ? new Set(message.queued) : null;
      // `writes`, when sent, lists every target that writes to a database (#299).
      const writers = Array.isArray(message.writes) ? new Set(message.writes) : null;
      // `calls`, when sent, has every Stan target's tar_stan_*() call and
      // model, by id: a family box that folds by model (#443); the others
      // belong to none.
      const calls = message.calls == null ? null
        : (Array.isArray(message.calls) ? {} : message.calls);
      // New Stan calls on positions the layout made, untouched: lay out again.
      if (calls && autoLaidOutRef.current &&
        nodesRef.current.some((n) => (calls[n.id]?.call ?? null) !== (n.data?.call ?? null))) {
        setLayoutPending((pending) => pending ?? 'all');
      }
      setNodes((current) =>
        current.map((node) => {
          const update = updates.get(node.id);
          const warning = warned ? warned.has(node.id) : node.data?.warning;
          const branches = counts ? (counts[node.id] ?? null) : (node.data?.branches ?? null);
          const sameBranches = JSON.stringify(branches) === JSON.stringify(node.data?.branches ?? null);
          const why = reasons ? (reasons[node.id] ?? null) : (node.data?.why ?? null);
          const kind = kinds ? (kinds[node.id] ?? null) : (node.data?.kind ?? null);
          const cost = costs ? (costs[node.id] ?? null) : (node.data?.cost ?? null);
          const sameCost = JSON.stringify(cost) === JSON.stringify(node.data?.cost ?? null);
          const isQueued = inQueue ? inQueue.has(node.id) : Boolean(node.data?.queued);
          const writes = writers ? writers.has(node.id) : Boolean(node.data?.writes);
          const call = calls ? (calls[node.id]?.call ?? null) : (node.data?.call ?? null);
          const model = calls ? (calls[node.id]?.model ?? null) : (node.data?.model ?? null);
          if (!update && warning === node.data?.warning && sameBranches && why === (node.data?.why ?? null) &&
            kind === (node.data?.kind ?? null) && sameCost && isQueued === Boolean(node.data?.queued) &&
            writes === Boolean(node.data?.writes) && call === (node.data?.call ?? null) &&
            model === (node.data?.model ?? null)) return node;
          return {
            ...node,
            type: update ? update.type : node.type,
            data: {
              ...node.data,
              ...(update ? { target_status: update.target_status } : {}),
              warning,
              branches,
              why,
              kind,
              cost,
              queued: isQueued,
              writes,
              call,
              model,
            },
          };
        }),
      );
    };
    window.addEventListener(STATUS_EVENT, onStatus);
    return () => window.removeEventListener(STATUS_EVENT, onStatus);
  }, [configuration.id]);

  // Report focus and selection to Shiny, as <id>_focused_node and
  // <id>_selected_nodes. Keyed on the ids, so dragging nodes around doesn't
  // send anything.
  const selectedKey = sortedKey(nodes.filter((n) => n.selected).map((n) => n.id));
  const runningKey = sortedKey(nodes.filter((n) => n.type === 'running').map((n) => n.id));
  const edgesKey = sortedKey(edges.map((e) => e.id));

  useEffect(() => {
    if (!window.Shiny || !inputId) return;
    window.Shiny.setInputValue(`${inputId}_selected_nodes`, selectedKey ? selectedKey.split('|') : null);
  }, [inputId, selectedKey]);

  useEffect(() => {
    // Also as a DOM event: a board exported as a page has no Shiny (#284).
    window.dispatchEvent(new CustomEvent('targetsboard:focus', { detail: { id: inputId, node: focusId } }));
    if (!window.Shiny || !inputId) return;
    window.Shiny.setInputValue(`${inputId}_focused_node`, focusId);
  }, [inputId, focusId]);

  // Animate the edges feeding running targets.
  useEffect(() => {
    const currentNodes = nodesRef.current;
    const running = currentNodes.filter((n) => n.type === 'running');
    const runningIds = new Set(running.map((n) => n.id));
    const incomerIds = new Set(
      running.flatMap((n) => getIncomers(n, currentNodes, edgesRef.current).map((i) => i.id)),
    );

    if (window.Shiny && inputId) {
      window.Shiny.setInputValue(`${inputId}_running_nodes`, [...runningIds]);
    }

    setEdges((current) => current.map((edge) => {
      const animated = incomerIds.has(edge.source) && runningIds.has(edge.target);
      return edge.animated === animated ? edge : { ...edge, animated };
    }));
  }, [inputId, runningKey, edgesKey]);

  const onBranch = useCallback(
    (pattern, position) => sendEvent(`${inputId}_branch_click`, { pattern, position }),
    [inputId],
  );
  // The targets in the run queue (#106): their Run reads Unqueue.
  const queuedKey = sortedKey(nodes.filter((n) => n.data?.queued).map((n) => n.id));
  const queued = useMemo(() => new Set(queuedKey ? queuedKey.split('|') : []), [queuedKey]);

  const toggleFamily = useCallback((family) => setFolded((current) => {
    const next = new Set(current);
    if (next.has(family)) next.delete(family); else next.add(family);
    return next;
  }), []);
  const view = useMemo(() => foldFamilies(nodes, edges, folded), [nodes, edges, folded]);
  // Keyed on the folded nodes' ids, so drag frames keep the same objects.
  const membersKey = view.nodes
    .filter((n) => !n.hidden && n.data?.members)
    .map((n) => `${n.id}:${n.data.members.join(',')}`)
    .join('|');
  const members = useMemo(() => foldedMembers(view.nodes), [membersKey]); // eslint-disable-line react-hooks/exhaustive-deps
  membersRef.current = members;
  const standIn = useMemo(() => standIns(members), [members]);
  // Folding a family moves the focus from a target it hides to its node, and
  // folds a pattern's branches open in it (#606).
  useEffect(() => {
    const stand = standIn.get(focusId);
    if (stand && stand !== focusId) setFocusId(stand);
    if (standIn.has(unfoldRef.current?.pattern)) foldRef.current();
  }, [standIn, focusId]);
  // What each folded node stands for, for its Value pane (#606).
  useEffect(() => {
    if (!window.Shiny || !inputId) return;
    const out = {};
    view.nodes.forEach((n) => {
      if (!n.hidden && n.data?.members) out[n.id] = { name: n.data.foldedAs, members: n.data.members };
    });
    window.Shiny.setInputValue(`${inputId}_folded_nodes`, Object.keys(out).length ? out : null);
  }, [inputId, membersKey]); // eslint-disable-line react-hooks/exhaustive-deps

  // A selected group: two targets or more, a folded node counting as all its
  // targets (#606). It takes over from the focused target for the toolbar
  // and the highlighting, which go to the nodes drawn for it.
  const group = useMemo(() => {
    const ids = expandFolded(selectedKey ? selectedKey.split('|') : [], members);
    return ids.length > 1 ? ids : null;
  }, [selectedKey, members]);
  const shownGroup = useMemo(() => group && [...new Set(group.map((id) => standIn.get(id) ?? id))], [group, standIn]);
  const toolbarFocus = group ? null : focusId;
  // The shown toolbar, its targets and its size on screen: their family box
  // takes it in (#610). Measured as drawn, and again when its labels change.
  // Its kind too: a folded node's group toolbar replaces its single one over the same id.
  const toolbarIds = group ? shownGroup : toolbarFocus ? [toolbarFocus] : [];
  const toolbarKey = toolbarIds.length ? `${group ? 'group' : 'one'}:${toolbarIds.join('|')}` : '';
  const [toolbarSize, setToolbarSize] = useState(null);
  useLayoutEffect(() => {
    const el = toolbarKey ? wrapperRef.current?.querySelector('.tb-node-toolbar') : null;
    if (!el) {
      setToolbarSize(null);
      return undefined;
    }
    const measure = () => {
      const { offsetWidth: width, offsetHeight: height } = el;
      setToolbarSize((size) => (size?.width === width && size?.height === height ? size : { width, height }));
    };
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(el);
    return () => observer.disconnect();
  }, [toolbarKey]);
  const shownToolbar = useMemo(
    () => (toolbarKey && toolbarSize ? { ids: toolbarKey.slice(toolbarKey.indexOf(':') + 1).split('|'), ...toolbarSize } : null),
    [toolbarKey, toolbarSize],
  );
  const nodeActions = useMemo(
    () => ({ focusId: toolbarFocus, actions: options.toolbar_actions, onAction: onMenuAction, unfold, onBranch, queued }),
    [toolbarFocus, options.toolbar_actions, onMenuAction, unfold, onBranch, queued],
  );

  // Highlighting is derived, never stored: the selected group, or else the
  // focused target, with its direct inputs and outputs and the edges to them,
  // as tar_visnetwork() does; the rest dims. The whole lineage is a menu
  // action away (Select its lineage).
  // Renders come on every drag frame and status tick (#206): what doesn't
  // change keeps its object, so React Flow draws again only what did.
  // A search's matches come first, alone, without their neighbours (#381);
  // a match in a folded family lights the family's node.
  const searchKey = searchIds ? JSON.stringify(searchIds) : null;
  const markedKey = searchKey !== null ? `search:${searchKey}` : group ? `group:${shownGroup.join('|')}` : focusId;
  const { markedIds, near } = useMemo(() => {
    if (searchIds) {
      const shownOf = new Map(view.nodes.filter((n) => !n.hidden).map((n) => [foldGroup(n) ?? n.id, n.id]));
      const lit = new Set(
        searchIds.flatMap((id) => {
          const node = view.nodes.find((n) => n.id === id);
          if (!node) return [];
          return [node.hidden ? shownOf.get(foldGroup(node)) : id].filter(Boolean);
        }),
      );
      return { markedIds: lit, near: lit };
    }
    const marked = shownGroup ?? (focusId ? [focusId] : null);
    return { markedIds: new Set(marked ?? []), near: marked ? neighboursOf(marked, view.edges) : null };
  }, [markedKey, view.edges, view.nodes]); // eslint-disable-line react-hooks/exhaustive-deps
  const shownCache = useRef(new Map());
  const shownNodes = useMemo(() => {
    if (!near) return view.nodes;
    const before = shownCache.current;
    const after = new Map();
    const shown = view.nodes.map((n) => {
      const className = markedIds.has(n.id) ? 'tb-focused' : near.has(n.id) ? undefined : 'tb-dimmed';
      const cached = before.get(n.id);
      const out = cached?.node === n && cached.className === className ? cached.out : { ...n, className };
      after.set(n.id, { node: n, className, out });
      return out;
    });
    shownCache.current = after;
    return shown;
  }, [view.nodes, near, markedIds]);
  const shownEdges = useMemo(
    () =>
      view.edges.map((e) => ({
        ...e,
        type: options.edge_type,
        className: !near || markedIds.has(e.source) || markedIds.has(e.target) ? undefined : 'tb-dimmed',
      })),
    [view.edges, near, markedIds, options.edge_type],
  );

  // Run and Invalidate only on targets, not on functions and globals (#305).
  const byId = (ids) => (ids ?? []).map((id) => nodes.find((n) => n.id === id)).filter(Boolean);
  const menuActions = foldActionsOn(
    actionsOn(menu?.nodes.length > 1 ? options.node_group_actions : options.node_actions, byId(menu?.nodes)),
    byId(menu?.nodes), folded,
  );

  // The colours are tokens, in targetsboardCustomCSS.css; tb-dark switches
  // them to dark mode's.
  const colorMode = resolveColorMode(options.color_mode);

  return (
    <div
      className={`reactflow-wrapper tb-${colorMode}` +
        (costsShown.times ? ' tb-show-times' : '') + (costsShown.sizes ? ' tb-show-sizes' : '')}
      ref={wrapperRef}
      style={{ height: configuration.height, width: configuration.width, position: 'relative' }}
    >
      <NodeActionsContext.Provider value={nodeActions}>
      <ReactFlow
        nodes={shownNodes}
        edges={shownEdges}
        onNodesChange={onNodesChange}
        onEdgesChange={onEdgesChange}
        onNodeClick={onNodeClick}
        onPaneClick={onPaneClick}
        onNodeDoubleClick={onNodeDoubleClick}
        onNodeContextMenu={onNodeContextMenu}
        onSelectionContextMenu={onSelectionContextMenu}
        onPaneContextMenu={closeMenu}
        onMoveStart={onMoveStart}
        onMoveEnd={onMoveEnd}
        onNodeDragStop={onNodeDragStop}
        zoomOnDoubleClick={false} // a double-click is for the target
        nodesConnectable={false}
        deleteKeyCode={null} // read-only: Backspace and Delete remove nothing
        fitView
        minZoom={0.05} // fit big pipelines whole, as tar_visnetwork() does
        colorMode={colorMode}
        onlyRenderVisibleElements={options.only_render_visible}
        nodeTypes={nodeTypes}
      >
        {options.minimap && (
          <MiniMap nodeColor={minimapColor} pannable zoomable />
        )}
        {options.background !== 'none' && (
          <Background
            id="1"
            gap={15}
            variant={BACKGROUND_VARIANTS[options.background]}
            size={1}
          />
        )}
        {options.controls && (
          <Controls>
            {options.download_image && (
              <ControlButton onClick={downloadImage} title="Download image" aria-label="Download image"
                className="tb-download-image">
                {downloadIcon}
              </ControlButton>
            )}
          </Controls>
        )}
        <Panel position="top-right" className="tb-top-right">
          <LayoutButtons onLayout={onLayout} onNudge={onNudge} selected={selectedKey ? selectedKey.split('|').length : 0} />
          {options.legend && (
            <StatusLegend
              nodes={nodes} statuses={STATUSES} statusColor={statusColor} onSelect={onLegendSelect}
              costsShown={costsShown} onToggleCost={toggleCostShown}
            />
          )}
        </Panel>
        <FamilyBoxes nodes={view.nodes} onToggle={toggleFamily} toolbar={shownToolbar} />
        <GroupToolbar
          ids={group}
          at={shownGroup}
          targets={targetIds(byId(group))}
          node={group?.includes(focusId) ? focusId : group?.[0]}
          actions={foldActionsOn(actionsOn(options.toolbar_group_actions, byId(group)), byId(group), folded)}
          onAction={onMenuAction}
          queued={queued}
        />
      </ReactFlow>
      </NodeActionsContext.Provider>
      {menu && menuActions.length > 0 && (
        <NodeMenu key={`${menu.node}@${menu.x},${menu.y}`} menu={menu} actions={menuActions} onAction={onMenuAction} onClose={closeMenu} queued={queued} targets={targetIds(byId(menu.nodes))} />
      )}
    </div>
  );
}

export default function targetsboard({ configuration }) {
  return (
    <div className="providerflow">
      <ReactFlowProvider>
        <Flow configuration={configuration} />
      </ReactFlowProvider>
    </div>
  );
}

// A board exported as a page (tar_board_export(), #284) has no Shiny: each
// widget mounts itself, from the configuration reactR writes beside it.
const mountStatic = () => {
  document.querySelectorAll('.targetsboard').forEach((el) => {
    const configuration = JSON.parse(document.getElementById(`${el.id}_configuration`).textContent);
    ReactDOM.render(React.createElement(targetsboard, { configuration }), el);
  });
};

if (window.Shiny) {
  reactShinyInput(
    '.targetsboard',
    'targetsboard.targetsboard',
    targetsboard
  );
} else if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', mountStatic);
} else {
  mountStatic();
}
