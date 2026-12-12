// Small pure helpers: families, action labels, target kinds.
import { describe, expect, it } from 'vitest';
import {
  familyOf, foldFamilies, familyBoxes, foldedMembers, standIns, expandFolded, FOLD_ACTIONS, foldActionsOn,
} from './FamilyBoxes';
import { groupLabel, actionLabel, targetIds } from './NodeActions';
import { nodeFormat, targetKind } from './TypeIcon';

describe('families', () => {
  const nodes = [
    { id: 'fit_a', type: 'uptodate', data: { family: 'fit', label: 'fit_a' } },
    { id: 'fit_b', type: 'errored', data: { family: 'fit', label: 'fit_b' } },
    { id: 'data', type: 'uptodate', data: {} },
    { id: 'report', type: 'outdated', data: {} },
  ];
  const edges = [
    { id: 'e1', source: 'data', target: 'fit_a' },
    { id: 'e2', source: 'data', target: 'fit_b' },
    { id: 'e3', source: 'fit_a', target: 'report' },
    { id: 'e4', source: 'fit_b', target: 'report' },
  ];

  it('knows a target family by name only', () => {
    expect(familyOf(nodes[0])).toBe('fit');
    expect(familyOf(nodes[2])).toBeNull();
    expect(familyOf({ data: { family: 3 } })).toBeNull();
  });

  it('leaves the graph alone with nothing folded', () => {
    expect(foldFamilies(nodes, edges, new Set())).toEqual({ nodes, edges });
  });

  it('folds a family into its first target, with its worst status and one edge each way', () => {
    const out = foldFamilies(nodes, edges, new Set(['fit']));
    const stand = out.nodes.find((n) => n.id === 'fit_a');
    expect(stand.type).toBe('errored');
    expect(stand.data.label).toBe('fit (2)');
    expect(stand.data.folded).toBe(2);
    expect(out.nodes.find((n) => n.id === 'fit_b').hidden).toBe(true);
    expect(out.edges.map((e) => `${e.source}->${e.target}`).sort()).toEqual(['data->fit_a', 'fit_a->report']);
  });

  it('folds a stantargets call into one node per model, leaving what they share (#443)', () => {
    const call = 'tar_stan_mcmc(ex)';
    const stan = [
      { id: 'ex_data', type: 'uptodate', data: { call } },
      { id: 'ex_mcmc_x', type: 'uptodate', data: { call, model: 'x' } },
      { id: 'ex_draws_x', type: 'errored', data: { call, model: 'x' } },
      { id: 'ex_mcmc_y', type: 'uptodate', data: { call, model: 'y' } },
    ];
    const out = foldFamilies(stan, [], new Set([call]));
    const shown = out.nodes.filter((n) => !n.hidden);
    expect(shown.map((n) => n.id)).toEqual(['ex_data', 'ex_mcmc_x', 'ex_mcmc_y']);
    expect(shown[1].data.label).toBe('x (2)');
    expect(shown[1].type).toBe('errored');
    expect(shown[2].data.label).toBe('y (1)');
    expect(familyOf(shown[0])).toBe(call); // still in the call's box
  });

  it("acts on a folded node's targets, two folded families adding up (#606)", () => {
    const more = [...nodes, { id: 'map_x', data: { family: 'map' } }, { id: 'map_y', data: { family: 'map' } }, { id: 'map_z', data: { family: 'map' } }];
    const out = foldFamilies(more, edges, new Set(['fit', 'map']));
    const members = foldedMembers(out.nodes);
    expect(members.get('fit_a')).toEqual(['fit_a', 'fit_b']);
    expect(out.nodes.find((n) => n.id === 'map_x').data.foldedAs).toBe('map');
    expect(expandFolded(['fit_a'], members)).toEqual(['fit_a', 'fit_b']);
    expect(expandFolded(['fit_a', 'map_x'], members)).toHaveLength(5);
    expect(expandFolded(['fit_a', 'map_x', 'report'], members)).toHaveLength(6);
    // Already expanded: the same list, once.
    expect(expandFolded(expandFolded(['fit_a', 'map_x'], members), members)).toHaveLength(5);
    expect(expandFolded(['report'], members)).toEqual(['report']);
    const stand = standIns(members);
    expect(stand.get('fit_b')).toBe('fit_a');
    expect(stand.get('map_z')).toBe('map_x');
    expect(stand.has('report')).toBe(false);
  });

  it("takes a shown toolbar into its targets' family box, at the zoom's scale (#610)", () => {
    const placed = [
      { id: 'a', data: { family: 'f' }, position: { x: 0, y: 100 }, measured: { width: 100, height: 40 } },
      { id: 'b', data: { family: 'f' }, position: { x: 0, y: 160 }, measured: { width: 100, height: 40 } },
      { id: 'g', data: { family: 'g' }, position: { x: 0, y: 400 }, measured: { width: 100, height: 40 } },
    ];
    // A 200 x 22 toolbar (screen px), 10 px above 'a', at zoom 2: 100 x 16 in the canvas.
    const [f, g] = familyBoxes(placed, { ids: ['a'], width: 200, height: 22, zoom: 2 });
    expect(f).toMatchObject({ family: 'f', x0: 0, x1: 100, y0: 84, y1: 200 });
    expect(g).toMatchObject({ family: 'g', y0: 400 }); // not its target
    // Wider than the box: the box widens, the toolbar centred over 'a'.
    const [wide] = familyBoxes(placed, { ids: ['a'], width: 300, height: 22, zoom: 1 });
    expect(wide).toMatchObject({ x0: -100, x1: 200, y0: 68 });
    // A group's toolbar over targets of two families: no box takes it.
    const [f2, g2] = familyBoxes(placed, { ids: ['a', 'g'], width: 200, height: 22, zoom: 1 });
    expect(f2.y0).toBe(100);
    expect(g2.y0).toBe(400);
    expect(familyBoxes(placed, null)[0].y0).toBe(100);
  });

  it("draws a family's box around its shown, measured targets", () => {
    const placed = [
      { id: 'a', data: { family: 'f' }, position: { x: 0, y: 0 }, measured: { width: 100, height: 40 } },
      { id: 'b', data: { family: 'f' }, position: { x: 0, y: 60 }, measured: { width: 100, height: 40 } },
      { id: 'c', data: { family: 'f' }, position: { x: 900, y: 900 }, measured: { width: 100, height: 40 }, hidden: true },
      { id: 'd', data: {}, position: { x: 0, y: 0 }, measured: { width: 100, height: 40 } },
    ];
    expect(familyBoxes(placed)).toEqual([{ family: 'f', x0: 0, y0: 0, x1: 100, y1: 100, folded: 0 }]);
  });
});

describe('action labels', () => {
  const run = { id: 'run', label: 'Run {n} targets' };
  it('counts the targets of a group', () => {
    expect(groupLabel('Run {n} targets, {n}!', 3)).toBe('Run 3 targets, 3!');
    expect(actionLabel(run, ['a', 'b'], new Set())).toBe('Run 2 targets');
    expect(actionLabel({ id: 'run', label: 'Run' }, ['a'], new Set())).toBe('Run');
  });
  it('says Unqueue when every target is already queued', () => {
    expect(actionLabel(run, ['a', 'b'], new Set(['a', 'b']))).toBe('Unqueue');
    expect(actionLabel(run, ['a', 'b'], new Set(['a']))).toBe('Run 2 targets');
    expect(actionLabel({ id: 'invalidate', label: 'Invalidate' }, ['a'], new Set(['a']))).toBe('Invalidate');
    // Run and Invalidate count only the targets among the nodes (#353).
    expect(actionLabel({ id: 'run', label: 'Run {n}' }, ['a', 'b', 'f', 'g'], new Set(), ['a', 'b'])).toBe('Run 2');
    expect(actionLabel(run, ['a', 'f'], new Set(), ['a'])).toBe('Run 1 target');
    expect(actionLabel({ id: 'copy_name', label: 'Copy {n} names' }, ['a', 'f'], new Set(), ['a'])).toBe('Copy 2 names');
    expect(targetIds([{ id: 'a', data: {} }, { id: 'f', data: { target_type: 'function' } }])).toEqual(['a']);
  });
});

describe('targetKind', () => {
  it('puts a report and batched reps before a pattern', () => {
    expect(targetKind('pattern', 'quarto')).toBe('quarto');
    expect(targetKind('pattern', 'rep')).toBe('rep');
    expect(targetKind('pattern', null)).toBe('pattern');
  });
  it('names files, formats, functions and objects; a plain target has none', () => {
    expect(targetKind('stem', 'file')).toBe('file');
    expect(targetKind('stem', 'format:qs')).toBe('format');
    expect(targetKind('function', undefined)).toBe('function');
    expect(targetKind('object', undefined)).toBe('object');
    expect(targetKind('stem', undefined)).toBeNull();
  });
  it('gives a Stan target its role, before a pattern (#443)', () => {
    expect(targetKind('stem', 'stan:fit_mcmc:qs')).toBe('stan-fit');
    expect(targetKind('stem', 'stan:fit_vb:qs')).toBe('stan-fit');
    expect(targetKind('stem', 'stan:model:file')).toBe('stan-model');
    expect(targetKind('pattern', 'stan:data:qs')).toBe('stan-data');
    expect(targetKind('stem', 'stan:batch:rds')).toBe('stan-data');
    expect(targetKind('pattern', 'stan:reps:fst_tbl')).toBe('stan-reps');
    expect(targetKind('stem', 'stan:results:fst_tbl')).toBe('stan-reps');
    expect(targetKind('stem', 'stan:draws:fst_tbl')).toBe('stan-draws');
    expect(targetKind('stem', 'stan:summary:fst_tbl')).toBe('stan-summary');
    expect(targetKind('stem', 'stan:diagnostics:fst_tbl')).toBe('stan-diagnostics');
  });
});

describe('nodeFormat', () => {
  it("names how a target is stored, rds by default, and what a function or global is (#384)", () => {
    expect(nodeFormat('stem', undefined)).toBe('rds');
    expect(nodeFormat('pattern', 'format:qs')).toBe('qs');
    expect(nodeFormat('stem', 'format:custom')).toBe('custom');
    expect(nodeFormat('stem', 'file')).toBe('file');
    expect(nodeFormat('stem', 'quarto')).toBe('file');
    expect(nodeFormat('stem', 'url')).toBe('url');
    expect(nodeFormat('stem', 'group')).toBe('rds');
    expect(nodeFormat('function', undefined)).toBe('function');
    expect(nodeFormat('object', undefined)).toBe('global');
    expect(nodeFormat('stem', 'stan:draws:fst_tbl')).toBe('fst_tbl');
    expect(nodeFormat('stem', 'stan:model:file')).toBe('file');
    expect(nodeFormat('stem', 'stan:batch:rds')).toBe('rds');
  });
});

describe('folding a selection (#661)', () => {
  const n = (id, family) => ({ id, data: family ? { family } : {} });
  const actions = [{ id: 'run' }, { id: 'fold_families' }, { id: 'unfold_families' }];
  const ids = (list) => list.map((a) => a.id);

  it('offers Fold for an open family, Unfold for a folded one, neither without families', () => {
    const picked = [n('a1', 'a'), n('b1', 'b'), n('x')];
    expect(ids(foldActionsOn(actions, picked, new Set()))).toEqual(['run', 'fold_families']);
    expect(ids(foldActionsOn(actions, picked, new Set(['a'])))).toEqual(['run', 'fold_families', 'unfold_families']);
    expect(ids(foldActionsOn(actions, picked, new Set(['a', 'b'])))).toEqual(['run', 'unfold_families']);
    expect(ids(foldActionsOn(actions, [n('x')], new Set(['a'])))).toEqual(['run']);
  });

  it('folds or unfolds the families of a selection, leaving the others', () => {
    expect([...FOLD_ACTIONS.fold_families(new Set(['c']), new Set(['a', 'b']))].sort()).toEqual(['a', 'b', 'c']);
    expect([...FOLD_ACTIONS.unfold_families(new Set(['a', 'c']), new Set(['a', 'b']))]).toEqual(['c']);
  });
});
