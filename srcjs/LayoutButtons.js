import React from 'react';
import './buttonStyles.css';

// What a nudge moves, for its tooltip: the selection, or every target (#550).
const nudgeTitle = (selected, axis) => {
  const what = selected > 0 ? `${selected} selected target${selected === 1 ? '' : 's'}` : 'every target';
  return `Nudge ${what} on ${axis === 'both' ? 'x and y' : axis}, a little at random`;
};

// In the canvas's top-right panel, above the status legend: Tidy, then the
// nudges under it.
const LayoutButtons = ({ onLayout, onNudge, selected = 0 }) => (
  <>
    <div className="tb-layout-buttons">
      <button type="button" onClick={() => onLayout('TB')}>Tidy vertically</button>
      <button type="button" onClick={() => onLayout('LR')}>Tidy horizontally</button>
    </div>
    {onNudge && (
      <div className="tb-layout-buttons tb-nudge-buttons">
        {[['x', 'Nudge x'], ['y', 'Nudge y'], ['both', 'Nudge']].map(([axis, label]) => (
          <button key={axis} type="button" data-axis={axis} title={nudgeTitle(selected, axis)} onClick={() => onNudge(axis)}>
            {label}
          </button>
        ))}
      </div>
    )}
  </>
);

export default LayoutButtons;
