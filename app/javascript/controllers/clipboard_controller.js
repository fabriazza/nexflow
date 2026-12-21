import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "source", "button" ]

  async copy() {
    try {
      await navigator.clipboard.writeText(this.sourceTarget.textContent.trim())
      if (this.hasButtonTarget) {
        const previous = this.buttonTarget.textContent
        this.buttonTarget.textContent = "✓"
        setTimeout(() => { this.buttonTarget.textContent = previous }, 1500)
      }
    } catch (_error) {
      // Clipboard unavailable; user can select the token manually.
    }
  }
}
