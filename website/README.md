# NoteMark website

- `index.html` is the standalone landing page and the source of truth. Open it in a browser to preview.
- `build.py` splits it into `dist/notemark.css` and `dist/notemark.js` (the JS injects the page markup). Run `python3 website/build.py` after every edit and commit `dist/`.

## How it's hosted on distractedjourney.ca

The WordPress page `/notemark/` uses the **Elementor Canvas** template (no theme header or footer) and holds only a Custom HTML block that loads the two files from jsDelivr, pinned to a commit of the public **NoteMark-releases** repo (this source repo is private, and jsDelivr can only serve public repos):

```html
<link rel="stylesheet" href="https://cdn.jsdelivr.net/gh/arvindkumar-k/NoteMark-releases@<commit>/site/notemark.css">
<div id="nm-mount"></div>
<script src="https://cdn.jsdelivr.net/gh/arvindkumar-k/NoteMark-releases@<commit>/site/notemark.js"></script>
```

To ship a change: edit `index.html`, run `build.py`, commit, then copy `dist/notemark.css` and `dist/notemark.js` into `site/` of NoteMark-releases, push that, and swap `<commit>` in the page for the new NoteMark-releases commit hash.

All styles are scoped under `#nm`, so the theme's CSS doesn't leak in.

The download buttons point at `https://github.com/arvindkumar-k/NoteMark-releases/releases/latest`, so publishing a GitHub release with the `.dmg` attached in NoteMark-releases (not in this repo) is all it takes to ship a new version.

## notemark.shop

https://notemark.shop (Hostinger, account u893456374, static site) serves a small `index.html` in `public_html` that loads the same two jsDelivr files from NoteMark-releases. To update it, swap the commit hash there too (Hostinger connector `hosting_files_upload`, or hPanel File Manager).
