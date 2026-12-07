// PasteBack site: the live demo, copy buttons, and the latest version.

// ---------- Latest release ----------
// The download link always points at the newest release. Here we only fill
// in its version and size; if GitHub can't be reached, the text stays as is.
fetch("https://api.github.com/repos/srq95/pasteback/releases/latest")
  .then((response) => (response.ok ? response.json() : Promise.reject()))
  .then((release) => {
    const version = release.tag_name.replace(/^v/, "");
    const dmg = release.assets.find((asset) => asset.name === "PasteBack.dmg");
    const size = dmg ? `, ${(dmg.size / 1_000_000).toFixed(1)} MB` : "";
    document.querySelectorAll("[data-release]").forEach((element) => {
      element.textContent = `Free and open source. Version ${version}${size}, for macOS 14 or later on Apple Silicon and Intel.`;
    });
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

// ---------- The demo ----------
const items = [
  { app: "Messages", glyph: "messages", text: "Can we move the design review to Thursday at 3 pm?", age: "Just now" },
  { app: "Safari", glyph: "safari", text: "https://github.com/srq95/pasteback", age: "3 min ago", link: true },
  { app: "Terminal", glyph: "terminal", label: ">_", text: 'git commit -m "Add search to the clipboard panel"', age: "7 min ago" },
  { app: "Preview", glyph: "preview", image: true, text: "Sunset", age: "18 min ago" },
  { app: "Mail", glyph: "mail", text: "Hi Sam, the November invoice is attached. Thanks for a great month!", age: "42 min ago" },
  { app: "Finder", glyph: "file", label: "PDF", file: "Invoice-November.pdf", text: "Invoice-November.pdf", age: "1 hr ago" },
  { app: "Notes", glyph: "notes", text: "Our office address: 221 Garden Lane, Suite 4, San Francisco", age: "3 days ago" },
];

const stage = document.getElementById("demo");
const list = document.getElementById("demo-rows");
const search = document.getElementById("demo-search");
const count = document.getElementById("demo-count");
const note = document.getElementById("note");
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
        <span class="glyph ${item.glyph}">${item.label ?? ""}</span>
        <span>
          ${item.image ? '<span class="image" role="img" aria-label="A copied image of a sunset"></span>' : `<span class="text${item.link ? " link" : ""}"></span>`}
          <span class="meta"></span>
        </span>
        ${index < 9 ? `<span class="key">⌘${index + 1}</span>` : ""}`;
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
    empty.style.padding = "24px 12px";
    empty.textContent = `No matches for “${search.value}”.`;
    list.append(empty);
  }
}

function select(index) {
  selected = index;
  list.querySelectorAll(".row").forEach((row, i) => row.setAttribute("aria-selected", i === index ? "true" : "false"));
}

function paste(item, plain = false) {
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
  const caretLine = note.querySelector(".caret-line");
  note.insertBefore(line, caretLine);
  // Keep the note short: drop the oldest pasted line.
  const pasted = note.querySelectorAll(".pasted");
  if (pasted.length > 2) pasted[0].remove();
  search.value = "";
  render();
}

stage.addEventListener("keydown", (event) => {
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    const step = event.key === "ArrowDown" ? 1 : -1;
    select(Math.min(Math.max(selected + step, 0), visible.length - 1));
  } else if (event.key === "Enter" && visible[selected]) {
    event.preventDefault();
    paste(visible[selected], event.shiftKey);
  } else if (event.key === "Escape") {
    search.value = "";
    render();
  } else if (event.metaKey && /^[1-9]$/.test(event.key)) {
    event.preventDefault();
    const item = visible[Number(event.key) - 1];
    if (item) paste(item);
  }
});

// Typing anywhere in the demo goes to its search field, as in the app.
stage.addEventListener("keydown", (event) => {
  if (event.target !== search && event.key.length === 1 && !event.metaKey && !event.ctrlKey) {
    search.focus();
  }
});
search.addEventListener("input", () => {
  selected = 0;
  render();
});

// ⌃⌘V on the page jumps into the demo (if PasteBack is installed, it opens
// the real thing instead, which is fine too).
document.addEventListener("keydown", (event) => {
  if (event.ctrlKey && event.metaKey && event.key.toLowerCase() === "v") {
    event.preventDefault();
    stage.scrollIntoView({ behavior: "smooth", block: "center" });
    search.focus();
  }
});

render();
stage.classList.add("arrive");
