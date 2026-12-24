import "phoenix_html"
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/timeless_website"
import topbar from "../vendor/topbar"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks},
})

topbar.config({barColors: {0: "#6366f1"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", () => topbar.show(300))
window.addEventListener("phx:page-loading-stop", () => topbar.hide())

liveSocket.connect()
window.liveSocket = liveSocket

/* ---------- Asciinema players (lazy, viewport-driven) ---------- */

function initCasts() {
  const nodes = document.querySelectorAll(".cast-player[data-cast]")
  if (nodes.length === 0) return

  const load = (el) => {
    if (el.dataset.loaded === "1") return
    el.dataset.loaded = "1"

    if (!window.AsciinemaPlayer) {
      el.innerHTML = '<div class="cast-placeholder">asciinema player failed to load</div>'
      return
    }

    try {
      window.AsciinemaPlayer.create(el.dataset.cast, el, {
        fit: "width",
        theme: "dracula",
        idleTimeLimit: 2,
        speed: 0.85,
        preload: true,
        poster: "npt:0:01",
        terminalFontSize: "small",
        terminalLineHeight: 1.35,
      })
    } catch (error) {
      el.innerHTML = '<div class="cast-placeholder">Could not load this recording.</div>'
      console.error("asciinema player:", error)
    }
  }

  if (!("IntersectionObserver" in window)) {
    nodes.forEach(load)
    return
  }

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          load(entry.target)
          observer.unobserve(entry.target)
        }
      })
    },
    {rootMargin: "320px 0px"}
  )

  nodes.forEach((node) => observer.observe(node))
}

/* ---------- Docs search ---------- */

function initDocsSearch() {
  const input = document.getElementById("docs-search")
  if (!input) return

  const cards = Array.from(document.querySelectorAll("#docs-index .doc-card"))
  const groups = Array.from(document.querySelectorAll("#docs-index .docs-section-group"))
  const empty = document.getElementById("docs-empty")

  const apply = () => {
    const query = input.value.trim().toLowerCase()
    let visible = 0

    cards.forEach((card) => {
      const matches = query === "" || (card.dataset.search || "").includes(query)
      card.classList.toggle("is-hidden", !matches)
      if (matches) visible += 1
    })

    groups.forEach((group) => {
      const hasVisible = group.querySelector(".doc-card:not(.is-hidden)") !== null
      group.classList.toggle("is-hidden", !hasVisible)
    })

    if (empty) empty.hidden = visible !== 0
  }

  input.addEventListener("input", apply)

  document.addEventListener("keydown", (event) => {
    const target = event.target
    const typing =
      target instanceof HTMLInputElement ||
      target instanceof HTMLTextAreaElement ||
      (target instanceof HTMLElement && target.isContentEditable)

    if (event.key === "/" && !typing) {
      event.preventDefault()
      input.focus()
    } else if (event.key === "Escape" && document.activeElement === input) {
      input.value = ""
      apply()
      input.blur()
    }
  })

  apply()
}

/* ---------- Examples category filter ---------- */

function initCastFilter() {
  const filterBar = document.querySelector(".filter-bar")
  if (!filterBar) return

  const chips = Array.from(filterBar.querySelectorAll(".filter-chip"))
  const cards = Array.from(document.querySelectorAll("#cast-list .cast-card"))
  const empty = document.getElementById("cast-empty")

  chips.forEach((chip) => {
    chip.addEventListener("click", () => {
      const filter = chip.dataset.filter
      chips.forEach((other) => {
        const active = other === chip
        other.classList.toggle("is-active", active)
        other.setAttribute("aria-pressed", active ? "true" : "false")
      })

      let visible = 0
      cards.forEach((card) => {
        const matches = filter === "all" || card.dataset.category === filter
        card.classList.toggle("is-hidden", !matches)
        if (matches) visible += 1
      })

      if (empty) empty.hidden = visible !== 0
    })
  })
}

/* ---------- Documentation TOC + code copy ---------- */

function slugify(text) {
  return text
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9\s-]/g, "")
    .replace(/\s+/g, "-")
    .replace(/-+/g, "-")
}

function initDocEnhancements() {
  const body = document.getElementById("doc-body")
  if (!body) return

  /* Table of contents */
  const toc = document.getElementById("toc")
  const headings = Array.from(body.querySelectorAll("h2, h3"))

  if (toc && headings.length > 0) {
    const links = []

    headings.forEach((heading) => {
      if (!heading.id) {
        const base = slugify(heading.textContent) || "section"
        let id = base
        let n = 2
        while (document.getElementById(id)) {
          id = `${base}-${n++}`
        }
        heading.id = id
      }

      const link = document.createElement("a")
      link.href = `#${heading.id}`
      link.textContent = heading.textContent
      if (heading.tagName === "H3") link.classList.add("toc-h3")
      toc.appendChild(link)
      links.push({link, heading})
    })

    const setActive = (id) => {
      links.forEach(({link, heading}) => {
        link.classList.toggle("is-active", heading.id === id)
      })
    }

    if ("IntersectionObserver" in window) {
      const visible = new Map()
      const observer = new IntersectionObserver(
        (entries) => {
          entries.forEach((entry) => {
            if (entry.isIntersecting) visible.set(entry.target.id, entry.boundingClientRect.top)
            else visible.delete(entry.target.id)
          })
          if (visible.size > 0) {
            const top = Array.from(visible.entries()).sort((a, b) => a[1] - b[1])[0]
            setActive(top[0])
          }
        },
        {rootMargin: "-80px 0px -70% 0px", threshold: 0}
      )
      headings.forEach((heading) => observer.observe(heading))
    }
  }

  /* Copy buttons for code blocks */
  body.querySelectorAll("pre").forEach((pre) => {
    const code = pre.querySelector("code")
    if (!code) return

    const button = document.createElement("button")
    button.type = "button"
    button.className = "copy-code"
    button.textContent = "Copy"
    button.setAttribute("aria-label", "Copy code")

    button.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(code.innerText)
        button.textContent = "Copied"
        button.classList.add("is-copied")
        setTimeout(() => {
          button.textContent = "Copy"
          button.classList.remove("is-copied")
        }, 1600)
      } catch (_error) {
        button.textContent = "Select"
      }
    })

    pre.appendChild(button)
  })
}

function initSite() {
  initCasts()
  initDocsSearch()
  initCastFilter()
  initDocEnhancements()
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", initSite)
} else {
  initSite()
}

if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    reloader.enableServerLogs()
  })
}
