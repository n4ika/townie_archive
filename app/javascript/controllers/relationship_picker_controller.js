import { Controller } from "@hotwired/stimulus"

// Add and Change relationship: shows the label menu for the chosen kind, how the label will read on the other Sim's page,
// and what follows in the rest of the family. Only the open menu is enabled, so only its label is sent.
export default class extends Controller {
  static targets = [ "panel", "hint", "family", "submit" ]
  static values = { address: String }

  connect() {
    this.update()
  }

  choose(event) {
    this.panelTargets.forEach((panel) => {
      const open = panel.dataset.kind === event.target.value
      panel.hidden = !open
      panel.querySelector("select").disabled = !open
    })
    this.update()
  }

  update() {
    const select = this.element.querySelector("select[name='relationship_type_id']:not(:disabled)")
    this.hintTarget.textContent = select?.selectedOptions[0]?.dataset.hint || ""
    if (select?.value) this.loadFamily(select.value)
  }

  // Asks the server, which knows everyone in the save
  loadFamily(label) {
    if (!this.hasFamilyTarget) return

    const address = new URL(this.addressValue, window.location.origin)
    address.searchParams.set("relationship_type_id", label)
    this.familyTarget.src = address.pathname + address.search
  }

  // "Add 3 relationships", counting the ticked ones and this one
  count() {
    if (!this.hasSubmitTarget) return

    const extra = this.element.querySelectorAll("input[data-adds='true']:checked").length
    this.submitTarget.value = extra ? `Add ${extra + 1} relationships` : "Add relationship"
  }
}
