import { Controller } from "@hotwired/stimulus"
import uPlot from "uplot"

const AXIS_FONT = '11px "JetBrains Mono", ui-monospace, monospace'

export default class extends Controller {
  static values = { data: Object, height: { type: Number, default: 260 } }

  connect() {
    this.plot = null
    this.onUpdate = (event) => this.update(event.detail.payload)
    this.element.addEventListener("chart:update", this.onUpdate)
    this.render()
  }

  disconnect() {
    this.element.removeEventListener("chart:update", this.onUpdate)
    this.observer?.disconnect()
    this.plot?.destroy()
    this.plot = null
  }

  update(payload) {
    if (!payload || !payload.x || !payload.x.length) return
    this.dataValue = payload
    if (this.plot) {
      this.plot.setData([ payload.x, ...(payload.series || []).map((s) => s.data) ])
    } else {
      this.render()
    }
  }

  render() {
    const payload = this.dataValue
    if (!payload || !payload.x || !payload.x.length) return

    const series = payload.series || []
    if (!series.length) return

    const height = this.heightValue
    const options = {
      width: Math.max(this.element.clientWidth, 220),
      height,
      padding: [ 10, 10, 0, 0 ],
      legend: { show: series.length > 1 },
      cursor: { stroke: "#4da3ff", drag: { x: false, y: false } },
      scales: { x: { time: true } },
      axes: [
        {
          stroke: "#6b7480",
          grid: { stroke: "#1a1f26", width: 1 },
          ticks: { stroke: "#1a1f26", width: 1 },
          font: AXIS_FONT,
          space: 70
        },
        {
          stroke: "#6b7480",
          grid: { stroke: "#1a1f26", width: 1 },
          ticks: { stroke: "#1a1f26", width: 1 },
          font: AXIS_FONT,
          size: 56
        }
      ],
      series: [
        {
          label: "time",
          value: (u, v) => (v == null ? null : new Date(v * 1000).toISOString().slice(0, 16).replace("T", " "))
        },
        ...series.map((s) => ({
          label: s.label,
          stroke: s.color || "#4da3ff",
          width: s.dash ? 1.5 : 2,
          dash: s.dash || undefined,
          fill: s.fill || undefined,
          spanGaps: false,
          points: { show: false }
        }))
      ]
    }

    const data = [ payload.x, ...series.map((s) => s.data) ]
    this.plot = new uPlot(options, data, this.element)

    this.observer = new ResizeObserver(() => {
      if (!this.plot) return
      const width = Math.max(this.element.clientWidth, 220)
      this.plot.setSize({ width, height })
    })
    this.observer.observe(this.element)
  }
}
