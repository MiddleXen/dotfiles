#!/usr/bin/env python3
"""Всплывающий календарь под часами waybar (GTK4 + layer-shell).
Колесо мыши / стрелки ← → — листать месяцы, клик по заголовку или Home — сегодня, Esc — закрыть."""
import calendar
import datetime as dt
import os
import signal
import sys

import gi
gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Gtk4LayerShell", "1.0")
from gi.repository import Gdk, GLib, Gtk, Gtk4LayerShell as Layer  # noqa: E402

PIDFILE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "popup-calendar.pid")

MONTHS = ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль",
          "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]
WEEKDAYS = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
WEEKDAY_FULL = ["понедельник", "вторник", "среда", "четверг", "пятница", "суббота", "воскресенье"]
MONTHS_GEN = ["января", "февраля", "марта", "апреля", "мая", "июня", "июля",
              "августа", "сентября", "октября", "ноября", "декабря"]

CSS = """
window { background: transparent; }
.card {
  background: #000000;
  border: 2px solid #2a2a2a;
  border-radius: 14px;
  padding: 16px;
  color: #cdd6f4;
  font-family: "JetBrainsMono Nerd Font";
}
.today-big   { font-size: 30px; font-weight: 800; color: #ffffff; }
.today-small { font-size: 13px; color: #a7aec6; margin-bottom: 12px; }
.month-btn   { background: transparent; border: none; box-shadow: none; padding: 4px 10px; border-radius: 8px; }
.month-btn:hover { background: #141414; }
.month       { font-family: "Noto Sans"; font-size: 17px; font-weight: 700; color: #ffffff; letter-spacing: 0.3px; }
.nav         { background: #0f0f0f; color: #cdd6f4; border: none; box-shadow: none; border-radius: 8px; min-width: 30px; min-height: 30px; padding: 0; }
.nav:hover   { background: #89b4fa; color: #0b0b0b; }
.wd          { color: #5c5f72; font-size: 12px; font-weight: 700; }
.wd.weekend  { color: #7a6a80; }
.wk          { color: #3a3d4a; font-size: 11px; }
.day         { font-size: 13px; min-width: 36px; min-height: 32px; border-radius: 8px; padding: 0;
               background: transparent; border: 2px solid transparent; box-shadow: none; color: #cdd6f4; }
.day:hover   { background: #141414; }
.day.selected { border-color: #89b4fa; }
.day.weekend { color: #f5c2e7; }
.day.other   { color: #3a3d4a; }
.day.today   { background: #89b4fa; color: #0b0b0b; font-weight: 800; }
.day.today:hover { background: #a6c8ff; }
"""


class Calendar(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="local.waybar.calendar")
        today = dt.date.today()
        self.year, self.month = today.year, today.month
        self.selected = today

    def do_activate(self):
        if getattr(self, "win", None):
            return
        self.hold()  # живём в фоне, окно только прячем
        with open(PIDFILE, "w") as f:
            f.write(str(os.getpid()))
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, self.toggle)
        win = Gtk.ApplicationWindow(application=self)
        win.set_title("calendar")
        Layer.init_for_window(win)
        Layer.set_namespace(win, "calendar")
        Layer.set_layer(win, Layer.Layer.OVERLAY)
        # прозрачный слой на весь экран (под панелью): клик мимо карточки закрывает календарь
        for edge in (Layer.Edge.TOP, Layer.Edge.BOTTOM, Layer.Edge.LEFT, Layer.Edge.RIGHT):
            Layer.set_anchor(win, edge, True)
        Layer.set_keyboard_mode(win, Layer.KeyboardMode.EXCLUSIVE)

        prov = Gtk.CssProvider()
        prov.load_from_string(CSS)
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), prov, Gtk.STYLE_PROVIDER_PRIORITY_USER)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL,
                       halign=Gtk.Align.CENTER, valign=Gtk.Align.START, margin_top=6)
        card.add_css_class("card")
        win.set_child(card)
        self.card, self.win = card, win
        outside = Gtk.GestureClick()
        outside.connect("pressed", self.on_click)
        win.add_controller(outside)

        t = dt.date.today()
        big = Gtk.Label(xalign=0)
        self.big = big
        big.add_css_class("today-big")
        small = Gtk.Label(xalign=0)
        small.add_css_class("today-small")
        self.small = small
        card.append(big)
        card.append(small)

        head = Gtk.Box(spacing=6)
        prev = Gtk.Button(label="")
        nxt = Gtk.Button(label="")
        for b in (prev, nxt):
            b.add_css_class("nav")
        self.title = Gtk.Button(hexpand=True)
        self.title.add_css_class("month-btn")
        self.title_lbl = Gtk.Label()
        self.title_lbl.add_css_class("month")
        self.title.set_child(self.title_lbl)
        prev.connect("clicked", lambda *_: self.shift(-1))
        nxt.connect("clicked", lambda *_: self.shift(1))
        self.title.connect("clicked", lambda *_: self.go_today())
        head.append(prev)
        head.append(self.title)
        head.append(nxt)
        card.append(head)

        self.grid = Gtk.Grid(column_spacing=2, row_spacing=2, margin_top=10)
        card.append(self.grid)

        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", self.on_key)
        win.add_controller(keys)
        scroll = Gtk.EventControllerScroll(flags=Gtk.EventControllerScrollFlags.VERTICAL)
        scroll.connect("scroll", lambda _c, _dx, dy: (self.shift(1 if dy > 0 else -1), True)[1])
        win.add_controller(scroll)

        self.render()
        if "--show" in sys.argv:
            self.show()

    def show(self):
        t = dt.date.today()
        self.year, self.month, self.selected = t.year, t.month, t
        self.big.set_label(dt.datetime.now().strftime("%H:%M"))
        self.render()
        self.win.present()

    def hide(self):
        self.win.set_visible(False)

    def toggle(self):
        if self.win.get_visible():
            self.hide()
        else:
            self.show()
        return GLib.SOURCE_CONTINUE

    def on_click(self, _g, _n, x, y):
        ok, b = self.card.compute_bounds(self.win)
        if ok and not (b.get_x() <= x <= b.get_x() + b.get_width()
                       and b.get_y() <= y <= b.get_y() + b.get_height()):
            self.hide()

    def on_key(self, _c, keyval, _code, _state):
        if keyval == Gdk.KEY_Escape:
            self.hide()
        elif keyval in (Gdk.KEY_Left, Gdk.KEY_Up, Gdk.KEY_Page_Up):
            self.shift(-1)
        elif keyval in (Gdk.KEY_Right, Gdk.KEY_Down, Gdk.KEY_Page_Down):
            self.shift(1)
        elif keyval == Gdk.KEY_Home:
            self.go_today()
        return True

    def go_today(self):
        t = dt.date.today()
        self.year, self.month = t.year, t.month
        self.selected = t
        self.render()

    def pick(self, day):
        self.selected = day
        if day.month != self.month:
            self.year, self.month = day.year, day.month
        self.render()

    def shift(self, delta):
        m = self.month - 1 + delta
        self.year += m // 12
        self.month = m % 12 + 1
        self.render()

    def render(self):
        self.title_lbl.set_label(f"{MONTHS[self.month-1]} {self.year}")
        d = self.selected
        delta = (d - dt.date.today()).days
        rel = {0: "сегодня", 1: "завтра", -1: "вчера"}.get(delta,
              f"через {delta} дн." if delta > 0 else f"{-delta} дн. назад")
        self.small.set_label(f"{WEEKDAY_FULL[d.weekday()]}, {d.day} {MONTHS_GEN[d.month-1]} {d.year} · {rel}")
        while (child := self.grid.get_first_child()) is not None:
            self.grid.remove(child)

        for i, name in enumerate(WEEKDAYS):
            lbl = Gtk.Label(label=name)
            lbl.add_css_class("wd")
            if i >= 5:
                lbl.add_css_class("weekend")
            self.grid.attach(lbl, i + 1, 0, 1, 1)

        today = dt.date.today()
        cal = calendar.Calendar(firstweekday=0)
        weeks = cal.monthdatescalendar(self.year, self.month)
        while len(weeks) < 6:  # всегда 6 строк, чтобы окно не прыгало
            last = weeks[-1][-1]
            weeks.append([last + dt.timedelta(days=i) for i in range(1, 8)])
        for r, week in enumerate(weeks, start=1):
            wk = Gtk.Label(label=str(week[0].isocalendar()[1]))
            wk.add_css_class("wk")
            self.grid.attach(wk, 0, r, 1, 1)
            for c, day in enumerate(week):
                lbl = Gtk.Button(label=str(day.day))
                lbl.add_css_class("day")
                lbl.connect("clicked", lambda _b, d=day: self.pick(d))
                if day == self.selected:
                    lbl.add_css_class("selected")
                if day.month != self.month:
                    lbl.add_css_class("other")
                elif day == today:
                    lbl.add_css_class("today")
                elif c >= 5:
                    lbl.add_css_class("weekend")
                self.grid.attach(lbl, c + 1, r, 1, 1)


if __name__ == "__main__":
    Calendar().run([sys.argv[0]])
