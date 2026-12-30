import { Controller } from "@hotwired/stimulus"

// Plays a YouTube video once its picture is clicked, in its place or in a pop-up
export default class extends Controller {
  static values = { id: String, title: String, popup: Boolean }

  play() {
    this.popupValue ? this.openPopup() : this.element.replaceChildren(this.player())
  }

  player() {
    const frame = document.createElement("iframe")
    frame.src = `https://www.youtube-nocookie.com/embed/${this.idValue}?autoplay=1`
    frame.title = this.titleValue
    frame.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen"
    frame.allowFullscreen = true
    frame.referrerPolicy = "strict-origin-when-cross-origin" // YouTube won't play without it
    return frame
  }

  openPopup() {
    const dialog = document.createElement("dialog")
    dialog.className = "dialog video-dialog"
    dialog.setAttribute("aria-label", this.titleValue)

    const header = document.createElement("header")
    header.className = "dialog-header"
    const title = document.createElement("h2")
    title.textContent = this.titleValue
    const close = document.createElement("button")
    close.type = "button"
    close.className = "dialog-close"
    close.textContent = "Close"
    close.addEventListener("click", () => dialog.close())
    header.append(title, close)

    const video = document.createElement("div")
    video.className = "video"
    video.append(this.player())

    dialog.append(header, video)
    dialog.addEventListener("close", () => dialog.remove()) // which also stops the video
    document.body.append(dialog)
    dialog.showModal()
    this.dialog = dialog
  }

  disconnect() {
    this.dialog?.remove()
  }
}
