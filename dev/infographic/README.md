# The targets workflow

One-page explainer of the stack behind a pipeline-driven analysis: the R
script you write, {targets} to orchestrate it, {targetsboard} to control it.

- `targets-workflow.{html,png}`: the compact cut, 1250 × 1120.
- `targets-workflow-square.{html,png}`: the same layout in a 1250 × 1250
  frame, with the type one step smaller.
- `targets-workflow-book.{html,png}`: the book edition, 1250 × 868, in the
  theme of *Pipeline-driven data analysis in the AI era*: warm paper, with
  the three cards in tints of the book's terracotta, sage and ink, set in
  Literata and JetBrains Mono.

Each HTML is the source and is self-contained: the fonts (Poppins and
Inter; Literata and JetBrains Mono in the book edition) are embedded as
base64, the icons are inline SVG, so it renders offline and edits in place.
Colours, wording and icons live in the CSS and the markup.

To re-render a PNG at 2× (`--window-size` is the frame of that file):

    chrome --headless=new --disable-gpu --hide-scrollbars \
      --window-size=1250,1120 --force-device-scale-factor=2 \
      --screenshot=targets-workflow.png targets-workflow.html

Fonts are Google Fonts under the SIL Open Font License.
