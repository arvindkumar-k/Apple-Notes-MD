(function(){var m=document.getElementById("nm-mount");if(!m)return;var t=document.createElement("div");t.innerHTML="<div id=\"nm\">\n\n<div class=\"nm-ribbon\">\ud83c\udf84 <b>Holiday launch sale:</b> NoteMark is US$5.99 <s>$9.99</s>, one-time, for a limited time.<a href=\"#pricing\">See pricing \u2192</a></div>\n\n<header class=\"nm-nav\">\n  <div class=\"nm-wrap\">\n    <a class=\"nm-brand\" href=\"#top\"><span class=\"brand-mark\">#</span>NoteMark</a>\n    <nav class=\"nav-links\">\n      <a href=\"#try\">Try it</a>\n      <a href=\"#markdown\">Markdown</a>\n      <a href=\"#features\">Features</a>\n      <a href=\"#pricing\">Pricing</a>\n      <a href=\"#install\">Install</a>\n      <a href=\"#faq\">FAQ</a>\n    </nav>\n    <a class=\"nm-btn nm-btn-ink nm-btn-sm\" href=\"#download\" data-dl>Free trial</a>\n  </div>\n</header>\n\n<!-- HERO -->\n<section class=\"nm-hero ruled\" id=\"top\">\n  <div class=\"nm-wrap nm-hero-grid\">\n    <div>\n      <span class=\"nm-eyebrow\"><span class=\"dot\"></span>New for Mac \u00b7 <span class=\"tag\">Launch price US$5.99</span></span>\n      <h1 class=\"headline\">Markdown,<br><span class=\"melt\" id=\"melt\"><span class=\"mk\">*</span><span class=\"word\">melted</span><span class=\"mk\">*</span></span> into Notes.</h1>\n      <p class=\"sub\">NoteMark lives in your menu bar and quietly turns the Markdown you type in Apple Notes into real Notes formatting. Titles, checklists, code, highlights. Same app, same iCloud sync, hands never leave the keyboard.</p>\n      <div class=\"cta-row\">\n        <a class=\"nm-btn nm-btn-ink\" href=\"#download\" data-dl>\n          <svg width=\"16\" height=\"18\" viewBox=\"0 0 16 20\" fill=\"currentColor\"><path d=\"M13.3 10.6c0-2.4 2-3.6 2.1-3.7-1.2-1.7-3-1.9-3.6-1.9-1.5-.2-3 .9-3.8.9-.8 0-2-.9-3.3-.9C3 5 1.4 6 .6 7.6c-1.8 3.1-.5 7.6 1.3 10.1.8 1.2 1.8 2.6 3.2 2.5 1.3-.1 1.8-.8 3.3-.8s2 .8 3.3.8c1.4 0 2.3-1.2 3.1-2.5 1-1.4 1.4-2.8 1.4-2.9 0 0-2.9-1.1-2.9-4.2zM10.9 3.4c.7-.9 1.2-2 1-3.2-1 0-2.2.7-3 1.5-.6.7-1.2 1.9-1 3.1 1.1.1 2.3-.6 3-1.4z\"/></svg>\n          Download free trial\n        </a>\n        <a class=\"nm-btn nm-btn-ghost nm-buy-deal\" href=\"#pricing\" data-buy>Buy for US$5.99 <s>US$9.99</s><span class=\"off\">\u221240%</span></a>\n      </div>\n      <p class=\"nm-specs\">14 days free \u00b7 then US$5.99 once (regularly $9.99) \u00b7 macOS 14 Sonoma or later \u00b7 no account</p>\n    </div>\n\n    <div class=\"stage\" id=\"try\">\n      <span class=\"note-hand\" style=\"left:-150px; top:120px; transform:rotate(-8deg)\">go on,<br>type in it!\n        <svg width=\"90\" height=\"50\" viewBox=\"0 0 90 50\" style=\"margin-left:40px\"><path d=\"M4 6 C30 6, 60 18, 82 40 M70 40 L83 41 L80 28\"/></svg>\n      </span>\n      <div class=\"menubar-pill\"><b>#</b> NoteMark \u00b7 Enabled</div>\n      <div class=\"mac\">\n        <div class=\"mac-bar\">\n          <span class=\"tl\"></span><span class=\"tl\"></span><span class=\"tl\"></span>\n          <span class=\"mac-title\">Notes</span>\n          <span class=\"mac-tools\"><span>\u2630</span><span>Aa</span><span>\u2611</span><span>\u2315</span></span>\n        </div>\n        <div class=\"notes\">\n          <aside class=\"n-side\">\n            <h6>iCloud</h6>\n            <div class=\"f\"><i>\u25a4</i><span>All iCloud</span><span>42</span></div>\n            <div class=\"f on\"><i>\u25a4</i><span>Notes</span><span>18</span></div>\n            <div class=\"f\"><i>\u25a4</i><span>Templates</span><span>4</span></div>\n            <div class=\"f\"><i>\u25a4</i><span>Trips</span><span>9</span></div>\n            <div class=\"f\"><i>\u25a4</i><span>Recipes</span><span>11</span></div>\n            <h6 style=\"margin-top:18px\">Tags</h6>\n            <div class=\"f\"><i>#</i><span>ideas</span></div>\n            <div class=\"f\"><i>#</i><span>todo</span></div>\n          </aside>\n          <div class=\"n-list\">\n            <div class=\"n-item on\"><b>Weekend plan</b><small>Today \u00b7 Farmers market, then\u2026</small></div>\n            <div class=\"n-item\"><b>Book notes</b><small>Yesterday \u00b7 Chapter 3 was\u2026</small></div>\n            <div class=\"n-item\"><b>Standup</b><small>Mon \u00b7 Shipped the export\u2026</small></div>\n            <div class=\"n-item\"><b>Packing list</b><small>12/9 \u00b7 Passport, charger\u2026</small></div>\n            <div class=\"n-item\"><b>Sourdough</b><small>12/2 \u00b7 500g flour, 350g\u2026</small></div>\n          </div>\n          <div class=\"n-edit\" id=\"editor\" tabindex=\"0\" aria-label=\"Interactive Notes demo. Click and type Markdown.\">\n            <div class=\"n-date\">December 14, 2026 at 9:41 AM</div>\n            <div id=\"lines\"></div>\n            <input class=\"ed-input\" id=\"edInput\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" aria-label=\"Type Markdown\">\n            <div class=\"play-hint\" id=\"playHint\"><span class=\"live\"></span><span id=\"playHintText\">demo playing \u00b7 click to type yourself</span></div>\n          </div>\n        </div>\n      </div>\n    </div>\n  </div>\n\n  <div class=\"marquee\" aria-hidden=\"true\">\n    <div class=\"marquee-track\" id=\"marquee\"></div>\n  </div>\n</section>\n\n<!-- MARKDOWN CHEAT SHEET -->\n<section class=\"nm-sec\" id=\"markdown\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">01 \u00b7 THE SHORTHAND</span>\n      <h2>Type the marker.<br>Press space. <i>Poof.</i></h2>\n      <p class=\"lede\">Every marker becomes Notes' own formatting, pressed through Notes' own Format menu. Nothing foreign is stored in your note, so it looks right on your iPhone and iPad too.</p>\n    </div>\n    <div class=\"cheat rv\" id=\"cheat\"></div>\n    <p class=\"flip-tip rv\">\u2191 hover (or tap) a card to see what you get</p>\n  </div>\n</section>\n\n<!-- BEFORE / AFTER -->\n<section class=\"nm-sec\" style=\"padding-top:60px\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">02 \u00b7 WHAT YOU TYPE VS. WHAT YOU KEEP</span>\n      <h2>Drag the line.<br>Watch the <i>asterisks</i> go.</h2>\n    </div>\n    <div class=\"ba rv\" id=\"ba\">\n      <span class=\"ba-tag l\">what you type</span>\n      <span class=\"ba-tag r\">what Notes saves</span>\n      <div class=\"ba-pane ba-raw\"><div class=\"ba-col\">\n<div><span class=\"m\"># </span>Trip to Lisbon</div>\n<div><span class=\"m\">## </span>Before we go</div>\n<div><span class=\"m\">[x] </span>Book the flat in Alfama</div>\n<div><span class=\"m\">[] </span>Tram 28 tickets <span class=\"m\">@friday 9am</span></div>\n<div><span class=\"m\">[] </span>Pack the <span class=\"m\">**</span>good<span class=\"m\">**</span> camera</div>\n<div><span class=\"m\">&gt; </span>Past\u00e9is de nata are <span class=\"m\">==</span>non\u2011negotiable<span class=\"m\">==</span></div>\n<div><span class=\"m\">---</span></div>\n<div>Ask about <span class=\"m\">*</span>fado<span class=\"m\">*</span> nights</div>\n      </div></div>\n      <div class=\"ba-pane ba-fmt\"><div class=\"ba-col\">\n<div class=\"title\">Trip to Lisbon</div>\n<div class=\"h\">Before we go</div>\n<div class=\"ck d\">Book the flat in Alfama</div>\n<div class=\"ck\">Tram 28 tickets \u23f0</div>\n<div class=\"ck\">Pack the <b>good</b> camera</div>\n<div class=\"q\"><span>Past\u00e9is de nata are <mark>non\u2011negotiable</mark></span></div>\n<div class=\"hr\"></div>\n<div>Ask about <i>fado</i> nights</div>\n      </div></div>\n      <div class=\"ba-handle\" id=\"baHandle\"><div class=\"ba-knob\" role=\"slider\" tabindex=\"0\" aria-label=\"Compare raw Markdown and formatted note\" aria-valuemin=\"0\" aria-valuemax=\"100\" aria-valuenow=\"50\">\u21d4</div></div>\n    </div>\n  </div>\n</section>\n\n<!-- FEATURES -->\n<section class=\"nm-sec\" id=\"features\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">03 \u00b7 BEYOND MARKDOWN</span>\n      <h2>Notes, but with<br>a <i>few more tricks</i> up its sleeve.</h2>\n      <p class=\"lede\">Try the shortcuts on this page. The keycaps press themselves.</p>\n    </div>\n\n    <div class=\"bento\">\n      <div class=\"tile t-a rv\">\n        <div class=\"kb\"><kbd class=\"cap\" data-key=\"Meta\">\u2318</kbd><kbd class=\"cap\" data-key=\"s\">S</kbd></div>\n        <h3>Search that actually finds it</h3>\n        <p>Only notes containing every word you type, with each match shown in context. No more scrolling through forty \"meeting\" notes.</p>\n        <div class=\"search-mock\">\n          <div class=\"q\"><svg width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke-width=\"2.2\"><circle cx=\"11\" cy=\"11\" r=\"7\"/><path d=\"M20 20l-4-4\"/></svg><span class=\"typing\" id=\"sq\"></span></div>\n          <div id=\"sr\"></div>\n        </div>\n      </div>\n\n      <div class=\"tile t-b dark rv\">\n        <div class=\"kb\"><kbd class=\"cap\" data-key=\"Alt\">\u2325</kbd><kbd class=\"cap\" data-key=\"Meta\">\u2318</kbd><kbd class=\"cap\" data-key=\"m\">M</kbd></div>\n        <h3>Search from anywhere</h3>\n        <p>In Safari, in Xcode, in a spreadsheet. The same search pops up over whatever you're doing, and Return opens the note.</p>\n        <div class=\"mini\" style=\"margin-top:26px\">\n          <div>\ud83d\udcc4 <span>flight confirmation</span></div>\n          <div>\ud83d\udcc4 <span>wifi password</span></div>\n          <div>\ud83d\udcc4 <span>dentist</span></div>\n        </div>\n      </div>\n\n      <div class=\"tile t-c gold rv\">\n        <div class=\"kb\"><kbd class=\"cap\" data-key=\"Meta\">\u2318</kbd><kbd class=\"cap\" data-key=\"r\">R</kbd></div>\n        <h3>Backlinks</h3>\n        <p>Every note that links to the one you're reading. Link with <code style=\"font-family:var(--mono)\">&gt;&gt;</code> or the slash menu.</p>\n        <div class=\"bl\"><div>Book notes</div><div>Reading list 2026</div><div>Gift ideas</div></div>\n      </div>\n\n      <div class=\"tile t-d rv\">\n        <div class=\"kb\"><kbd class=\"cap\" data-key=\"/\">/</kbd></div>\n        <h3>Slash commands &amp; templates</h3>\n        <p>Every note in a folder called <b>Templates</b> shows up here. <code style=\"font-family:var(--mono)\">{{date}}</code> fills itself in.</p>\n        <div class=\"slash\" id=\"slash\"></div>\n      </div>\n\n      <div class=\"tile t-e dark rv\">\n        <div class=\"kb\"><kbd class=\"cap\" data-key=\"Meta\">\u2318</kbd><kbd class=\"cap\" data-key=\"j\">J</kbd></div>\n        <h3>Jump palette</h3>\n        <p>Recent notes, any note, folders, <code style=\"font-family:var(--mono)\">#tags</code> and NoteMark commands, a few keystrokes away.</p>\n        <div class=\"mini\" style=\"margin-top:20px\">\n          <div>\u21b5 <span>Weekend plan</span></div>\n          <div>\u25a4 <span>Trips</span></div>\n          <div># <span>ideas</span></div>\n        </div>\n      </div>\n\n      <div class=\"tile t-f rv\">\n        <h3>A format bar right at your pointer</h3>\n        <p>Select text and a little bar pops up where your pointer is: bold, italic, underline, strikethrough, link, and highlight in Notes' current highlight color. The color wheel opens Notes' own color panel to pick another.</p>\n        <div class=\"fbar\" id=\"fbar\">\n          <button title=\"Bold\">B</button><button title=\"Italic\" style=\"font-style:italic;font-family:var(--serif);font-size:19px\">I</button><button title=\"Underline\" style=\"text-decoration:underline\">U</button><button title=\"Strikethrough\" style=\"text-decoration:line-through\">S</button><button title=\"Link\">\ud83d\udd17</button>\n          <span class=\"sep\"></span>\n        </div>\n        <div class=\"paint-demo\">Spin the wheel, <span id=\"paint\">paint this line</span>.</div>\n      </div>\n\n      <div class=\"tile t-g rv\">\n        <h3>Little things that add up</h3>\n        <div class=\"mini\">\n          <div><span>:fire</span> &nbsp;emoji suggestions as you type \ud83d\udd25</div>\n          <div><span>/callout</span> &nbsp;\ud83d\udca1 \u26a0\ufe0f \u2139\ufe0f \u2705 boxes and <span>/toggle</span> sections</div>\n          <div><span>/collapse</span> &nbsp;fold every section at once, <span>/expand</span> to open them</div>\n          <div><span>/table</span> &nbsp;tables, today's date and time from the slash menu</div>\n          <div><span>@tomorrow 3pm</span> &nbsp;turns a line into an Apple Reminder \u23f0</div>\n          <div><span>https://\u2026</span> &nbsp;pasted links get the page's real title</div>\n          <div><span>Enabled</span> &nbsp;pause it anytime from the menu bar</div>\n          <div><span>\u26a0\ufe0e</span> &nbsp;the icon tells you if a macOS update breaks something</div>\n        </div>\n      </div>\n    </div>\n  </div>\n</section>\n\n<!-- PRIVACY -->\n<section>\n  <div class=\"nm-wrap\">\n    <div class=\"privacy rv\">\n      <div class=\"lock-big\">\u00a7</div>\n      <span class=\"kicker\" style=\"color:var(--gold)\">04 \u00b7 YOUR NOTES ARE YOURS</span>\n      <h2>Nothing leaves<br>your <i>Mac</i>. Ever.</h2>\n      <p class=\"lede\">NoteMark doesn't copy your notes, sync them anywhere, or phone home. It just presses buttons Notes already has.</p>\n      <div class=\"p-grid\">\n        <div>\n          <div class=\"p-ico\"><svg width=\"22\" height=\"22\" viewBox=\"0 0 24 24\"><rect x=\"4\" y=\"10\" width=\"16\" height=\"11\" rx=\"2\"/><path d=\"M8 10V7a4 4 0 018 0v3\"/></svg></div>\n          <h4>Stays in Notes</h4>\n          <p>Your notes stay in Apple Notes and iCloud, as ordinary Notes formatting. Delete NoteMark tomorrow and nothing changes.</p>\n        </div>\n        <div>\n          <div class=\"p-ico\"><svg width=\"22\" height=\"22\" viewBox=\"0 0 24 24\"><path d=\"M3 12h4l3-8 4 16 3-8h4\"/></svg></div>\n          <h4>No tracking</h4>\n          <p>No analytics, no usage stats, no account. Update checks stay off until you say yes.</p>\n        </div>\n        <div>\n          <div class=\"p-ico\"><svg width=\"22\" height=\"22\" viewBox=\"0 0 24 24\"><path d=\"M12 3l8 4v5c0 5-3.5 8-8 9-4.5-1-8-4-8-9V7z\"/><path d=\"M9 12l2 2 4-4\"/></svg></div>\n          <h4>No keylogging</h4>\n          <p>It reads the marker you just typed in Notes and nothing else. No Input Monitoring permission, ever.</p>\n        </div>\n      </div>\n    </div>\n  </div>\n</section>\n\n<!-- PRICING -->\n<section class=\"nm-sec\" id=\"pricing\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">05 \u00b7 PRICING</span>\n      <h2>Pay once.<br><i>Keep it.</i></h2>\n      <p class=\"lede\">No subscription, no account. Try every feature free for 14 days, then buy a license for your Macs. Launch buyers get 40% off.</p>\n    </div>\n    <div class=\"price-grid\">\n      <div class=\"price-card rv\">\n        <span class=\"sale-badge\">\ud83c\udf84 HOLIDAY LAUNCH SALE</span>\n        <div class=\"price-row\">\n          <div class=\"price-now\"><sup>$</sup>5.99</div>\n          <div class=\"price-was\"><s>$9.99</s><small>save $4 \u00b7 USD</small></div>\n        </div>\n        <p class=\"price-terms\">One-time purchase \u00b7 up to 3 Macs</p>\n        <ul class=\"price-list\">\n          <li>Every feature on this page, nothing held back</li>\n          <li>14-day free trial, no credit card</li>\n          <li>All 1.x updates included</li>\n          <li>Use it on up to 3 of your Macs</li>\n          <li>30-day money-back guarantee</li>\n        </ul>\n        <div class=\"price-cta\">\n          <a class=\"nm-btn nm-btn-gold nm-buy-deal\" href=\"#\" data-buy>Buy NoteMark \u00b7 US$5.99 <s>US$9.99</s><span class=\"off\">\u221240%</span></a>\n          <a class=\"nm-btn nm-btn-ghost\" href=\"#download\" data-dl>Download the free trial</a>\n          <p class=\"buy-note\" id=\"buyNote\"></p>\n        </div>\n        <p class=\"fine\">Launch price for a limited time. Sales tax or VAT is added at checkout where it applies.</p>\n      </div>\n      <div class=\"inbox rv\">\n        <h3>What's in the box</h3>\n        <div class=\"inbox-grid\">\n          <div><span># ## ###</span>Titles, headings, subheadings</div>\n          <div><span>[] [x]</span>Checklists</div>\n          <div><span>**  *  ~~</span>Bold, italic, strikethrough</div>\n          <div><span>==</span>Highlights</div>\n          <div><span>``` &gt; ---</span>Code, quotes, dividers</div>\n          <div><span>[a](url)</span>Links, auto-titled pastes</div>\n          <div><span>\u2318S</span>Search in Notes</div>\n          <div><span>\u2325\u2318M</span>Search from any app</div>\n          <div><span>\u2318R</span>Backlinks</div>\n          <div><span>\u2318J</span>Jump palette</div>\n          <div><span>/</span>Slash commands &amp; templates</div>\n          <div><span>/callout</span>Callouts &amp; toggles</div>\n          <div><span>:fire</span>Emoji suggestions</div>\n          <div><span>@tomorrow</span>Apple Reminders</div>\n          <div><span>Aa</span>Format bar &amp; highlight colors</div>\n          <div><span>\u21bb</span>One-click updates</div>\n        </div>\n        <p class=\"compare\">Syncs through iCloud like any note, so your formatting shows up on iPhone and iPad too.</p>\n      </div>\n    </div>\n  </div>\n</section>\n\n<!-- INSTALL -->\n<section class=\"nm-sec\" id=\"install\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">06 \u00b7 SET UP IN A MINUTE</span>\n      <h2>Four steps.<br><i>Then just type.</i></h2>\n    </div>\n    <div class=\"steps\">\n      <div class=\"step rv\"><span class=\"tape\"></span><h4>Download</h4><p>Open the <code>.dmg</code> and drag NoteMark into Applications.</p></div>\n      <div class=\"step rv\"><span class=\"tape\"></span><h4>Open it</h4><p>A <code>#</code> appears in your menu bar. If macOS hesitates, right\u2011click NoteMark and choose Open once.</p></div>\n      <div class=\"step rv\"><span class=\"tape\"></span><h4>Let it talk to Notes</h4><p>Grant the one permission it asks for (details below), then quit and reopen NoteMark.</p></div>\n      <div class=\"step rv\"><span class=\"tape\"></span><h4>Open Notes</h4><p>Type <code>#</code> and a space. That's it, you're in.</p></div>\n    </div>\n    <div class=\"perm rv\">\n      <b>Where's the permission?</b> On macOS 26 and earlier: <b>System Settings \u203a Privacy &amp; Security \u203a Accessibility</b>, turn on NoteMark.\n      On macOS 27: <b>Privacy &amp; Security \u203a System &amp; App Protection Override</b>, add NoteMark, click <b>Choose Apps</b>, add <b>Notes</b> only and set it to <b>Always</b>.\n    </div>\n  </div>\n</section>\n\n<!-- FAQ -->\n<section class=\"nm-sec\" id=\"faq\">\n  <div class=\"nm-wrap\">\n    <div class=\"nm-sec-head rv\">\n      <span class=\"kicker\">07 \u00b7 GOOD QUESTIONS</span>\n      <h2>Asked &amp; <i>answered</i>.</h2>\n    </div>\n    <div class=\"faq rv\">\n      <details><summary>Is this a new notes app?<span class=\"pm\">+</span></summary><p>No. You keep using Apple Notes exactly as you do now. NoteMark sits in the menu bar and only steps in when you type a marker in Notes (or press \u2325\u2318M to search).</p></details>\n      <details><summary>What do I need?<span class=\"pm\">+</span></summary><p>A Mac on macOS 14 Sonoma or later and the built\u2011in Notes app. Highlights need macOS 15 Sequoia or later, because that's when Notes added them.</p></details>\n      <details><summary>Why does it need Accessibility access?<span class=\"pm\">+</span></summary><p>To read the marker you just typed and press the matching item in Notes' Format menu. It does not monitor your keyboard; \u2318S, \u2318R, \u2318J and \u2325\u2318M are ordinary shortcuts.</p></details>\n      <details><summary>Will my formatting show up on iPhone and iPad?<span class=\"pm\">+</span></summary><p>Yes. NoteMark is Mac only, but what it creates is regular Notes formatting, so it syncs through iCloud and looks the same everywhere.</p></details>\n      <details><summary>Does it work with other keyboard layouts?<span class=\"pm\">+</span></summary><p>Yes. Formatting goes through Notes' menus rather than key codes, so layouts don't matter. With the Korean input source, \u20a9\u20a9\u20a9 works like ``` for code blocks.</p></details>\n      <details><summary>Why would it ask for Full Disk Access?<span class=\"pm\">+</span></summary><p>Only for backlinks, and only if you want them. NoteMark opens Notes' database read\u2011only to find which notes link to which. Everything else works without it.</p></details>\n      <details><summary>Can I pause it?<span class=\"pm\">+</span></summary><p>Any time. Flip the Enabled switch in the menu bar icon.</p></details>\n      <details><summary>How do updates work?<span class=\"pm\">+</span></summary><p>NoteMark asks once whether it may check for updates. If you say yes, it lets you know when a new version is out and installs it with one click.</p></details>\n      <details><summary>How much does it cost?<span class=\"pm\">+</span></summary><p>US$9.99 once, for up to 3 Macs. During the holiday launch sale it's US$5.99. There's no subscription and no account.</p></details>\n      <details><summary>How does the free trial work?<span class=\"pm\">+</span></summary><p>Download NoteMark and every feature works for 14 days, no credit card needed. When you buy, you get a license key by email; paste it into NoteMark to keep going.</p></details>\n      <details><summary>Can I use it on more than one Mac?<span class=\"pm\">+</span></summary><p>Yes, one license covers up to 3 Macs you use. Moved to a new Mac? Free up the old one and activate the new one.</p></details>\n      <details><summary>What if it's not for me?<span class=\"pm\">+</span></summary><p>Ask for a refund within 30 days of buying and you'll get your money back, no questions asked. Just email <a class=\"nm-mail\" href=\"mailto:support@notemark.shop\">support@notemark.shop</a>.</p></details>\n      <details><summary>How do I get help?<span class=\"pm\">+</span></summary><p>Email <a class=\"nm-mail\" href=\"mailto:support@notemark.shop\">support@notemark.shop</a> with a question, a bug, a lost license key or an idea. A real person reads every message.</p></details>\n    </div>\n  </div>\n</section>\n\n<!-- FINAL CTA -->\n<section class=\"final ruled\" id=\"download\">\n  <div class=\"sticky-note sn1\">remember: <b>#</b> + space = title</div>\n  <div class=\"sticky-note sn2\">\u2318S finds <i>everything</i></div>\n  <div class=\"sticky-note sn3\">[] buy milk @tomorrow</div>\n  <div class=\"nm-wrap\">\n    <span class=\"kicker\">14-DAY FREE TRIAL \u00b7 LAUNCH PRICE US$5.99</span>\n    <h2>Go make<br>some <i>notes</i>.</h2>\n    <div class=\"cta-row\" style=\"margin-top:40px\">\n      <a class=\"nm-btn nm-btn-ink\" href=\"https://github.com/arvindkumar-k/NoteMark-releases/releases/latest\" id=\"dlBtn\" style=\"font-size:17px;padding:16px 28px\">\n        <svg width=\"16\" height=\"18\" viewBox=\"0 0 16 20\" fill=\"currentColor\"><path d=\"M13.3 10.6c0-2.4 2-3.6 2.1-3.7-1.2-1.7-3-1.9-3.6-1.9-1.5-.2-3 .9-3.8.9-.8 0-2-.9-3.3-.9C3 5 1.4 6 .6 7.6c-1.8 3.1-.5 7.6 1.3 10.1.8 1.2 1.8 2.6 3.2 2.5 1.3-.1 1.8-.8 3.3-.8s2 .8 3.3.8c1.4 0 2.3-1.2 3.1-2.5 1-1.4 1.4-2.8 1.4-2.9 0 0-2.9-1.1-2.9-4.2zM10.9 3.4c.7-.9 1.2-2 1-3.2-1 0-2.2.7-3 1.5-.6.7-1.2 1.9-1 3.1 1.1.1 2.3-.6 3-1.4z\"/></svg>\n        Download free trial\n      </a>\n      <a class=\"nm-btn nm-btn-ghost nm-buy-deal\" href=\"#\" data-buy style=\"font-size:17px;padding:16px 28px\">Buy \u00b7 US$5.99 <s>US$9.99</s><span class=\"off\">\u221240%</span></a>\n    </div>\n    <p class=\"nm-specs\">Universal .dmg \u00b7 macOS 14 Sonoma or later \u00b7 one-time, up to 3 Macs</p>\n    <p class=\"nm-specs\">Questions? <a class=\"nm-mail\" href=\"mailto:support@notemark.shop\">support@notemark.shop</a></p>\n  </div>\n</section>\n\n<footer>\n  <div class=\"nm-wrap\">\n    <a class=\"nm-brand\" href=\"#top\"><span class=\"brand-mark\">#</span>NoteMark</a>\n    <span class=\"sig\">made somewhere along a distracted journey</span>\n    <nav>\n      <a href=\"#features\">Features</a>\n      <a href=\"#pricing\">Pricing</a>\n      <a href=\"#faq\">FAQ</a>\n      <a href=\"mailto:support@notemark.shop\">Support</a>\n      <a href=\"https://github.com/arvindkumar-k/NoteMark-releases/releases\">Releases</a>\n      <a href=\"https://distractedjourney.ca/\">Distracted Journey</a>\n    </nav>\n  </div>\n</footer>\n\n</div>";m.parentNode.replaceChild(t.firstElementChild,m);})();
(function () {
  var root = document.getElementById('nm');
  var reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var DL = document.getElementById('dlBtn').getAttribute('href');
  root.querySelectorAll('[data-dl]').forEach(function (a) { a.setAttribute('href', DL); });

  /* ---- buy buttons: set BUY_URL to the Polar checkout link once the store is live ---- */
  var BUY_URL = '';
  root.querySelectorAll('[data-buy]').forEach(function (a) {
    if (BUY_URL) { a.setAttribute('href', BUY_URL); return; }
    a.setAttribute('href', '#pricing');
    a.addEventListener('click', function (e) {
      var note = document.getElementById('buyNote');
      note.textContent = 'Checkout opens in a few days. Until then, the download works in full, so grab it now and buy at the launch price when the store goes live.';
      if (a.closest('.price-cta')) e.preventDefault();
    });
  });

  /* ---- headline melt ---- */
  setTimeout(function () { document.getElementById('melt').classList.add('done'); }, reduce ? 0 : 1100);

  /* ---- marquee ---- */
  var mq = [['#','Title'],['##','Heading'],['[]','Checklist'],['**bold**','bold'],['==hl==','highlight'],['```','Code'],['>','Quote'],['---','Divider'],['⌘S','Search'],['⌘R','Backlinks'],['⌘J','Jump'],['/','Templates'],[':tada:','🎉'],['@tomorrow','Reminder']];
  var html = '';
  for (var r = 0; r < 2; r++) mq.forEach(function (p) { html += '<span><kbd>' + esc(p[0]) + '</kbd><em>→ ' + esc(p[1]) + '</em></span>'; });
  document.getElementById('marquee').innerHTML = html;

  function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]; }); }

  /* ---- cheat sheet ---- */
  var cheat = [
    ['#', 'Space', 'Title', '<span class="res title">Title</span>'],
    ['##', 'Space', 'Heading', '<span class="res h">Heading</span>'],
    ['###', 'Space', 'Subheading', '<span class="res sh">Subheading</span>'],
    ['[]', 'Space', 'Checklist', '<span class="res">◯ Buy flowers</span>'],
    ['[x]', 'Space', 'Checked item', '<span class="res">● <s style="opacity:.6">Water plants</s></span>'],
    ['```', 'Space', 'Code block', '<span class="res"><code>npm run dev</code></span>'],
    ['>', 'Space', 'Block quote', '<span class="res" style="border-left:3px solid var(--gold);padding-left:10px">Be curious.</span>'],
    ['---', 'Space', 'Divider', '<span class="res" style="display:block;height:1px;background:#6b6352;margin-top:12px"></span>'],
    ['**b**', '', 'Bold', '<span class="res"><b>bold</b></span>'],
    ['*i*', '', 'Italic', '<span class="res"><i>italic</i></span>'],
    ['~~s~~', '', 'Strikethrough', '<span class="res"><s>struck</s></span>'],
    ['==h==', '', 'Highlight', '<span class="res"><mark>highlight</mark></span>'],
    ['[a](url)', '', 'Link', '<span class="res"><a>a link</a></span>'],
    [':tada:', '', 'Emoji', '<span class="res" style="font-size:30px">🎉</span>']
  ];
  document.getElementById('cheat').innerHTML = cheat.map(function (c) {
    return '<div class="card-flip" tabindex="0"><div class="inner">' +
      '<div class="face front"><span class="k">' + esc(c[0]) + (c[1] ? '<small>+ ' + c[1] + '</small>' : '') + '</span><span class="lbl">you type</span></div>' +
      '<div class="face back">' + c[3] + '<span class="lbl">' + c[2] + '</span></div>' +
      '</div></div>';
  }).join('');
  root.querySelectorAll('.card-flip').forEach(function (el) {
    el.addEventListener('click', function () { el.classList.toggle('on'); });
  });

  /* ---- interactive Notes editor ---- */
  var linesEl = document.getElementById('lines');
  var input = document.getElementById('edInput');
  var editor = document.getElementById('editor');
  var hint = document.getElementById('playHint');
  var hintText = document.getElementById('playHintText');
  var lines = []; // {type, text, done}
  var cur = { type: 'p', text: '' };
  var userMode = false;
  var blockRules = [
    [/^#$/, 't-title'], [/^##$/, 't-h'], [/^###$/, 't-sh'], [/^\[\]$/, 't-check'], [/^\[ \]$/, 't-check'],
    [/^\[x\]$/i, 't-check done'], [/^```$/, 't-code'], [/^₩₩₩$/, 't-code'], [/^>$/, 't-quote'], [/^---$/, 't-hr'], [/^[-*]$/, 't-bullet']
  ];
  var emoji = { tada: '🎉', fire: '🔥', heart: '❤️', rocket: '🚀', smile: '😄', star: '⭐️', coffee: '☕️', sparkles: '✨', check: '✅', bulb: '💡', warning: '⚠️', thumbsup: '👍', eyes: '👀', pizza: '🍕', sun: '☀️' };

  function inline(t) {
    var s = esc(t);
    s = s.replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>')
         .replace(/(^|[^*])\*([^*\s][^*]*)\*(?!\*)/g, '$1<i>$2</i>')
         .replace(/~~([^~]+)~~/g, '<s>$1</s>')
         .replace(/==([^=]+)==/g, '<mark>$1</mark>')
         .replace(/`([^`]+)`/g, '<code>$1</code>')
         .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, '<a>$1</a>')
         .replace(/:([a-z]+):/g, function (m, k) { return emoji[k] || m; })
         .replace(/(@(?:today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)(?: \d{1,2}(?:am|pm))?)$/i, '<span class="raw">$1</span>');
    return s;
  }
  function render(flashLast) {
    var out = lines.map(function (l, i) {
      var cls = 'ed-line ' + (l.type === 'p' ? '' : l.type) + (flashLast === i ? ' flash' : '');
      return '<div class="' + cls + '">' + (l.type === 't-hr' ? '' : (inline(l.text) || '&#8203;')) + '</div>';
    });
    var cc = 'ed-line ' + (cur.type === 'p' ? '' : cur.type) + (flashLast === 'cur' ? ' flash' : '');
    out.push('<div class="' + cc + '">' + (cur.type === 't-hr' ? '' : inline(cur.text)) + '<span class="caret"></span></div>');
    linesEl.innerHTML = out.join('');
  }
  function typeChar(ch) {
    if (ch === ' ' && cur.type === 't-check' && /^\[x\]$/i.test(cur.text)) { cur.type = 't-check done'; cur.text = ''; render('cur'); return; }
    if (ch === ' ' && cur.type === 'p') {
      for (var i = 0; i < blockRules.length; i++) {
        if (blockRules[i][0].test(cur.text)) {
          cur.type = blockRules[i][1]; cur.text = '';
          if (cur.type === 't-hr') { lines.push(cur); cur = { type: 'p', text: '' }; render(lines.length - 1); }
          else render('cur');
          return;
        }
      }
    }
    var before = cur.text;
    cur.text += ch;
    // reminder: done on Return; emoji/inline conversion is shown live
    render(inline(before) !== inline(cur.text) && /[*=~`)\:]$/.test(ch) && inline(cur.text).indexOf('<') !== -1 ? 'cur' : null);
  }
  function enter() {
    var reminder = /@(today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday)( \d{1,2}(am|pm))?$/i;
    if (reminder.test(cur.text)) cur.text = cur.text.replace(reminder, '').replace(/\s+$/, '') + ' ⏰';
    if (cur.type === 't-code' && cur.text === '') { cur.type = 'p'; render(); return; }
    var keep = /t-check|t-code|t-bullet|t-quote/.test(cur.type) && cur.text !== '' ? cur.type.replace(' done', '') : 'p';
    lines.push(cur); cur = { type: keep, text: '' };
    if (lines.length > 11) lines.shift();
    render(lines.length - 1);
  }
  function backspace() {
    if (cur.text.length) cur.text = cur.text.slice(0, -1);
    else if (cur.type !== 'p') cur.type = 'p';
    else if (lines.length) { cur = lines.pop(); }
    render();
  }

  // Autoplay script
  var script = [
    '# Weekend plan\n',
    '## Saturday\n',
    '[] Farmers market @saturday 9am\n',
    '[x] Return library books\n',
    'Try the **new** bakery, the ==cardamom buns== :fire:\n',
    '> Rest is productive too.\n',
    '---',
    '```npm run build\n\n',
    'Ask ~~Sam~~ Alex about *the* trip\n'
  ].join('');
  var si = 0, timer = null;
  function step() {
    if (userMode) return;
    if (si >= script.length) { timer = setTimeout(function () { lines = []; cur = { type: 'p', text: '' }; si = 0; render(); step(); }, 3800); return; }
    var ch = script[si++];
    if (ch === '\n') enter(); else typeChar(ch);
    var d = ch === '\n' ? 380 : ch === ' ' ? 110 : 45 + Math.random() * 60;
    timer = setTimeout(step, reduce ? 5 : d);
  }
  function startUser() {
    if (!userMode) {
      userMode = true; clearTimeout(timer);
      lines = []; cur = { type: 'p', text: '' }; render();
      hint.classList.add('mine'); hintText.textContent = 'your turn · try # space, [] space, **bold**';
    }
    input.focus({ preventScroll: true });
  }
  editor.addEventListener('click', startUser);
  editor.addEventListener('keydown', function (e) { if (!userMode && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); startUser(); } });
  input.addEventListener('keydown', function (e) {
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.key === 'Enter') { e.preventDefault(); enter(); }
    else if (e.key === 'Backspace') { e.preventDefault(); backspace(); }
  });
  input.addEventListener('input', function () {
    var v = input.value; input.value = '';
    for (var i = 0; i < v.length; i++) typeChar(v[i]);
  });
  render();
  // start the demo when it scrolls into view
  var started = false;
  new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting && !started) { started = true; setTimeout(step, 700); } }); }, { threshold: .3 }).observe(editor);

  /* ---- search mock ---- */
  var queries = [
    ['lisbon tram', [['Trip to Lisbon', 'Tram <em>28</em> tickets… <em>Lisbon</em> old town'], ['Packing list', 'adapter for <em>Lisbon</em>, <em>tram</em> card']]],
    ['wifi cabin', [['Cabin weekend', 'the <em>wifi</em> password is on the fridge'], ['House notes', '<em>cabin</em> router: <em>wifi</em>‑guest']]],
    ['sourdough starter', [['Sourdough', 'feed the <em>starter</em> at 9pm… <em>sourdough</em> loaf']]]
  ];
  var sq = document.getElementById('sq'), sr = document.getElementById('sr'), qi = 0;
  function runQuery() {
    var q = queries[qi % queries.length], k = 0; qi++;
    sr.innerHTML = ''; sq.textContent = '';
    (function t() {
      if (k <= q[0].length) { sq.textContent = q[0].slice(0, k++); setTimeout(t, 70); return; }
      sr.innerHTML = q[1].map(function (r, i) { return '<div class="r' + (i === 0 ? ' sel' : '') + '"><b>' + r[0] + '</b><span>' + r[1] + '</span></div>'; }).join('');
      setTimeout(runQuery, 3200);
    })();
  }
  runQuery();

  /* ---- slash menu ---- */
  var slashItems = [['T', 'Title', '#'], ['H', 'Heading', '##'], ['☑', 'Checklist', '[]'], ['{}', 'Code Block', '```'], ['💡', 'Callout', ''], ['📄', 'Meeting notes', 'template'], ['📅', 'Today’s date', '{{date}}']];
  var slashEl = document.getElementById('slash'), slI = 0;
  function drawSlash() {
    slashEl.innerHTML = slashItems.slice(0, 5).map(function (it, i) {
      var idx = (slI + i) % slashItems.length; it = slashItems[idx];
      return '<div class="' + (i === 0 ? 'sel' : '') + '"><i>' + it[0] + '</i>' + it[1] + '<small>' + esc(it[2]) + '</small></div>';
    }).join('');
    slI++;
  }
  drawSlash(); setInterval(drawSlash, 1600);

  /* ---- format bar paint: one highlight dot in the current color, plus a color wheel ---- */
  var colors = [['mint', '#bdf0d8'], ['purple', '#d9c8ff'], ['pink', '#ffc8e1'], ['orange', '#ffd5a8'], ['blue', '#c4dcff']], ci = 0;
  var fbar = document.getElementById('fbar'), paint = document.getElementById('paint');
  var dot = document.createElement('button');
  dot.className = 'sw on'; dot.title = 'Highlight'; dot.setAttribute('aria-label', 'Highlight in the current color');
  var wheel = document.createElement('button');
  wheel.className = 'sw wheel'; wheel.title = 'Choose highlight color'; wheel.setAttribute('aria-label', 'Choose highlight color');
  function setColor(i) { ci = i % colors.length; dot.style.background = colors[ci][1]; dot.title = 'Highlight (' + colors[ci][0] + ')'; }
  dot.addEventListener('click', function () { paint.style.background = paint.style.background ? '' : colors[ci][1]; });
  wheel.addEventListener('click', function () { setColor(ci + 1); paint.style.background = colors[ci][1]; });
  fbar.appendChild(dot); fbar.appendChild(wheel);
  setColor(0); paint.style.background = colors[0][1];

  /* ---- keycaps react to the real keyboard ---- */
  function caps(key, down) {
    root.querySelectorAll('kbd.cap').forEach(function (k) {
      if (k.dataset.key.toLowerCase() === key.toLowerCase()) k.classList.toggle('down', down);
    });
  }
  window.addEventListener('keydown', function (e) { if (document.activeElement !== input) caps(e.key, true); });
  window.addEventListener('keyup', function (e) { caps(e.key, false); if (e.key === 'Meta') root.querySelectorAll('kbd.cap.down').forEach(function (k) { k.classList.remove('down'); }); });
  window.addEventListener('blur', function () { root.querySelectorAll('kbd.cap.down').forEach(function (k) { k.classList.remove('down'); }); });
  // gentle idle demo: press the caps in sequence
  if (!reduce) {
    var seqs = [['Meta', 's'], ['Alt', 'Meta', 'm'], ['Meta', 'r'], ['/'], ['Meta', 'j']], sx = 0;
    setInterval(function () {
      var s = seqs[sx++ % seqs.length];
      s.forEach(function (k, i) { setTimeout(function () { caps(k, true); }, i * 120); });
      setTimeout(function () { s.forEach(function (k) { caps(k, false); }); }, 700);
    }, 2400);
  }

  /* ---- before / after slider ---- */
  var ba = document.getElementById('ba'), knob = ba.querySelector('.ba-knob'), dragging = false;
  function setSplit(p) { p = Math.max(4, Math.min(96, p)); ba.style.setProperty('--split', p + '%'); knob.setAttribute('aria-valuenow', Math.round(p)); }
  function fromEvent(e) { var r = ba.getBoundingClientRect(); var x = (e.touches ? e.touches[0].clientX : e.clientX) - r.left; setSplit(x / r.width * 100); }
  ba.addEventListener('pointerdown', function (e) { dragging = true; fromEvent(e); ba.setPointerCapture && ba.setPointerCapture(e.pointerId); });
  window.addEventListener('pointermove', function (e) { if (dragging) fromEvent(e); });
  window.addEventListener('pointerup', function () { dragging = false; });
  knob.addEventListener('keydown', function (e) {
    var v = +knob.getAttribute('aria-valuenow');
    if (e.key === 'ArrowLeft') { setSplit(v - 5); e.preventDefault(); }
    if (e.key === 'ArrowRight') { setSplit(v + 5); e.preventDefault(); }
  });
  // sweep once when it comes into view
  var swept = false;
  new IntersectionObserver(function (es) {
    es.forEach(function (e) {
      if (e.isIntersecting && !swept && !reduce) {
        swept = true; var t0 = performance.now();
        (function anim(t) { var k = Math.min(1, (t - t0) / 1800); setSplit(50 + Math.sin(k * Math.PI * 2) * 32 * (1 - k * .6)); if (k < 1 && !dragging) requestAnimationFrame(anim); })(t0);
      }
    });
  }, { threshold: .5 }).observe(ba);

  /* ---- reveal on scroll ---- */
  var io = new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } }); }, { threshold: .12 });
  root.querySelectorAll('.rv').forEach(function (el, i) { el.style.transitionDelay = (i % 4) * 70 + 'ms'; io.observe(el); });

  /* ---- markdown marker trail (desktop only) ---- */
  if (!reduce && window.matchMedia('(pointer: fine)').matches) {
    var marks = ['#', '*', '**', '==', '~~', '>', '[]', '`', '/'], last = 0;
    window.addEventListener('pointermove', function (e) {
      var now = performance.now(); if (now - last < 90) return; last = now;
      if (e.target.closest && e.target.closest('.mac, .ba, .tile, .card-flip')) return;
      var s = document.createElement('span'); s.className = 'trail';
      s.textContent = marks[Math.floor(Math.random() * marks.length)];
      s.style.left = e.clientX + 8 + 'px'; s.style.top = e.clientY + 8 + 'px';
      root.appendChild(s); setTimeout(function () { s.remove(); }, 1000);
    });
  }
})();
