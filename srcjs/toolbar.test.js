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
const { FocusedNodeToolbar, NodeActionsContext } = await import('./NodeActions');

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
