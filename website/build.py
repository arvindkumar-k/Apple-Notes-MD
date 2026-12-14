"""Builds dist/notemark.css and dist/notemark.js from index.html for the WordPress page."""
import json, pathlib
here = pathlib.Path(__file__).parent
s = (here / 'index.html').read_text()
css = s[s.index('<style>') + 7 : s.index('</style>')]
markup = s[s.index('<div id="nm">') : s.index('<script>')].rstrip()
js = s[s.index('<script>') + 8 : s.index('</script>')]
(here / 'dist').mkdir(exist_ok=True)
(here / 'dist/notemark.css').write_text(css.strip() + '\n')
loader = ('(function(){var m=document.getElementById("nm-mount");if(!m)return;'
          'var t=document.createElement("div");t.innerHTML=' + json.dumps(markup) + ';'
          'm.parentNode.replaceChild(t.firstElementChild,m);})();\n')
(here / 'dist/notemark.js').write_text(loader + js.strip() + '\n')
print('ok')
