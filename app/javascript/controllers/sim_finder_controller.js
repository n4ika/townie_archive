import { Controller } from "@hotwired/stimulus"

// Finds a Sim in a save of any size. Until something is typed, only the rows marked "near" show.
export default class extends Controller {
  static targets = [ "search", "heading", "list", "row", "count" ]
  static values = { limit: { type: Number, default: 20 } }

  connect() {
    this.words = new Map(this.rowTargets.map((row) => [ row, this.simplify(row.dataset.words) ]))
    this.resting = this.countTarget.textContent.trim()
    if (this.searchTarget.value) this.filter()
  }

  filter() {
    const typed = this.simplify(this.searchTarget.value).split(/\s+/).filter(Boolean)
    const matches = this.rowTargets.filter((row) => (
      typed.length ? typed.every((word) => this.words.get(row).includes(word)) : row.dataset.near === "true"
    ))
    const shown = new Set(typed.length ? matches.slice(0, this.limitValue) : matches)

    this.rowTargets.forEach((row) => { row.hidden = !shown.has(row) })
    this.listTarget.hidden = shown.size === 0
    if (this.hasHeadingTarget) this.headingTarget.hidden = typed.length > 0
    this.countTarget.textContent = typed.length ? this.summary(matches.length, shown.size) : this.resting
  }

  // Enter chooses a Sim once there's only one left
  pick(event) {
    event.preventDefault()
    const visible = this.rowTargets.filter((row) => !row.hidden)
    if (this.searchTarget.value.trim() && visible.length === 1) visible[0].querySelector("a").click()
  }

  summary(found, shown) {
    if (found === 0) return "Nobody by that name. Try fewer letters, or their household."
    if (found > shown) return `Showing ${shown} of ${found}. Keep typing to narrow it down.`
    return `${found} of ${this.rowTargets.length} Sims`
  }

  // Lower case and without accents, so "zoe" finds Zoë
  simplify(text) {
    return text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().trim()
  }
}
