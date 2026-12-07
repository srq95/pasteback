// PasteBack site: the rewinding stack, the desktop demo, reveals, copy
// buttons, and the latest version.
document.documentElement.classList.add("js");
const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;
const PHOTO = "assets/twilight.jpg";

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

// ---------- Copy buttons: icon only, with a tooltip ----------
document.querySelectorAll("[data-copy]").forEach((button) => {
  const icon = button.querySelector("use");
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(button.dataset.copy);
      button.dataset.done = "";
      button.dataset.tip = "Copied";
      icon.setAttribute("href", "#i-check");
      setTimeout(() => {
        delete button.dataset.done;
        button.dataset.tip = "Copy command";
        icon.setAttribute("href", "#i-copy");
      }, 1600);
    } catch {
      button.dataset.tip = "Select the text to copy it";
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
  { threshold: 0.2, rootMargin: "0px 0px -8% 0px" }
);
document.querySelectorAll(".bento .tile, .shots .shot").forEach((element, index) => {
  element.style.setProperty("--d", `${(index % 3) * 0.09}s`);
});
const revealables = [...document.querySelectorAll(".reveal, .steps, .privacy-card")];
revealables.forEach((element) => revealed.observe(element));
// Backup for slow observers: anything already in view is shown on scroll.
let revealQueued = false;
window.addEventListener("scroll", () => {
  if (revealQueued) return;
  revealQueued = true;
  requestAnimationFrame(() => {
    revealQueued = false;
    revealables.forEach((element) => {
      if (!element.classList.contains("in") && element.getBoundingClientRect().top < innerHeight * 0.9) element.classList.add("in");
    });
  });
}, { passive: true });

// ---------- The hero: your history, rewinding ----------
const copies = [
  { glyph: "msg", app: "Messages", text: "Can we move the design review to Thursday at 3 pm?", age: "Just now" },
  { glyph: "photo", app: "Preview", image: true, age: "4 min ago" },
  { glyph: "safari", app: "Safari", text: "github.com/srq95/pasteback", age: "6 min ago", link: true },
  { glyph: "term", app: "Terminal", text: 'git commit -m "Add search"', age: "9 min ago" },
  { glyph: "mail", app: "Mail", text: "Hi Sam, the November invoice is attached.", age: "42 min ago" },
  { glyph: "notes", app: "Notes", text: "221 Garden Lane, Suite 4, San Francisco", age: "3 days ago" },
];

function fillCard(card, copy, position) {
  card.innerHTML = `
    <div class="c-app"><i class="g ${copy.glyph}"></i><span></span></div>
    ${copy.image ? `<img class="c-image" src="${PHOTO}" alt="" width="1600" height="1000">` : '<div class="c-text"></div>'}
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
const sweep = document.getElementById("sweep");
const sweepPath = document.getElementById("sweep-path");
const sweepHead = document.getElementById("sweep-head");
const sweepLength = sweepPath.getTotalLength();
let cards = [...stack.querySelectorAll(".card")].reverse(); // front first
cards.forEach((card, slot) => fillCard(card, copies[slot], slot));
let next = cards.length;

// The arrow sweeps back along its arc while the front card is put away and
// an older copy comes forward. Drawn frame by frame: the line grows, and the
// head sits on the curve, turned to its direction, so it always points along it.
function drawSweep(progress) {
  sweepPath.style.strokeDashoffset = String(100 * (1 - progress));
  const distance = progress * sweepLength;
  const here = sweepPath.getPointAtLength(distance);
  const ahead = sweepPath.getPointAtLength(Math.min(sweepLength, distance + 2));
  const behind = sweepPath.getPointAtLength(Math.max(0, distance - 2));
  const angle = (Math.atan2(ahead.y - behind.y, ahead.x - behind.x) * 180) / Math.PI;
  sweepHead.setAttribute("transform", `translate(${here.x} ${here.y}) rotate(${angle}) scale(1.35)`);
}

const easeInOut = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);
let fadeTimer;
function playSweep() {
  clearTimeout(fadeTimer);
  sweep.classList.remove("fade");
  sweep.classList.add("on");
  const start = performance.now();
  const frame = (now) => {
    const t = Math.min(1, (now - start) / 1100);
    drawSweep(easeInOut(t));
    if (t < 1) requestAnimationFrame(frame);
    else fadeTimer = setTimeout(() => sweep.classList.add("fade"), 1300);
  };
  requestAnimationFrame(frame);
}

function rewind() {
  playSweep();
  const [front, ...rest] = cards;
  front.dataset.slot = "out";
  rest.forEach((card, index) => (card.dataset.slot = String(index)));
  setTimeout(() => {
    fillCard(front, copies[next % copies.length], 2);
    next += 1;
    front.dataset.slot = "in";
    stack.prepend(front); // drawn behind the others
    front.getBoundingClientRect();
    front.dataset.slot = "2";
    cards = [...rest, front];
    cards.forEach((card, index) => {
      const key = card.querySelector(".c-key");
      if (key) key.textContent = `⌘${index + 1}`;
    });
  }, 820);
}
if (reduceMotion) {
  sweep.classList.add("on");
  drawSweep(1);
} else {
  setTimeout(playSweep, 900);
  setInterval(rewind, 3600);
}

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

// ---------- The desktop demo ----------
const items = [
  { app: "Messages", glyph: "msg", text: "Can we move the design review to Thursday at 3 pm?", age: "Just now" },
  { app: "Preview", glyph: "photo", image: true, text: "Twilight", age: "4 min ago" },
  { app: "Safari", glyph: "safari", text: "https://github.com/srq95/pasteback", age: "6 min ago", link: true },
  { app: "Terminal", glyph: "term", text: 'git commit -m "Add search to the clipboard panel"', age: "9 min ago" },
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
const menuIcon = document.querySelector(".mb-icon");
const keys = [...document.querySelectorAll(".key")];
let selected = 0;
let visible = items;

// The menu bar clock shows the visitor's time.
const clock = document.getElementById("clock");
const tick = () => (clock.textContent = new Date().toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }));
tick();
setInterval(tick, 30_000);

function matches(item, query) {
  const fields = `${item.text} ${item.app} ${item.image ? "image picture photo" : ""}`.toLowerCase();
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
          ${item.image ? `<img class="image" src="${PHOTO}" alt="A copied photo of a twilight landscape" width="1600" height="1000">` : `<span class="text${item.link ? " link" : ""}"></span>`}
          <span class="meta"></span>
        </span>
        ${index < 9 ? `<span class="rk">⌘${index + 1}</span>` : ""}`;
      if (!item.image) row.querySelector(".text").textContent = item.text;
      row.querySelector(".meta").textContent = `${item.image ? "1600 × 1000, " : ""}${item.app}, ${item.age}`;
      row.addEventListener("mouseenter", () => select(index, false));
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

// Keeps the highlighted row in view when the arrow keys move it.
function select(index, scroll = true) {
  selected = index;
  list.querySelectorAll(".row").forEach((row, i) => {
    row.setAttribute("aria-selected", i === index ? "true" : "false");
    if (i === index && scroll) {
      // Instant, like a native list: just enough to bring the row into view.
      const top = row.offsetTop - list.offsetTop;
      if (top < list.scrollTop) list.scrollTop = top - 4;
      else if (top + row.offsetHeight > list.scrollTop + list.clientHeight) list.scrollTop = top + row.offsetHeight - list.clientHeight + 4;
    }
  });
}

function paste(item) {
  const line = document.createElement("p");
  line.className = "pasted";
  if (item.image) {
    const image = document.createElement("img");
    image.src = PHOTO;
    image.alt = "Pasted photo";
    line.append(image);
  } else if (item.file) {
    line.innerHTML = '<span class="chip"><i class="g file"></i><span></span></span>';
    line.querySelector(".chip span").textContent = item.file;
  } else {
    line.textContent = item.text;
  }
  note.insertBefore(line, note.querySelector(".caret-line"));
  // Keep the note tidy: only the two latest pastes stay.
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
  panel.classList.add("closed");
  panel.classList.remove("opening");
  menuIcon.classList.remove("lit");
  keys.forEach((key) => key.classList.remove("down"));
  const step = reduceMotion ? 0 : 240;
  keys.forEach((key, index) => setTimeout(() => key.classList.add("down"), 300 + step * index));
  setTimeout(() => {
    render();
    list.scrollTop = 0;
    panel.classList.remove("closed");
    panel.classList.add("opening");
    menuIcon.classList.add("lit");
  }, 300 + step * keys.length + 60);
  setTimeout(() => {
    keys.forEach((key) => key.classList.remove("down"));
    menuIcon.classList.remove("lit");
    pressing = false;
  }, 300 + step * keys.length + 700);
}

render();
// The first time the keys or the desktop come into view (with the same
// scroll backup as the reveals).
let played = false;
function playOnce() {
  if (played) return;
  played = true;
  pressKeys();
}
const keysObserver = new IntersectionObserver(
  (entries, observer) => {
    if (entries.some((entry) => entry.isIntersecting)) {
      playOnce();
      observer.disconnect();
    }
  },
  { threshold: 0.35 }
);
keysObserver.observe(document.getElementById("keys"));
keysObserver.observe(demo);
window.addEventListener("scroll", () => {
  if (!played && demo.getBoundingClientRect().top < innerHeight * 0.7) playOnce();
}, { passive: true });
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
    setTimeout(() => search.focus({ preventScroll: true }), 900);
  }
});
