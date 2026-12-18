// dev-cleanup: one button that stops forgotten dev servers and leftover processes.
// The work is done by ./dev-cleanup.sh; this view counts, asks once, and reports.
import { View, svg } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { theme, layout, exec, notify, checking, appHome, nextCommand } from "herdr";

const SCRIPT = () => `${appHome()}/mods/dev-cleanup/dev-cleanup.sh`;
const COUNT_EVERY = 60000; // ps is cheap; a stale number is what made people stop trusting it

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}
// Follows the sidebar's rail like the shipped sidebar mods: narrower than 160px is a rail.
const narrow = () => (find(layout(), "sidebar")?.size?.px ?? Infinity) < 160;

export default class DevCleanup extends View {
  init(_props, cx) {
    this.count = 0;
    this.armed = false;
    this.busy = false;
    if (checking()) return;
    this.recount(cx);
    cx.timer.every(COUNT_EVERY, (cx) => this.recount(cx));
    // Command palette: "Clean up dev processes" counts and arms; run it again to confirm.
    cx.spawn(async (cx) => {
      for (;;) {
        const c = await nextCommand();
        if (c === "run") this.click(cx);
      }
    });
  }
  recount(cx) {
    cx.spawn(async (cx) => {
      const r = await exec("/bin/bash", [SCRIPT(), "--count"]);
      this.count = parseInt(r.stdout, 10) || 0;
      if (this.count === 0) this.armed = false;
      cx.notify();
    });
  }
  click(cx) {
    if (this.busy) return;
    if (this.count === 0) { this.recount(cx); return; }
    // First click asks (and recounts so the number is current), second click does it.
    if (!this.armed) { this.armed = true; this.recount(cx); cx.notify(); return; }
    this.armed = false; this.busy = true; cx.notify();
    cx.spawn(async (cx) => {
      const r = await exec("/bin/bash", [SCRIPT()], { timeout: 60000 });
      const n = parseInt(r.stdout, 10) || 0;
      this.busy = false; this.count = 0;
      notify({
        title: "Dev processes cleaned up",
        body: n === 1 ? "Stopped 1 dev server or leftover process." : `Stopped ${n} dev servers and leftover processes.`,
        level: "success",
      });
      this.recount(cx);
    });
  }
  render() {
    const t = theme();
    const rail = narrow();
    const label = this.busy ? "Cleaning up…"
      : this.count === 0 ? "Dev processes: nothing to clean"
      : this.armed ? `Click again: stop ${this.count}`
      : `Clean up dev processes (${this.count})`;
    const dim = this.count === 0 && !this.busy;
    const row = h_flex().id("dev-cleanup").h(28).px(8).gap(9).items_center().rounded(0).cursor_pointer()
      .text_color(this.armed ? t.foreground : dim ? t.dim : t.muted)
      .hover(s => s.bg(t.hover).text_color(t.foreground))
      .when(rail, el => el.w(32).px(0).justify_center().tooltip(label))
      .on_click((_e, cx) => this.click(cx))
      .child(svg("mods/dev-cleanup/archive.svg").size(14))
      .when(!rail, el => el.child(label));
    return v_flex().size_full().bg(t.chrome).px(8).pb(8).text_size(13)
      .when(rail, el => el.px(0).items_center())
      .child(row);
  }
}
