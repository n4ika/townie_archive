import { Controller } from "@hotwired/stimulus"

// Shows the school and degree while a Sim is enrolled, or when they're graduating. Someone who already graduated has their
// degrees on their card, so those are changed there. Distinguished is only for a degree the chosen school specializes in,
// honors only after graduating, and the university activity only while enrolled.
// The pop-up for one degree uses this too. It has no status, because that degree is already earned.
export default class extends Controller {
  static targets = [ "status", "school", "degree", "details", "distinguished", "honors", "activity", "finishing", "finished" ]
  static values = { graduated: Boolean } // already, before opening the form

  connect() {
    this.update()
  }

  update() {
    const schools = this.degreeTarget.selectedOptions[0]?.dataset.distinguishedAt?.split(" ") || []
    const specializes = schools.includes(this.schoolTarget.value)
    if (!this.hasStatusTarget) return this.toggle(this.distinguishedTarget, specializes, true)

    const shown = !this.element.hidden
    const status = this.statusTarget.value
    const finishing = status === "graduated" && !this.graduatedValue
    const choosing = status === "enrolled" || finishing
    this.detailsTargets.forEach((element) => this.toggle(element, shown && choosing))

    this.toggle(this.distinguishedTarget, choosing && specializes, true)
    this.toggle(this.honorsTarget, finishing, true)
    this.toggle(this.activityTarget, shown && status === "enrolled")
    this.finishingTarget.hidden = !finishing
    this.finishedTarget.hidden = !(status === "graduated" && this.graduatedValue)
  }

  // Hidden menus aren't sent; a hidden checkbox is unticked instead, so it saves as off
  toggle(element, shown, untick = false) {
    element.hidden = !shown
    element.querySelectorAll("input[type=checkbox]").forEach((box) => { if (!shown && untick) box.checked = false })
    if (!untick) element.querySelectorAll("select").forEach((field) => { field.disabled = !shown })
  }
}
