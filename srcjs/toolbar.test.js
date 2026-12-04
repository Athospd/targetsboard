// A NodeToolbar follows the viewport even when hidden: one mounted per
// target re-rendered every target on each pan of a large graph (#352).
import React from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it, vi } from 'vitest';

const mounted = [];
vi.mock('@xyflow/react', () => ({
  Position: { Top: 'top', Bottom: 'bottom' },
  NodeToolbar: ({ children }) => {
    mounted.push(1);
    return React.createElement('div', { className: 'toolbar' }, children);
  },
}));
const { FocusedNodeToolbar, NodeActionsContext, UnfoldedBranches } = await import('./NodeActions');

const render = (focusId, ids) => {
  mounted.length = 0;
  const value = { focusId, actions: [{ id: 'run', label: 'Run' }], onAction: () => {}, unfold: null, queued: new Set() };
  return renderToStaticMarkup(
    React.createElement(NodeActionsContext.Provider, { value },
      ids.map((id) => React.createElement(FocusedNodeToolbar, { key: id, id }))),
  );
};

describe('FocusedNodeToolbar', () => {
  it('mounts a toolbar on the focused target only', () => {
    const html = render('b', ['a', 'b', 'c']);
    expect(mounted.length).toBe(1);
    expect(html).toContain('data-action="run"');
  });
  it('mounts none when nothing is focused', () => {
    render(null, ['a', 'b', 'c']);
    expect(mounted.length).toBe(0);
  });
});

// Before the board has read the script, the branches show by number with a
// note that their labels come once it's read (#527).
describe('UnfoldedBranches', () => {
  const branches = (unfold) => renderToStaticMarkup(
    React.createElement(NodeActionsContext.Provider, { value: { focusId: 'p', unfold, onBranch: () => {} } },
      React.createElement(UnfoldedBranches, { id: 'p' })),
  );
  const shown = [{ name: 'p_1', position: 1, status: 'uptodate' }];
  it('says labels are coming while the script is read', () => {
    const html = branches({ pattern: 'p', branches: shown, pending: true });
    expect(html).toContain('tb-branches-pending');
    expect(html).toContain('>1<');
  });
  it('says nothing once it is read', () => {
    expect(branches({ pattern: 'p', branches: shown })).not.toContain('tb-branches-pending');
  });
});
