// PasteBack site: the rewinding stack, the shortcut demo, reveals, the tour,
// copy buttons, and the latest version.
document.documentElement.classList.add("js");
const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;

// ---------- Latest release ----------
// The download links always point at the newest release; this only fills in
// its version and size. If GitHub can't be reached, the text stays as is.
fetch("https://api.github.com/repos/srq95/pasteback/releases/latest")
  .then((response) => (response.ok ? response.json() : Promise.reject()))
  .then((release) => {
    const dmg = release.assets.find((asset) => asset.name === "PasteBack.dmg");
    const size = dmg ? `, ${(dmg.size / 1_000_000).toFixed(1)} MB` : "";
    const text = `Version ${release.tag_name.replace(/^v/, "")}${size}`;
    document.querySelectorAll("[data-release]").forEach((element) => (element.textContent = text));
  })
  .catch(() => {});

// ---------- Copy buttons ----------
document.querySelectorAll("[data-copy]").forEach((button) => {
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(button.dataset.copy);
      button.textContent = "Copied";
      button.dataset.done = "";
      setTimeout(() => {
        button.textContent = "Copy";
        delete button.dataset.done;
      }, 1600);
    } catch {
      button.textContent = "Select and copy";
    }
  });
});

// ---------- Scroll reveals ----------
const revealed = new IntersectionObserver(
  (entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return;
      entry.target.classList.add("in");
      revealed.unobserve(entry.target);
    });
  },
  { threshold: 0.18, rootMargin: "0px 0px -8% 0px" }
);
// Siblings come in one after another.
document.querySelectorAll(".bento .tile, .steps .step").forEach((element, index) => {
  element.style.setProperty("--d", `${(index % 3) * 0.09}s`);
});
document.querySelectorAll(".reveal, .steps, .privacy-card").forEach((element) => revealed.observe(element));

// ---------- The hero: your history, rewinding ----------
const copies = [
  { glyph: "msg", app: "Messages", text: "Can we move the design review to Thursday at 3 pm?", age: "Just now" },
  { glyph: "safari", app: "Safari", text: "github.com/srq95/pasteback", age: "3 min ago", link: true },
  { glyph: "photo", app: "Preview", image: true, age: "18 min ago" },
  { glyph: "term", app: "Terminal", text: 'git commit -m "Add search"', age: "7 min ago" },
  { glyph: "mail", app: "Mail", text: "Hi Sam, the November invoice is attached.", age: "42 min ago" },
  { glyph: "notes", app: "Notes", text: "221 Garden Lane, Suite 4, San Francisco", age: "3 days ago" },
];

function fillCard(card, copy, position) {
  card.innerHTML = `
    <div class="c-app"><i class="g ${copy.glyph}"></i><span></span></div>
    ${copy.image ? '<div class="c-image"></div>' : '<div class="c-text"></div>'}
    <div class="c-meta"><span class="c-age"></span><span class="c-key"></span></div>`;
  card.querySelector(".c-app span").textContent = copy.app;
  if (!copy.image) {
    const text = card.querySelector(".c-text");
    text.textContent = copy.text;
    text.classList.toggle("link", Boolean(copy.link));
  }
  card.querySelector(".c-age").textContent = copy.age;
  card.querySelector(".c-key").textContent = `⌘${position + 1}`;
}

const stack = document.getElementById("stack");
let cards = [...stack.querySelectorAll(".card")].reverse(); // front first
let next = 0;
cards.forEach((card, slot) => fillCard(card, copies[slot], slot));
next = cards.length;

// Every few seconds the front card is pasted away and an older copy moves up.
function rewind() {
  const [front, ...rest] = cards;
  front.dataset.slot = "out";
  rest.forEach((card, index) => (card.dataset.slot = String(index)));
  setTimeout(() => {
    fillCard(front, copies[next % copies.length], 2);
    next += 1;
    front.dataset.slot = "in";
    stack.prepend(front); // drawn behind the others
    front.getBoundingClientRect(); // apply "in" before animating to the back slot
    front.dataset.slot = "2";
    cards = [...rest, front];
    cards.forEach((card, index) => {
      const key = card.querySelector(".c-key");
      if (key) key.textContent = `⌘${index + 1}`;
    });
  }, 820);
}
if (!reduceMotion) setInterval(rewind, 3200);

// The stack leans toward the pointer.
const scene = document.getElementById("scene");
if (!reduceMotion && matchMedia("(pointer: fine)").matches) {
  window.addEventListener("pointermove", (event) => {
    const box = scene.getBoundingClientRect();
    const x = (event.clientX - (box.left + box.width / 2)) / innerWidth;
    const y = (event.clientY - (box.top + box.height / 2)) / innerHeight;
    stack.style.setProperty("--tilt-y", `${-10 + x * 18}deg`);
    stack.style.setProperty("--tilt-x", `${8 - y * 12}deg`);
  });
}

// ---------- The shortcut, acted out ----------
const items = [
  { app: "Messages", glyph: "msg", text: "Can we move the design review to Thursday at 3 pm?", age: "Just now" },
  { app: "Safari", glyph: "safari", text: "https://github.com/srq95/pasteback", age: "3 min ago", link: true },
  { app: "Terminal", glyph: "term", text: 'git commit -m "Add search to the clipboard panel"', age: "7 min ago" },
  { app: "Preview", glyph: "photo", image: true, text: "Sunset", age: "18 min ago" },
  { app: "Mail", glyph: "mail", text: "Hi Sam, the November invoice is attached. Thanks for a great month!", age: "42 min ago" },
  { app: "Finder", glyph: "file", file: "Invoice-November.pdf", text: "Invoice-November.pdf", age: "1 hr ago" },
  { app: "Notes", glyph: "notes", text: "Our office address: 221 Garden Lane, Suite 4, San Francisco", age: "3 days ago" },
];

const demo = document.getElementById("demo");
const panel = document.getElementById("panel");
const list = document.getElementById("demo-rows");
const search = document.getElementById("demo-search");
const count = document.getElementById("demo-count");
const note = document.getElementById("note");
const keys = [...document.querySelectorAll(".key")];
let selected = 0;
let visible = items;

function matches(item, query) {
  const fields = `${item.text} ${item.app} ${item.image ? "image picture" : ""}`.toLowerCase();
  return query.toLowerCase().split(/\s+/).filter(Boolean).every((word) => fields.includes(word));
}

function render() {
  visible = items.filter((item) => matches(item, search.value));
  selected = Math.min(selected, Math.max(visible.length - 1, 0));
  count.textContent = search.value ? `${visible.length} found` : `${items.length} items`;
  list.replaceChildren(
    ...visible.map((item, index) => {
      const row = document.createElement("li");
      row.className = "row";
      row.style.setProperty("--i", index);
      row.setAttribute("aria-selected", index === selected ? "true" : "false");
      row.innerHTML = `
        <i class="g ${item.glyph}"></i>
        <span>
          ${item.image ? '<span class="image" role="img" aria-label="A copied image of a sunset"></span>' : `<span class="text${item.link ? " link" : ""}"></span>`}
          <span class="meta"></span>
        </span>
        ${index < 9 ? `<span class="rk">⌘${index + 1}</span>` : ""}`;
      if (!item.image) row.querySelector(".text").textContent = item.text;
      row.querySelector(".meta").textContent = `${item.image ? "1600 × 1000, " : ""}${item.app}, ${item.age}`;
      row.addEventListener("mouseenter", () => select(index));
      row.addEventListener("click", () => paste(item));
      return row;
    })
  );
  if (!visible.length) {
    const empty = document.createElement("li");
    empty.className = "meta";
    empty.style.padding = "28px 12px";
    empty.textContent = `No matches for “${search.value}”.`;
    list.append(empty);
  }
}

function select(index) {
  selected = index;
  list.querySelectorAll(".row").forEach((row, i) => row.setAttribute("aria-selected", i === index ? "true" : "false"));
}

function paste(item) {
  const line = document.createElement("p");
  line.className = "pasted";
  if (item.image) {
    line.innerHTML = '<span class="thumb" role="img" aria-label="Pasted image"></span>';
  } else if (item.file) {
    line.innerHTML = '<span class="chip"></span>';
    line.querySelector(".chip").textContent = item.file;
  } else {
    line.textContent = item.text;
  }
  note.insertBefore(line, note.querySelector(".caret-line"));
  const pasted = note.querySelectorAll(".pasted");
  if (pasted.length > 2) pasted[0].remove();
  search.value = "";
  render();
}

// Press ⌃, ⌘, V one after another, then open the panel.
let pressing = false;
function pressKeys() {
  if (pressing) return;
  pressing = true;
  panel.classList.remove("opening");
  panel.classList.add("closed");
  keys.forEach((key) => key.classList.remove("down"));
  const step = reduceMotion ? 0 : 260;
  keys.forEach((key, index) => setTimeout(() => key.classList.add("down"), step * index));
  setTimeout(() => {
    panel.classList.remove("closed");
    panel.classList.add("opening");
    render();
  }, step * keys.length + 80);
  setTimeout(() => {
    keys.forEach((key) => key.classList.remove("down"));
    pressing = false;
  }, step * keys.length + 600);
}

panel.classList.add("closed");
render();
// The keys play the first time the keys or the demo come into view (so the
// panel is open even if someone scrolls straight past the keys).
const keysObserver = new IntersectionObserver(
  (entries, observer) => {
    if (entries.some((entry) => entry.isIntersecting)) {
      pressKeys();
      observer.disconnect();
    }
  },
  { threshold: 0.35 }
);
keysObserver.observe(document.getElementById("keys"));
keysObserver.observe(demo);
document.getElementById("replay").addEventListener("click", pressKeys);
keys.forEach((key) => key.addEventListener("click", pressKeys));

demo.addEventListener("keydown", (event) => {
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    const step = event.key === "ArrowDown" ? 1 : -1;
    select(Math.min(Math.max(selected + step, 0), visible.length - 1));
  } else if (event.key === "Enter" && visible[selected]) {
    event.preventDefault();
    paste(visible[selected]);
  } else if (event.key === "Escape") {
    search.value = "";
    render();
  } else if (event.metaKey && /^[1-9]$/.test(event.key)) {
    event.preventDefault();
    const item = visible[Number(event.key) - 1];
    if (item) paste(item);
  } else if (event.target !== search && event.key.length === 1 && !event.metaKey && !event.ctrlKey) {
    search.focus(); // typing goes to the search, as in the app
  }
});
search.addEventListener("input", () => {
  selected = 0;
  render();
});

// ⌃⌘V anywhere on the page plays the keys and focuses the demo. (With
// PasteBack installed, the real panel opens instead, which is fine too.)
document.addEventListener("keydown", (event) => {
  if (event.ctrlKey && event.metaKey && event.key.toLowerCase() === "v") {
    event.preventDefault();
    document.getElementById("shortcut").scrollIntoView({ behavior: reduceMotion ? "auto" : "smooth", block: "start" });
    pressKeys();
    setTimeout(() => search.focus({ preventScroll: true }), 700);
  }
});

// ---------- Tour: tabs that advance on their own ----------
const tabs = [...document.querySelectorAll(".tabs [role=tab]")];
const shotImage = document.getElementById("shot-img");
const caption = document.getElementById("shot-caption");
const progress = document.getElementById("shot-progress");
let tourTimer;
let current = 0;

function show(index, user = false) {
  current = index;
  const tab = tabs[index];
  tabs.forEach((t) => t.setAttribute("aria-selected", String(t === tab)));
  shotImage.classList.add("swap");
  setTimeout(() => {
    shotImage.src = `screenshots/${tab.dataset.shot}.jpg`;
    shotImage.alt = tab.dataset.caption;
    caption.textContent = tab.dataset.caption;
    shotImage.onload = () => shotImage.classList.remove("swap");
  }, reduceMotion ? 0 : 220);
  clearTimeout(tourTimer);
  progress.classList.remove("run");
  if (user || reduceMotion) return; // stop advancing once someone picks a tab
  progress.getBoundingClientRect();
  progress.classList.add("run");
  tourTimer = setTimeout(() => show((current + 1) % tabs.length), 5500);
}
tabs.forEach((tab, index) => tab.addEventListener("click", () => show(index, true)));
// Preload so switching is instant.
tabs.forEach((tab) => { new Image().src = `screenshots/${tab.dataset.shot}.jpg`; });
new IntersectionObserver(
  (entries, observer) => {
    if (entries.some((entry) => entry.isIntersecting)) {
      show(0);
      observer.disconnect();
    }
  },
  { threshold: 0.3 }
).observe(document.getElementById("shot"));
