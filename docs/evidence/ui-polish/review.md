# Focused ARC menu polish
Base: 502ecbd3f261f29bbb5d3ca5194f92d354cd8c17. Draft only, no main merge.

Replaced giant decorative map index with actual in-project map stills. Map -> character -> contextual enter button and summary. Selected rows retain green fill/border on hover; keyboard focus is a separate white outline. Explicit Tab order, unchanged gameplay bindings. Added interior row spacing. Forest test status remains clear. Preview labels explicitly describe map stills, not live selected character.

Before/after actual software screenshots: 1280x800, 1280x720, 1920x1080. No obvious clipping at these sizes; synthetic Tab cycle, Enter selections, right-arrow navigation passed. Human -> robot -> human actual threaded map-entry smoke passed. Physical controller not available/tested.

Wenrexa inventory layout, minimap, status HUD sizes and gameplay/camera code untouched. This slice does not claim inventory redesign or full accessibility/controller certification.

Cloud display had to be recreated after runtime reset; failed X11 setup produced no captures. Final successful capture explicitly reported llvmpipe. Headless editor import produced an editor-settings-save warning in temporary HOME; texture imports succeeded. Runtime menu/navigation smoke has no script errors.
