# NoteMark website

- `index.html` is the standalone landing page and the source of truth. Open it in a browser to preview.
- `build.py` splits it into `dist/notemark.css` and `dist/notemark.js` (the JS injects the page markup). Run `python3 website/build.py` after every edit and commit `dist/`.

## How it's hosted on distractedjourney.ca

The WordPress page `/notemark/` uses the **Elementor Canvas** template (no theme header or footer) and holds only a Custom HTML block that loads the two files from jsDelivr, pinned to a commit:

```html
<link rel="stylesheet" href="https://cdn.jsdelivr.net/gh/arvindkumar-k/Apple-Notes-MD@<commit>/website/dist/notemark.css">
<div id="nm-mount"></div>
<script src="https://cdn.jsdelivr.net/gh/arvindkumar-k/Apple-Notes-MD@<commit>/website/dist/notemark.js"></script>
```

To ship a change: edit `index.html`, run `build.py`, commit, push, then swap `<commit>` in the page for the new commit hash.

All styles are scoped under `#nm`, so the theme's CSS doesn't leak in.

The download buttons point at `https://github.com/arvindkumar-k/Apple-Notes-MD/releases/latest`, so publishing a GitHub release with the `.dmg` attached is all it takes to ship a new version.
