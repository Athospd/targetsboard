import React from 'react';
import { Handle, Position } from '@xyflow/react';
import { FocusedNodeToolbar, UnfoldedBranches, isTarget } from './NodeActions';
import TypeIcon, { nodeFormat, targetKind } from './TypeIcon';

// A target, drawn in the colours of its status: uptodate, outdated, errored
// or running. Hovered, an outdated one says why (data.why). Its kind shows
// as an icon in a tile at its left (TypeIcon); under its name, a subtitle:
// how it is stored, then its last build's time and size when the legend's
// switches show them (data.cost) (#384).
// The hover text: the target's description (tar_target(description = )),
// then why it is outdated, if it is.
const nodeTitle = (data) => {
  const parts = [data?.description, data?.why].filter((part) => typeof part === 'string' && part.trim() !== '');
  return parts.length ? parts.join('\n\n') : undefined;
};


// A small clock, in the mark's colour.
const clockIcon = (
  <svg viewBox="0 0 16 16" width="10" height="10" aria-hidden="true">
    <circle cx="8" cy="8" r="6.5" fill="none" stroke="currentColor" strokeWidth="1.8" />
    <path d="M8 4.5V8l2.5 1.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
  </svg>
);
// A database: it writes to one (#299, item 9).
const databaseIcon = (
  <svg viewBox="0 0 16 16" width="10" height="10" aria-hidden="true">
    <ellipse cx="8" cy="4" rx="5.5" ry="2.2" fill="none" stroke="currentColor" strokeWidth="1.6" />
    <path d="M2.5 4v8c0 1.2 2.5 2.2 5.5 2.2s5.5-1 5.5-2.2V4M2.5 8c0 1.2 2.5 2.2 5.5 2.2s5.5-1 5.5-2.2"
      fill="none" stroke="currentColor" strokeWidth="1.6" />
  </svg>
);
const BaseNode = ({
  id,
  data,
  isConnectable,
  sourcePosition = Position.Top,
  targetPosition = Position.Bottom,
  status
}) => {
  // Its colours come from the status's tokens, in targetsboardCustomCSS.css.
  const kind = targetKind(data?.target_type, data?.kind);
  // A function or a global: outlined, not filled (#305).
  const target = isTarget({ data });
  return (
    <div
      className={`base-node tb-status-${status}` + (target ? '' : ' tb-not-target')}
      title={nodeTitle(data)}
    >
      <FocusedNodeToolbar id={id} pattern={data?.target_type === 'pattern'} target={target} />
      <UnfoldedBranches id={id} />
      <Handle type="target" position={targetPosition} isConnectable={isConnectable} />
      <TypeIcon kind={kind} raw={data?.kind} />
      <span className="tb-node-text">
        <span className="tb-node-title">
          {/* A long name breaks after an underscore before anywhere else. */}
          {String(data?.label ?? '').split(/(?<=_)/).map((part, i) => <React.Fragment key={i}>{i > 0 && <wbr />}{part}</React.Fragment>)}
        </span>
        <span className="tb-node-sub">
          <span className="tb-node-format">{nodeFormat(data?.target_type, data?.kind)}</span>
          {data?.cost && (
            // Its time and size: each shows when the legend's switch is on
            // (the wrapper's tb-show-times, tb-show-sizes), after the format.
            <span className="tb-cost" title={data.cost.title}>
              <span className={'tb-cost-time' + (data.cost.slow ? ' tb-cost-hot' : '')}>{data.cost.time}</span>
              {data.cost.size && (
                <span className={'tb-cost-size' + (data.cost.large ? ' tb-cost-hot' : '')}>{data.cost.size}</span>
              )}
            </span>
          )}
        </span>
      </span>
      {status === 'running' && <div className="extra-content"><div className="spinner"></div></div>}
      {/* In the run queue, a clock takes the warning's place until the queued run starts (#106). */}
      {data?.queued ? (
        <span className="queued-mark" title="In the run queue: it runs when the current run ends">{clockIcon}</span>
      ) : data?.warning && (
        <span className="warning-mark" title="Its last build raised warnings">!</span>
      )}
      {data?.writes && (
        <span className="writes-mark" title="It writes to a database: the Value pane says what">{databaseIcon}</span>
      )}
      {data?.branches && (
        <span
          className={'branch-progress' + (data.branches.errored > 0 ? ' branch-progress-errored' : '')}
          title={`${data.branches.done} of ${data.branches.total} branches done` +
            (data.branches.errored > 0 ? `, ${data.branches.errored} errored` : '')}
        >
          {data.branches.done}/{data.branches.total}
        </span>
      )}
      <Handle type="source" position={sourcePosition} isConnectable={isConnectable} />
    </div>
  );
};

export default BaseNode;
