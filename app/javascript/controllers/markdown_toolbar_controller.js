import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="markdown-toolbar"
export default class extends Controller {
  static targets = ["textarea"]

  bold(event)          { event.preventDefault(); this.wrap("**", "**") }
  italic(event)        { event.preventDefault(); this.wrap("_", "_") }
  code(event)          { event.preventDefault(); this.wrap("`", "`") }
  link(event)          { event.preventDefault(); this.wrapLink() }
  unorderedList(event) { event.preventDefault(); this.linePrefix("- ") }
  taskList(event)      { event.preventDefault(); this.linePrefix("- [ ] ") }

  get textarea() { return this.textareaTarget }

  wrap(prefix, suffix) {
    const ta = this.textarea
    const { selectionStart, selectionEnd, value } = ta
    const selected = value.slice(selectionStart, selectionEnd)
    const next = value.slice(0, selectionStart) + prefix + selected + suffix + value.slice(selectionEnd)
    ta.value = next
    const caretStart = selectionStart + prefix.length
    ta.setSelectionRange(caretStart, caretStart + selected.length)
    this.fireInput()
  }

  wrapLink() {
    const ta = this.textarea
    const { selectionStart, selectionEnd, value } = ta
    const selected = value.slice(selectionStart, selectionEnd) || "text"
    const inserted = `[${selected}](url)`
    ta.value = value.slice(0, selectionStart) + inserted + value.slice(selectionEnd)
    const urlStart = selectionStart + selected.length + 3
    ta.setSelectionRange(urlStart, urlStart + 3)
    this.fireInput()
  }

  linePrefix(prefix) {
    const ta = this.textarea
    const { selectionStart, value } = ta
    const lineStart = value.lastIndexOf("\n", selectionStart - 1) + 1
    ta.value = value.slice(0, lineStart) + prefix + value.slice(lineStart)
    const caret = selectionStart + prefix.length
    ta.setSelectionRange(caret, caret)
    this.fireInput()
  }

  fireInput() {
    this.textarea.focus()
    this.textarea.dispatchEvent(new Event("input", { bubbles: true }))
  }
}
