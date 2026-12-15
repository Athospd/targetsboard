# The targets workflow

One-page explainer of the stack behind a pipeline-driven analysis: the R
script you write, {targets} to orchestrate it, {targetsboard} to control it.

- `targets-workflow.{html,png}`: the compact cut, 1250 × 1120.
- `targets-workflow-square.{html,png}`: the same layout in a 1250 × 1250
  frame, with the type one step smaller.

Each HTML is the source and is self-contained: Poppins and Inter are
embedded as base64, the icons are inline SVG, so it renders offline and
edits in place. Colours, wording and icons live in the CSS and the markup.

To re-render a PNG at 2× (`--window-size` is the frame of that file):

    chrome --headless=new --disable-gpu --hide-scrollbars \
      --window-size=1250,1120 --force-device-scale-factor=2 \
      --screenshot=targets-workflow.png targets-workflow.html

Fonts are Google Fonts under the SIL Open Font License.
