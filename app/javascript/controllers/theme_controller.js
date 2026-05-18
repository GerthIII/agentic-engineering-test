import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="theme"
// Applies the user's theme preference to <html data-bs-theme>. When the
// preference is "auto", follows prefers-color-scheme and updates live as the
// OS toggles. Re-applies on turbo:load so Drive navigation never falls back
// to a stale snapshot value.
export default class extends Controller {
  static values = { name: { type: String, default: "auto" } }

  connect() {
    this.media = window.matchMedia("(prefers-color-scheme: dark)")
    this.boundApply = this.applyTheme.bind(this)
    if (this.media.addEventListener) {
      this.media.addEventListener("change", this.boundApply)
    }
    this.applyTheme()
  }

  disconnect() {
    if (this.media && this.media.removeEventListener) {
      this.media.removeEventListener("change", this.boundApply)
    }
  }

  nameValueChanged() {
    this.applyTheme()
  }

  applyTheme() {
    const resolved = this.nameValue === "auto"
      ? (this.media && this.media.matches ? "dark" : "light")
      : this.nameValue
    document.documentElement.setAttribute("data-bs-theme", resolved)
  }
}
