import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="task-list"
// Re-enables rendered GFM checkboxes and submits a toggle to the server.
export default class extends Controller {
  static values = { noteId: Number }

  connect() {
    this.checkboxes.forEach((cb) => {
      cb.removeAttribute("disabled")
      cb.addEventListener("change", this.toggle)
    })
  }

  disconnect() {
    this.checkboxes.forEach((cb) => cb.removeEventListener("change", this.toggle))
  }

  get checkboxes() {
    return this.element.querySelectorAll('input[type="checkbox"][data-task-index]')
  }

  toggle = (event) => {
    const cb = event.currentTarget
    const index = cb.getAttribute("data-task-index")
    const csrf = document.querySelector('meta[name="csrf-token"]')?.content

    fetch(`/notes/${this.noteIdValue}/tasks/${index}`, {
      method: "PATCH",
      headers: {
        "Accept": "text/vnd.turbo-stream.html",
        "X-CSRF-Token": csrf,
        "Content-Type": "application/x-www-form-urlencoded"
      },
      credentials: "same-origin"
    })
      .then((res) => res.text())
      .then((html) => {
        if (window.Turbo) window.Turbo.renderStreamMessage(html)
      })
      .catch(() => {
        cb.checked = !cb.checked
      })
  }
}
