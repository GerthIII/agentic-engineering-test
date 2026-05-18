import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="note-editor"
export default class extends Controller {
  static targets = ["title", "body", "status"]
  static values = { debounceMs: { type: Number, default: 600 } }

  connect() {
    if (this.hasTitleTarget && this.hasBodyTarget) {
      if (this.titleTarget.value === "") {
        this.titleTarget.focus()
      } else {
        this.bodyTarget.focus()
      }
    }
  }

  disconnect() {
    if (this.timer) clearTimeout(this.timer)
  }

  scheduleSave() {
    this.markEditing()
    if (this.timer) clearTimeout(this.timer)
    this.timer = setTimeout(() => this.submit(), this.debounceMsValue)
  }

  submit() {
    const form = this.element.querySelector("form")
    if (form) form.requestSubmit()
  }

  markEditing() {
    if (this.hasStatusTarget) this.statusTarget.textContent = "Editing…"
  }
}
