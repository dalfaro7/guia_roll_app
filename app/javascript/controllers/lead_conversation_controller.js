import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "messages", "stage", "status"]

  connect() {
    if (!document.documentElement.hasAttribute("data-turbo-preview")) this.refresh()
  }

  disconnect() {
    this.request?.abort()
    this.request = null
  }

  async refresh(event) {
    event?.preventDefault()
    if (this.request) return

    const request = new AbortController()
    this.request = request
    this.statusTarget.hidden = false
    this.statusTarget.textContent = "Actualizando conversación…"

    try {
      const response = await fetch(this.formTarget.action, {
        method: "POST",
        body: new FormData(this.formTarget),
        headers: { Accept: "application/json" },
        signal: request.signal
      })
      if (!response.ok || response.redirected) throw new Error("Gmail sync failed")

      const result = await response.json()
      if (request.signal.aborted) return

      if (result.messages_html) this.messagesTarget.innerHTML = result.messages_html
      this.stageTarget.textContent = result.stage
      this.statusTarget.textContent = result.status
    } catch (error) {
      if (!request.signal.aborted) this.statusTarget.textContent = "No se pudo actualizar la conversación. Puedes reintentar."
    } finally {
      if (this.request === request) this.request = null
    }
  }
}
