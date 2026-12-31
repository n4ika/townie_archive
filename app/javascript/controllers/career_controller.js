import { Controller } from "@hotwired/stimulus"

// Shows the "What do they do?" box only when Self-Employed is chosen, and the second job only when there's a first one.
export default class extends Controller {
  static targets = [ "menu", "occupation", "second", "secondMenu" ]

  connect() {
    this.update()
  }

  update() {
    const career = this.menuTarget.selectedOptions[0].text
    this.occupationTarget.hidden = career !== "Self-Employed"

    const working = this.menuTarget.value !== ""
    this.secondTarget.hidden = !working
    if (!working) this.secondMenuTarget.value = ""
  }
}
