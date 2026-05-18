import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="label-input"
//
// The form's text field carries the canonical comma-separated value. The
// controller observes that input and renders pills + a suggestion list as a
// progressive enhancement on top of it. Without JS, the user just types
// "shopping, urgent" and submits — the server still gets a usable label_list.
export default class extends Controller {
  static targets = ["hidden", "pills", "suggestions"]
  static values  = { existingLabels: Array }

  connect() {
    this.renderPills()
    this.hiddenTarget.addEventListener("input", this.refresh)
  }

  disconnect() {
    this.hiddenTarget.removeEventListener("input", this.refresh)
  }

  refresh = () => {
    this.renderPills()
    this.renderSuggestions()
  }

  remove(event) {
    const name = event.currentTarget.getAttribute("data-name")
    const next = this.labels().filter((l) => l !== name)
    this.write(next)
  }

  choose(event) {
    const value = event.currentTarget.getAttribute("data-value")
    if (!value) return
    const next = Array.from(new Set([...this.labels(), value]))
    this.write(next)
  }

  labels() {
    return (this.hiddenTarget.value || "")
      .split(",")
      .map((s) => s.trim())
      .filter((s) => s !== "")
  }

  write(arr) {
    this.hiddenTarget.value = arr.join(",")
    this.hiddenTarget.dispatchEvent(new Event("input", { bubbles: true }))
  }

  renderPills() {
    if (!this.hasPillsTarget) return
    this.pillsTarget.innerHTML = this.labels()
      .map((l) => `
        <span class="badge text-bg-secondary me-1">
          ${this.escape(l)}
          <button type="button" class="btn-close btn-close-white btn-close-sm align-baseline ms-1"
                  data-action="click->label-input#remove"
                  data-name="${this.escape(l)}"
                  aria-label="Remove"></button>
        </span>
      `)
      .join("")
  }

  renderSuggestions() {
    if (!this.hasSuggestionsTarget) return
    const last = this.lastSegment()
    if (last === "") {
      this.suggestionsTarget.innerHTML = ""
      this.suggestionsTarget.hidden = true
      return
    }
    const existing = new Set(this.labels())
    const matches = this.existingLabelsValue
      .filter((l) => l.toLowerCase().includes(last.toLowerCase()) && !existing.has(l))
      .slice(0, 8)
    this.suggestionsTarget.innerHTML = matches
      .map((l) => `<button type="button" class="dropdown-item" data-action="click->label-input#choose" data-value="${this.escape(l)}">${this.escape(l)}</button>`)
      .join("")
    this.suggestionsTarget.hidden = matches.length === 0
  }

  lastSegment() {
    const v = this.hiddenTarget.value || ""
    const parts = v.split(",")
    return (parts[parts.length - 1] || "").trim()
  }

  escape(s) {
    return String(s)
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
  }
}
