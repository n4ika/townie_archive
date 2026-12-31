import { Controller } from "@hotwired/stimulus"

const NEXT_VISIT = "next-duck" // when it's due, kept in this browser
const DAY = 24 * 60 * 60 * 1000
const SOONEST = 1 * DAY
const LATEST = 7 * DAY
const STAYS_FOR = 8000
const CLICKS_FOR_PARADE = 3
const LAST_WORDS = 1800 // long enough to read its goodbye before it turns round
const PARADE_WAITS = 3000 // after the duck has gone
const PARADE_TAKES = 16000
const COLLECTED_TODAY = "duck-collected-" // plus the name of a duck that's always on its page

// How far down the visiting duck is: out of sight, just its head, or up
const DOWN = "100%"
const PEEKING = "62%"
const UP = "22%"

const between = (least, most) => least + Math.random() * (most - least)
const wait = (time) => new Promise((resolve) => setTimeout(resolve, time))

// The ducks. One visits an ordinary page now and then, after a random wait of 1 to 7 days.
// The others live on a page. Clicking one squeezes it, collects it and gets another line. The third click starts a parade.
export default class extends Controller {
  static targets = ["parade"]
  static values = { collectUrl: String } // only for players who are signed in

  connect() {
    if (document.documentElement.hasAttribute("data-turbo-preview")) return

    this.clicks = 0
    this.calmDowns = new Map()
    this.visitor = this.element.querySelector(".duck-visitor")
    this.clicked = this.clicked.bind(this)
    document.addEventListener("click", this.clicked)

    this.makeRoomInTheGraveyard()
    if (this.due() && !document.querySelector(".duck[data-daily]")) {
      this.arrival = setTimeout(() => this.visit(), between(4000, 9000))
    }
  }

  disconnect() {
    document.removeEventListener("click", this.clicked)
    clearTimeout(this.arrival)
    clearTimeout(this.departure)
  }

  // Someone new gets a wait too, so the duck is never there on the first day
  due() {
    try {
      const next = localStorage.getItem(NEXT_VISIT)
      if (next === null) this.planNextVisit()
      return next !== null && Date.now() >= Number(next)
    } catch {
      return false // the browser doesn't let us remember, so it would visit too often
    }
  }

  planNextVisit() {
    localStorage.setItem(NEXT_VISIT, Math.round(Date.now() + between(SOONEST, LATEST)))
  }

  async visit() {
    if (this.busy) {
      this.arrival = setTimeout(() => this.visit(), 5000)
      return
    }

    const button = this.visitor.querySelector(".duck-button")
    this.planNextVisit()
    this.visitor.querySelector(".duck-back").loading = "eager" // so it's ready to turn round
    this.say(this.visitor)
    this.visitor.hidden = false

    await this.slide(button, DOWN, PEEKING, 700)
    await wait(1000)
    if (!this.element.isConnected) return

    await this.slide(button, PEEKING, UP, 350)
    this.visitor.classList.add("duck-talking")
    this.up = true
    this.leaveSoon()
  }

  // Not over a pop-up, while someone types, or in a tab nobody's looking at
  get busy() {
    return document.hidden
      || document.querySelector("dialog[open], [popover]:popover-open") !== null
      || document.activeElement?.matches("input, textarea, select") === true
  }

  leaveSoon() {
    clearTimeout(this.departure)
    this.departure = setTimeout(() => this.leave(), STAYS_FOR)
  }

  async leave() {
    if (!this.up) return

    this.up = false
    this.leaving = true
    clearTimeout(this.departure)
    this.visitor.classList.remove("duck-talking")
    this.visitor.classList.add("duck-leaving")
    await wait(this.still ? 0 : 500)
    await this.slide(this.visitor.querySelector(".duck-button"), UP, DOWN, 900)
    this.visitor.hidden = true
    this.visitor.classList.remove("duck-leaving")
    this.leaving = false
  }

  clicked(event) {
    const duck = event.target.closest?.(".duck-button")?.closest(".duck")
    if (!duck) return this.leave() // clicking anything else sends the visitor home
    if (duck === this.visitor && (this.leaving || this.clicks >= CLICKS_FOR_PARADE)) return // it's on its way out

    this.squeeze(duck)
    this.collect(duck)
    if (duck === this.visitor && !this.up) return // it's only peeking, so there's no room for the bubble yet

    if (!duck.matches(".duck-marcher")) this.clicks += 1
    duck.classList.add("duck-talking")
    this.say(duck, { another: true, goodbye: this.clicks === CLICKS_FOR_PARADE })
    if (duck.matches(".duck-marcher")) return

    if (this.clicks === CLICKS_FOR_PARADE) this.startParade(duck)
    else if (duck === this.visitor) this.leaveSoon()
  }

  // Only the visiting duck has goodbyes
  say(duck, { another = false, goodbye = false } = {}) {
    const bubble = duck.querySelector(".duck-bubble")
    const lines = JSON.parse((goodbye && duck.dataset.goodbyes) || duck.dataset.lines).filter((line) => !another || line !== bubble.textContent)
    bubble.textContent = lines[Math.floor(Math.random() * lines.length)]
  }

  // Like a real rubber duck: squashed while it's pressed (see ducks.css), then it springs back and stays happy for a moment
  squeeze(duck) {
    clearTimeout(this.calmDowns.get(duck))
    duck.classList.add("duck-squeezed", "duck-happy")
    setTimeout(() => duck.classList.remove("duck-squeezed"), 120)
    this.calmDowns.set(duck, setTimeout(() => {
      duck.classList.remove("duck-happy")
      if (duck.matches(".duck-marcher:not(.duck-leader)")) duck.classList.remove("duck-talking")
    }, 1400))
  }

  // Each duck counts once, however often it's clicked
  collect(duck) {
    if (!this.hasCollectUrlValue || duck.dataset.collected || this.collectedToday(duck.dataset.daily)) return

    duck.dataset.collected = "true"
    this.showPlusOne(duck)
    this.addToCounter(1)

    const token = document.querySelector("meta[name=csrf-token]")?.content
    fetch(this.collectUrlValue, { method: "POST", headers: { "X-CSRF-Token": token }, keepalive: true })
      .then((answer) => { if (!answer.ok) this.addToCounter(-1) })
      .catch(() => this.addToCounter(-1))
  }

  // The ducks that are always on their page can be collected again tomorrow
  collectedToday(name) {
    if (!name) return false

    try {
      const today = new Date().toDateString()
      if (localStorage.getItem(COLLECTED_TODAY + name) === today) return true
      localStorage.setItem(COLLECTED_TODAY + name, today)
    } catch {
      // The browser doesn't let us remember, so it counts once on each page
    }
    return false
  }

  showPlusOne(duck) {
    const plus = document.createElement("span")
    plus.className = "duck-plus"
    plus.textContent = "+1"
    duck.append(plus)
    setTimeout(() => plus.remove(), 1200)
  }

  addToCounter(change) {
    const box = document.getElementById("duck-counter")
    if (!box) return

    const count = Number(box.dataset.count) + change
    box.dataset.count = count
    box.hidden = count === 0
    box.querySelector(".counter").replaceChildren(...String(count).padStart(6, "0").split("").map((digit) => {
      const span = document.createElement("span")
      span.textContent = digit
      return span
    }))
    box.querySelector(".sr-only").textContent = count.toLocaleString("en")
    box.querySelector("[data-words]").textContent = `${count === 1 ? "duck" : "ducks"} collected`
  }

  // The visiting duck says its last line, turns round and leaves first. The ones that live on a page stay where they are.
  async startParade(duck) {
    if (duck === this.visitor) {
      clearTimeout(this.departure)
      await wait(LAST_WORDS)
      await this.leave()
    }
    if (this.still) return

    await wait(PARADE_WAITS)
    if (!this.element.isConnected) return

    this.paradeTarget.hidden = false
    await this.paradeTarget.firstElementChild.animate(
      { translate: ["100vw 0", "-100% 0"] }, { duration: PARADE_TAKES, easing: "linear" }
    ).finished
    this.paradeTarget.hidden = true
  }

  slide(button, from, to, duration) {
    return button.animate(
      { translate: [`0 ${from}`, `0 ${to}`] },
      { duration: this.still ? 0 : duration, easing: "cubic-bezier(0.3, 1.3, 0.6, 1)", fill: "forwards" }
    ).finished
  }

  // It hides behind the fence, unless a headstone is in the way. Then it's smaller, and on the grass in front.
  makeRoomInTheGraveyard() {
    const duck = document.querySelector(".duck-graveyard")
    if (!duck) return

    const spot = duck.getBoundingClientRect()
    const covered = [...document.querySelectorAll(".graveyard .headstone")].some((stone) => {
      const { left, right, bottom } = stone.getBoundingClientRect()
      return right > spot.left && left < spot.right && bottom > spot.top
    })
    duck.classList.toggle("duck-on-grass", covered)
  }

  get still() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
