import { describe, expect, it } from 'vitest';
import { layoutGraph, SIBLING_GAP } from './layout';

const size = { width: 100, height: 40 };
const node = (id, data = {}) => ({ id, data, measured: size });
const at = (out, id) => out.nodes.find((n) => n.id === id).position;

describe('layoutGraph', () => {
  // a -> c, b -> c
  const nodes = [node('a'), node('b'), node('c')];
  const edges = [{ source: 'a', target: 'c' }, { source: 'b', target: 'c' }];

  it('puts each target in the column of its level, left to right', () => {
    const out = layoutGraph(nodes, edges);
    expect(at(out, 'a').x).toBe(at(out, 'b').x);
    expect(at(out, 'c').x).toBeGreaterThan(at(out, 'a').x + size.width);
    expect(out.nodes[0].sourcePosition).toBe('right');
  });

  it('stacks a column with the sibling gap, centred on the axis', () => {
    const out = layoutGraph(nodes, edges);
    const [top, bottom] = [at(out, 'a').y, at(out, 'b').y].sort((p, q) => p - q);
    expect(bottom - top).toBe(size.height + SIBLING_GAP);
    expect(top + bottom + size.height).toBe(0); // centred
    expect(at(out, 'c').y).toBe(-size.height / 2);
  });

  it('runs top to bottom with TB', () => {
    const out = layoutGraph(nodes, edges, { direction: 'TB' });
    expect(at(out, 'c').y).toBeGreaterThan(at(out, 'a').y);
    expect(at(out, 'a').y).toBe(at(out, 'b').y);
    expect(out.nodes[0].targetPosition).toBe('top');
  });

  it("uses targets' own levels when every target has one", () => {
    const out = layoutGraph([node('a', { level: 3 }), node('b', { level: 1 })], []);
    expect(at(out, 'a').x).toBeGreaterThan(at(out, 'b').x);
  });

  it('gives a target not yet measured the size of one that is', () => {
    const out = layoutGraph([node('a'), { id: 'b', data: {} }], [{ source: 'a', target: 'b' }]);
    expect(at(out, 'b').y).toBe(-size.height / 2);
  });

  it('copes with nothing', () => {
    expect(layoutGraph(undefined, undefined)).toEqual({ nodes: [], edges: [] });
  });
});

describe('a stantargets call family (#443)', () => {
  it('keeps its targets together in their column, like a tar_map() family', () => {
    const call = { call: 'tar_stan_mcmc(a)' };
    const nodes = [node('src'), node('a_fit', call), node('other'), node('a_data', call)];
    const edges = ['a_fit', 'other', 'a_data'].map((target) => ({ source: 'src', target }));
    const out = layoutGraph(nodes, edges);
    const order = ['a_fit', 'other', 'a_data'].sort((p, q) => at(out, p).y - at(out, q).y);
    expect(Math.abs(order.indexOf('a_fit') - order.indexOf('a_data'))).toBe(1);
  });
});

describe('families in bands across the columns (#507)', () => {
  // Two families over two columns, beside a tall column of loners: each
  // column centred on its own put a family's members at unrelated heights.
  const fam = (id, family) => node(id, { family });
  const nodes = [
    node('src'),
    fam('a_1', 'a'), fam('b_1', 'b'), node('solo1'), node('solo2'), node('solo3'), node('solo4'),
    fam('a_2', 'a'), fam('b_2', 'b'),
  ];
  const edges = [
    ...['a_1', 'b_1', 'solo1', 'solo2', 'solo3', 'solo4'].map((target) => ({ source: 'src', target })),
    { source: 'a_1', target: 'a_2' }, { source: 'b_1', target: 'b_2' },
  ];
  const span = (out, ids, key, extent) => {
    const at0 = ids.map((id) => at(out, id)[key]);
    return [Math.min(...at0), Math.max(...at0) + extent];
  };

  for (const [direction, key, extent] of [['LR', 'y', size.height], ['TB', 'x', size.width]]) {
    it(`keeps each family in a band of its own, apart from the others (${direction})`, () => {
      const out = layoutGraph(nodes, edges, { direction });
      const [a0, a1] = span(out, ['a_1', 'a_2'], key, extent);
      const [b0, b1] = span(out, ['b_1', 'b_2'], key, extent);
      // Disjoint, with room for the box's padding and its header between them.
      expect(Math.max(a0, b0) - Math.min(a1, b1)).toBeGreaterThanOrEqual(40);
      // A loner never sits inside a family's band.
      ['solo1', 'solo2', 'solo3', 'solo4'].forEach((id) => {
        const p = at(out, id)[key];
        [[a0, a1], [b0, b1]].forEach(([lo, hi]) => expect(p + extent <= lo || p >= hi).toBe(true));
      });
    });
  }
});

describe('bands only where family boxes would meet (#507)', () => {
  // raw -> clean -> (a_1, a_2, l1, l2) ; a_* -> (b_1, b_2, l3) -> end:
  // family a in one column, family b in the next: their boxes can't meet.
  const fam = (id, family) => node(id, { family });
  const nodes = [
    node('raw'), node('clean'),
    fam('a_1', 'a'), fam('a_2', 'a'), node('l1'), node('l2'),
    fam('b_1', 'b'), fam('b_2', 'b'), node('l3'),
    node('end'),
  ];
  const edges = [
    { source: 'raw', target: 'clean' },
    ...['a_1', 'a_2', 'l1', 'l2'].map((target) => ({ source: 'clean', target })),
    { source: 'a_1', target: 'b_1' }, { source: 'a_2', target: 'b_2' }, { source: 'l1', target: 'l3' },
    ...['b_1', 'b_2', 'l3'].map((source) => ({ source, target: 'end' })),
  ];

  it('lays out families in columns of their own as if there were no bands', () => {
    const out = layoutGraph(nodes, edges);
    const plain = layoutGraph(nodes.map((n) => node(n.id)), edges);
    // As tall as without families: each column stacked compactly.
    const height = (o) => Math.max(...o.nodes.map((n) => n.position.y)) - Math.min(...o.nodes.map((n) => n.position.y));
    expect(height(out)).toBe(height(plain));
    // The columns no box crosses are centred as before.
    ['raw', 'clean', 'end'].forEach((id) => expect(at(out, id).y).toBe(-size.height / 2));
  });
});
