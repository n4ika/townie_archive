import { Controller } from "@hotwired/stimulus"

// Picks what a to-do is about: first the kind, then which one. Long lists get a box to find it by name.
export default class extends Controller {
  static targets = [ "kind", "field", "label", "search", "which" ]
  static values = { long: { type: Number, default: 12 } }

  connect() {
    const chosen = this.whichTarget.value
    const groups = [ ...this.whichTarget.querySelectorAll("optgroup") ]

    this.wholeSave = this.whichTarget.options[0]
    this.options = new Map(groups.map((group) => [ group.label, [ ...group.children ] ]))
    this.kindTarget.value = groups.find((group) => [ ...group.children ].some((option) => option.value === chosen))?.label ?? ""
    this.show()
    this.whichTarget.value = chosen
  }

  change() {
    this.searchTarget.value = ""
    this.show()
  }

  show() {
    const kind = this.kindTarget.value
    const options = this.options.get(kind) ?? []

    this.fieldTarget.hidden = !kind
    this.whichTarget.required = Boolean(kind)
    this.searchTarget.hidden = options.length <= this.longValue
    this.labelTarget.textContent = kind ? `Which ${this.kindTarget.selectedOptions[0].text.replace(/^(?!Sim)./, (letter) => letter.toLowerCase())}?` : "Which one?"
    this.list(options, kind ? "Choose one" : "Whole save")
  }

  // Chooses the first match while typing
  filter() {
    const words = this.simplify(this.searchTarget.value).split(/\s+/).filter(Boolean)
    const options = this.options.get(this.kindTarget.value) ?? []
    const matches = options.filter((option) => words.every((word) => this.simplify(option.text).includes(word)))

    this.list(matches, matches.length ? "Choose one" : "Nothing by that name")
    if (words.length && matches.length) matches[0].selected = true
  }

  list(options, blank) {
    this.wholeSave.text = blank
    this.whichTarget.replaceChildren(this.wholeSave, ...options)
    this.wholeSave.selected = true
  }

  // Lower case and without accents, so "zoe" finds Zoë
  simplify(text) {
    return text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().trim()
  }
}
