import { Controller } from "@hotwired/stimulus"

// The "Try this!" paper: a random idea, and the rest one at a time. The list arrives shuffled.
export default class extends Controller {
  static targets = [ "words" ]
  static values = { list: Array }

  connect() {
    this.place = -1
    this.next()
  }

  next() {
    if (this.listValue.length === 0) return

    this.place = (this.place + 1) % this.listValue.length
    this.wordsTarget.textContent = this.listValue[this.place]
  }
}
