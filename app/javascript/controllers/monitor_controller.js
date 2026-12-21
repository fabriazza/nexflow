import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    url: String,
    snapshot: Object,
    locale: { type: String, default: "en" },
    liveLabel: { type: String, default: "Live" },
    staleLabel: { type: String, default: "Stale" },
    offlineLabel: { type: String, default: "Offline" },
    pollInterval: { type: Number, default: 60000 }
  }

  connect() {
    this.snapshot = this.snapshotValue
    this.selectedRanges = {}
    this.clockTimer = setInterval(() => this.tickClock(), 1000)
    this.pollTimer = setInterval(() => this.refresh(), this.pollIntervalValue)
    this.onVisibility = () => {
      if (!document.hidden) {
        this.refresh()
        this.requestWakeLock()
      }
    }
    document.addEventListener("visibilitychange", this.onVisibility)
    this.tickClock()
    this.requestWakeLock()
    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.register("/service-worker").catch(() => {})
    }
  }

  disconnect() {
    clearInterval(this.clockTimer)
    clearInterval(this.pollTimer)
    document.removeEventListener("visibilitychange", this.onVisibility)
    if (this.wakeLock) this.wakeLock.release().catch(() => {})
  }

  tickClock() {
    const now = new Date()
    const time = new Intl.DateTimeFormat(this.localeValue, { hour: "2-digit", minute: "2-digit", second: "2-digit" }).format(now)
    this.element.querySelectorAll("[data-monitor-clock]").forEach((el) => { el.textContent = time })
  }

  async refresh() {
    if (document.hidden) return
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "application/json" }, cache: "no-store" })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      const data = await response.json()
      this.snapshot = data
      this.update(data)
      this.setStatus("live")
    } catch (_error) {
      this.setStatus("offline")
    }
  }

  setStatus(kind) {
    const badge = this.element.querySelector("[data-monitor-status]")
    if (!badge) return
    const labels = { live: this.liveLabelValue, stale: this.staleLabelValue, offline: this.offlineLabelValue }
    badge.textContent = labels[kind] || kind
    badge.className = "badge " + (kind === "live" ? "badge-ok" : kind === "stale" ? "badge-warn" : "badge-error")
  }

  update(data) {
    const updated = this.element.querySelector("[data-monitor-updated]")
    if (updated && data.generated_at) {
      updated.textContent = new Date(data.generated_at).toLocaleTimeString(this.localeValue, { hour: "2-digit", minute: "2-digit" })
    }

    ;(data.utilities || []).forEach((utility) => {
      const card = this.element.querySelector(`[data-utility="${utility.slug}"]`)
      if (!card) return

      this.setField(card, "total", this.number(utility.total))
      this.setField(card, "avg_daily", `${this.number(utility.avg_daily)} ${utility.unit}`)
      this.setField(card, "cost", utility.has_tariff ? this.currency(utility.cost, utility.cost_currency) : "—")
      this.setField(card, "change", utility.change_percent == null ? "—" : `${utility.change_percent > 0 ? "+" : ""}${utility.change_percent}%`)
      this.setField(card, "forecast7", `${this.number(utility.forecast_daily_7)} ${utility.unit}`)
      this.setField(card, "forecast30", `${this.number(utility.forecast_daily_30)} ${utility.unit}`)

      const range = this.selectedRanges[utility.slug] || "daily"
      this.renderChart(utility, range)
    })
  }

  setField(card, field, text) {
    const el = card.querySelector(`[data-field="${field}"]`)
    if (el) el.textContent = text
  }

  number(value, digits = 2) {
    return new Intl.NumberFormat(this.localeValue, { minimumFractionDigits: 0, maximumFractionDigits: digits }).format(value || 0)
  }

  currency(value, currency) {
    return new Intl.NumberFormat(this.localeValue, { style: "currency", currency: currency || "EUR", minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(value || 0)
  }

  toggleChart(event) {
    const { utility, range } = event.currentTarget.dataset
    this.selectedRanges[utility] = range

    const card = this.element.querySelector(`[data-utility="${utility}"]`)
    card?.querySelectorAll("[data-action='click->monitor#toggleChart']").forEach((button) => {
      button.classList.toggle("border-blue", button.dataset.range === range)
      button.classList.toggle("text-blue", button.dataset.range === range)
    })

    const found = (this.snapshot.utilities || []).find((u) => u.slug === utility)
    if (found) this.renderChart(found, range)
  }

  renderChart(utility, range) {
    const chartEl = this.element.querySelector(`[data-monitor-chart="${utility.slug}"]`)
    if (!chartEl) return

    const data = (utility.charts || {})[range]
    if (!data) return

    const payload = {
      x: data.x,
      series: [ { label: utility.name, color: utility.color, fill: `${utility.color}22`, data: data.data } ]
    }
    chartEl.dispatchEvent(new CustomEvent("chart:update", { detail: { payload } }))
  }

  async requestWakeLock() {
    if (!("wakeLock" in navigator)) return
    try {
      this.wakeLock = await navigator.wakeLock.request("screen")
      this.wakeLock.addEventListener("release", () => { this.wakeLock = null })
    } catch (_error) {
      // Wake lock refused (e.g. not focused); the page still works.
    }
  }
}
