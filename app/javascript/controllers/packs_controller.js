import { Controller } from "@hotwired/stimulus"

// "Packs and worlds": switches between the two lists, keeps the counts right,
// and says when a world is off because of its pack, or stays because a save uses it.
export default class extends Controller {
  static targets = [ "tab", "panel", "group", "pack", "world" ]

  connect() {
    this.update()
  }

  // A radio button without a name isn't in a group, so this unchecks the other one
  update({ target } = {}) {
    if (this.tabTargets.includes(target)) {
      this.tabTargets.forEach((tab) => { tab.checked = tab === target })
      this.panelTargets.forEach((panel) => { panel.hidden = panel.dataset.panel !== target.value })
    }

    const off = this.packTargets.filter((pack) => !pack.checked).map((pack) => pack.value)
    this.worldTargets.forEach((world) => this.explain(world, off.includes(world.dataset.pack)))
    this.groupTargets.forEach((group) => this.count(group))
  }

  toggle({ currentTarget }) {
    const boxes = this.boxes(currentTarget.closest("fieldset"))
    const check = !boxes.every((box) => box.checked)
    boxes.forEach((box) => { box.checked = check })
    this.update()
  }

  explain(world, packOff) {
    const chosen = world.querySelector("input").checked
    const used = world.dataset.used === "true"
    const note = world.querySelector("[data-note]")

    world.classList.toggle("world-off", !used && (packOff || !chosen))
    note.textContent = used && (packOff || !chosen) ? "Stays, because this save uses it" : packOff ? `${world.dataset.pack} is off` : ""
    note.hidden = !note.textContent
  }

  count(group) {
    const boxes = this.boxes(group)
    const on = boxes.filter((box) => box.checked && !box.closest(".world-off")).length
    const button = group.querySelector("button")

    group.querySelector("[data-count]").textContent = `${on} of ${boxes.length}`
    if (button) button.textContent = on === boxes.length ? "Uncheck all" : "Check all"
  }

  boxes(group) {
    return [ ...group.querySelectorAll("input[type=checkbox]") ]
  }
}
