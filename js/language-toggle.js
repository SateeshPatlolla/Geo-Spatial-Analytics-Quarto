/* The English / Hindi button at the bottom of every slide.
   The Hindi is in js/hindi.js: for each slide (by its id), pairs of the English
   text as shown and its Hindi. Text without a pair stays in English, so if the
   English on a slide changes, change it in js/hindi.js as well.
   Code, its output and the plots it draws stay in English, as they run.
   Links and spans in the Hindi take their address and style from the English
   ones, in order; <a data-n="2"> takes those of the second link.
   The T key does the same as the button, and index.html?lang=hi starts in Hindi. */
(function () {
  const WORDS = window.HINDI || {};
  const SKIP = "pre, script, style, canvas, aside.notes, .language-toggle";
  const TYPED = ["a", "span", "tspan"];
  const squash = (s) => s.replace(/\s+/g, " ").trim();
  const lookup = {};
  for (const id in WORDS) lookup[id] = new Map(WORDS[id].map(([en, hi]) => [squash(en), hi]));

  let lang = "en", units = [], button = null, channel = null;
  const receiver = /[?&]receiver/.test(location.search);   // a preview in the speaker view

  // The text of a slide, as the outermost elements that hold text of their own.
  function collect(node, out) {
    if (node.matches(SKIP)) return out;
    if (Array.from(node.childNodes).some((n) => n.nodeType === 3 && n.data.trim())) out.push(node);
    else Array.from(node.children).forEach((child) => collect(child, out));
    return out;
  }

  function translate(node, hindi) {
    const svg = node instanceof SVGElement;
    const holder = document.createElement("template");
    holder.innerHTML = svg ? `<svg><text>${hindi}</text></svg>` : hindi;
    const root = svg ? holder.content.querySelector("text") : holder.content;
    TYPED.forEach((tag) => {
      const from = node.querySelectorAll(tag);
      root.querySelectorAll(tag).forEach((made, i) => {
        const source = from[(+made.getAttribute("data-n") || i + 1) - 1];
        if (source) for (const a of source.attributes) made.setAttribute(a.name, a.value);
      });
    });
    return Array.from(root.childNodes);
  }

  function prepare() {
    const add = (id, root) => collect(root, []).forEach((node) => {
      const hindi = lookup[id] && lookup[id].get(squash(node.textContent));
      if (hindi !== undefined) {
        units.push({ node, en: Array.from(node.childNodes), hi: translate(node, hindi) });
      }
    });
    document.querySelectorAll(".reveal .slides section[id]").forEach((s) => add(s.id, s));
    document.querySelectorAll(".reveal .footer").forEach((f) => add("footer", f));
  }

  function show(next, tell) {
    lang = next;
    units.forEach((u) => {
      u.node.replaceChildren(...u[lang]);
      if (lang === "hi") u.node.setAttribute("lang", "hi"); else u.node.removeAttribute("lang");
    });
    document.querySelector(".reveal").classList.toggle("in-hindi", lang === "hi");
    button.setAttribute("aria-label", lang === "hi" ? "Show the slides in English" : "Show the slides in Hindi");
    // The lines from code to its explanations follow the text (anno-links.html).
    const moved = () => document.dispatchEvent(new Event("deck-text-changed"));
    requestAnimationFrame(moved);
    if (document.fonts) requestAnimationFrame(() => document.fonts.ready.then(moved));
    if (tell && channel) channel.postMessage({ lang, receiver });
  }
  const toggle = () => show(lang === "hi" ? "en" : "hi", true);

  // For labels that scripts draw on a canvas.
  window.deckText = (id, text) =>
    (lang === "hi" && lookup[id] && lookup[id].get(text)) || text;

  function start() {
    prepare();
    button = document.createElement("button");
    button.type = "button";
    button.className = "language-toggle";
    button.title = "English / हिन्दी (T)";
    button.innerHTML = '<span class="en">English</span><span class="hi" lang="hi">हिन्दी</span>';
    // Let go of the focus, so that Space and Enter still move the slides.
    button.addEventListener("click", () => { toggle(); button.blur(); });
    document.querySelector(".reveal").appendChild(button);
    window.Reveal.addKeyBinding({ keyCode: 84, key: "T", description: "English / Hindi" }, toggle);

    // The previews in the speaker view follow the main window, and the other way round.
    try {
      channel = new BroadcastChannel("deck-language:" + location.pathname);
      channel.onmessage = ({ data }) => {
        if (data.ask) { if (!receiver) channel.postMessage({ lang, receiver }); }
        else if (receiver !== data.receiver && data.lang !== lang) show(data.lang, false);
      };
      if (receiver) channel.postMessage({ ask: true });
    } catch (e) { /* no channel: each window has its own language */ }
    show(/[?&]lang=hi\b/.test(location.search) ? "hi" : "en", false);
  }

  function hook() {
    if (!window.Reveal) return;
    if (window.Reveal.isReady()) start(); else window.Reveal.on("ready", start);
  }
  if (document.readyState === "complete") hook(); else window.addEventListener("load", hook);
})();
