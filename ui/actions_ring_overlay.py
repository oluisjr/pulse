"""Radial pie-menu overlay for the Actions Ring — glassmorphism design."""
from __future__ import annotations

import math

from PySide6.QtCore import QPoint, QPointF, QRectF, QTimer, Qt, Signal
from PySide6.QtGui import (
    QColor, QCursor, QFont, QFontMetricsF, QPainter, QPainterPath, QPen,
    QLinearGradient, QRadialGradient, QRegion,
)
from PySide6.QtWidgets import QApplication, QToolTip, QWidget

from core.actions_ring import DEAD_ZONE_RADIUS, MAX_FOLDER_SLOTS, angle_to_sector
from core.key_simulator import custom_action_label

# ── short-label mapping ────────────────────────────────────────────

RING_LABEL_MAP: dict[str, str] = {
    "mission_control":      "Mission Control",
    "app_expose":           "App Expose",
    "show_desktop":         "Show Desktop",
    "launchpad":            "Launchpad",
    "task_view":            "Task View",
    "win_d":                "Show Desktop",
    "screenshot_region_clip": "Screenshot",
    "screenshot_window_clip": "Window · Copy",
    "screenshot_region_file": "Region · Save",
    "screenshot_full_clip": "Screen · Copy",
    "screenshot_full_file": "Screen · Save",
    "play_pause":           "Play / Pause",
    "next_track":           "Next Track",
    "prev_track":           "Prev Track",
    "volume_up":            "Volume Up",
    "volume_down":          "Volume Down",
    "volume_mute":          "Mute",
    "browser_back":         "Back",
    "browser_forward":      "Forward",
    "copy":                 "Copy",
    "paste":                "Paste",
    "cut":                  "Cut",
    "undo":                 "Undo",
    "select_all":           "Select All",
    "save":                 "Save",
    "find":                 "Find",
    "next_tab":             "Next Tab",
    "prev_tab":             "Prev Tab",
    "close_tab":            "Close Tab",
    "new_tab":              "New Tab",
    "space_left":           "Desk Left",
    "space_right":          "Desk Right",
    "alt_tab":              "Switch App",
    "alt_shift_tab":        "Switch Back",
    "page_up":              "Page Up",
    "page_down":            "Page Down",
    "home":                 "Home",
    "end":                  "End",
    "cycle_dpi":            "Cycle DPI",
    "toggle_smart_shift":   "SmartShift",
    "switch_scroll_mode":   "Scroll Mode",
    "activate_actions_ring":"Actions Ring",
    "mouse_left_click":     "Left Click",
    "mouse_right_click":    "Right Click",
    "mouse_middle_click":   "Middle Click",
    "mouse_back_click":     "Back",
    "mouse_forward_click":  "Forward",
    "none":                 "None",
    "cycle_desktops":       "Desktops",
    "zoom_in":              "Zoom In",
    "zoom_out":             "Zoom Out",
}


# The overlay is deliberately lightweight: it draws translucent glass-like
# circles using Qt instead of continuously blurring the entire desktop.
_PT_LABELS = {
    "task_view": "Visão de tarefas", "win_d": "Área de trabalho",
    "show_desktop": "Área de trabalho", "play_pause": "Reproduzir / pausar",
    "screenshot_region_clip": "Região · copiar", "screenshot_full_clip": "Tela inteira · copiar",
    "screenshot_window_clip": "Janela · copiar",
    "screenshot_region_file": "Região · salvar", "screenshot_full_file": "Tela inteira · salvar",
    "copy": "Copiar", "paste": "Colar", "cut": "Recortar", "undo": "Desfazer",
    "none": "Sem ação", "cycle_dpi": "Alterar DPI", "toggle_smart_shift": "SmartShift",
    "volume_up": "Aumentar volume", "volume_down": "Diminuir volume",
    "volume_mute": "Silenciar", "next_track": "Próxima faixa", "prev_track": "Faixa anterior",
    "browser_reopen_tab": "Reabrir aba", "teams_toggle_mic": "Teams · microfone",
    "teams_toggle_video": "Teams · câmera", "teams_raise_hand": "Teams · mão", "excel_toggle_filter": "Excel · filtro",
    "outlook_new_message": "Outlook · novo", "outlook_reply": "Outlook · responder", "outlook_reply_all": "Outlook · todos",
    "zoom_toggle_mic": "Zoom · microfone", "zoom_toggle_video": "Zoom · câmera",
}


def _resolve_ring_label(action_id: str, full_label: str, language: str = "en") -> str:
    if action_id.startswith("custom:"):
        return custom_action_label(action_id)
    if language == "pt_BR" and action_id in _PT_LABELS:
        return _PT_LABELS[action_id]
    return RING_LABEL_MAP.get(action_id, full_label[:24])


_TICK_MS = 16
_APPEAR_SECONDS = 0.22
_DISMISS_SECONDS = 0.10
_MARGIN = 30


def _ease_out_back(value: float) -> float:
    # A small overshoot gives the menu a soft pop without flashing.
    c = 1.30
    return 1.0 + (c + 1.0) * (value - 1.0) ** 3 + c * (value - 1.0) ** 2


class ActionsRingOverlay(QWidget):
    """Floating glass-like actions, with an optional parent menu."""

    action_selected = Signal(int)
    cancelled = Signal()
    back_requested = Signal()
    sector_changed = Signal(int)
    fully_hidden = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowFlags(
            Qt.WindowType.FramelessWindowHint
            | Qt.WindowType.WindowStaysOnTopHint
            | Qt.WindowType.Tool
            | Qt.WindowType.WindowDoesNotAcceptFocus
        )
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground)
        self.setAttribute(Qt.WidgetAttribute.WA_ShowWithoutActivating)
        self._items = []
        self._slot_labels = []
        self._ring_diameter = 280
        self._center = QPointF()
        self._interactive = False
        self._has_parent = False
        self._rawxy_offset = None
        self._highlighted_sector = -1
        self._target_sector = -1
        self._sector_alphas = []
        self._appear_progress = 1.0
        self._dismiss_progress = -1.0
        self._start_time = 0.0
        self._dismiss_time = 0.0
        self._tick_timer = QTimer(self)
        self._tick_timer.setInterval(_TICK_MS)
        self._tick_timer.timeout.connect(self._on_tick)
        self._label_font = QFont()
        self._label_font.setPixelSize(11)
        self._label_font.setWeight(QFont.Weight.DemiBold)

    def show_ring(self, center_x: int, center_y: int, slot_labels: list,
                  ring_diameter: int = 280, interactive: bool = False,
                  has_parent: bool = False) -> None:
        import time
        self._items = [dict(item) if isinstance(item, dict)
                       else {"label": str(item), "id": "", "folder": False}
                       for item in slot_labels[:MAX_FOLDER_SLOTS]]
        self._slot_labels = [str(item.get("label", "")) for item in self._items]
        self._ring_diameter = max(200, min(int(ring_diameter), 460))
        self._interactive = bool(interactive)
        self._has_parent = bool(has_parent)
        self._rawxy_offset = None if interactive else (0, 0)
        self._highlighted_sector = self._target_sector = -1
        self._sector_alphas = [0.0] * len(self._items)
        self._appear_progress = 0.0
        self._dismiss_progress = -1.0
        self._start_time = time.monotonic()
        screen = QApplication.screenAt(QPoint(int(center_x), int(center_y)))
        if screen is None:
            screen = QApplication.primaryScreen()
        if screen is not None:
            area = screen.availableGeometry()
            # Keep the whole ring reachable on small/high-DPI displays.
            self._ring_diameter = min(self._ring_diameter, max(100, min(area.width(), area.height()) - _MARGIN * 2))
        size = self._ring_diameter + _MARGIN * 2
        half = size // 2
        wx, wy = int(center_x) - half, int(center_y) - half
        if screen is not None:
            wx = max(area.left(), min(wx, area.right() - size + 1))
            wy = max(area.top(), min(wy, area.bottom() - size + 1))
        self.setFixedSize(size, size)
        self.move(wx, wy)
        # Keep every action on screen even when opened near a screen edge.
        self._center = QPointF(half, half)
        self._apply_input_mask(self._visual_scale())
        self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, not interactive)
        self.show()
        self.raise_()
        self._tick_timer.start()
        self.update()

    def global_center(self):
        return self.mapToGlobal(QPoint(round(self._center.x()), round(self._center.y())))

    def hide_ring(self) -> None:
        import time
        QToolTip.hideText()
        if not self.isVisible():
            self.fully_hidden.emit()
            return
        if self._dismiss_progress >= 0:
            return
        self._dismiss_progress = 0.0
        self._dismiss_time = time.monotonic()
        if not self._tick_timer.isActive():
            self._tick_timer.start()

    def set_highlighted_sector(self, index: int) -> None:
        self._highlighted_sector = index
        self.update()

    def accumulate_rawxy(self, dx: int, dy: int) -> None:
        if self._rawxy_offset is not None:
            x, y = self._rawxy_offset
            self._rawxy_offset = (x + dx, y + dy)

    @property
    def current_sector(self) -> int:
        return self._highlighted_sector

    def _bubble_radius(self) -> float:
        count = max(1, len(self._items))
        orbit = self._ring_diameter * 0.315
        return min(self._ring_diameter * 0.175, orbit * math.sin(math.pi / count) * 0.82) if count > 1 else 49.0

    def _content_position(self, index: int, count: int) -> QPointF:
        angle = 2.0 * math.pi * index / max(1, count)
        orbit = self._ring_diameter * 0.315
        return QPointF(self._center.x() + orbit * math.sin(angle),
                       self._center.y() - orbit * math.cos(angle))

    def _visual_scale(self) -> float:
        if self._dismiss_progress >= 0:
            return 1.0 - 0.10 * self._dismiss_progress
        return 0.72 + 0.28 * _ease_out_back(self._appear_progress)

    def _apply_input_mask(self, scale=1.0) -> None:
        # Only the circles and center receive mouse events. Empty areas pass
        # through to the app underneath; the existing Windows hook closes us.
        region = QRegion()
        for index in range(len(self._items)):
            pos = self._content_position(index, len(self._items))
            pos = QPointF(self._center.x() + (pos.x() - self._center.x()) * scale,
                          self._center.y() + (pos.y() - self._center.y()) * scale)
            radius = (self._bubble_radius() + 4) * scale
            region = region.united(QRegion(int(pos.x() - radius), int(pos.y() - radius),
                                           int(radius * 2 + 1), int(radius * 2 + 1),
                                           QRegion.RegionType.Ellipse))
        center_radius = 23 * scale
        region = region.united(QRegion(int(self._center.x() - center_radius),
                                       int(self._center.y() - center_radius),
                                       int(center_radius * 2 + 1), int(center_radius * 2 + 1),
                                       QRegion.RegionType.Ellipse))
        self.setMask(region)

    def _unscaled(self, local):
        scale = self._visual_scale()
        return QPointF(self._center.x() + (local.x() - self._center.x()) / scale,
                       self._center.y() + (local.y() - self._center.y()) / scale)

    def _item_at(self, local) -> int:
        local = self._unscaled(local)
        for index in range(len(self._items)):
            pos = self._content_position(index, len(self._items))
            if math.hypot(local.x() - pos.x(), local.y() - pos.y()) <= self._bubble_radius() + 4:
                return index
        return -1

    def contains_global(self, global_pos) -> bool:
        local = self.mapFromGlobal(global_pos)
        if self._item_at(local) >= 0:
            return True
        local = self._unscaled(local)
        return math.hypot(local.x() - self._center.x(), local.y() - self._center.y()) <= 23

    def mousePressEvent(self, event) -> None:
        if not self._interactive or event.button() != Qt.MouseButton.LeftButton:
            event.ignore()
            return
        local = event.position()
        sector = self._item_at(local)
        if sector >= 0:
            self._interactive = False  # Ignore double clicks during the transition.
            self.action_selected.emit(sector)
        elif math.hypot(self._unscaled(local).x() - self._center.x(),
                        self._unscaled(local).y() - self._center.y()) <= 23:
            self._interactive = False
            (self.back_requested if self._has_parent else self.cancelled).emit()
        else:
            self.cancelled.emit()
        event.accept()

    def _cursor_to_sector(self, global_pos) -> int:
        local = self.mapFromGlobal(global_pos)
        return self._item_at(local)

    def paintEvent(self, _event) -> None:
        if not self._items:
            return
        painter = QPainter(self)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        if self._dismiss_progress >= 0:
            painter.setOpacity(max(0.0, 1.0 - self._dismiss_progress))
        scale = self._visual_scale()
        painter.translate(self._center)
        painter.scale(scale, scale)
        painter.translate(-self._center)

        radius = self._bubble_radius()
        for index, item in enumerate(self._items):
            pos = self._content_position(index, len(self._items))
            active = self._sector_alphas[index] if index < len(self._sector_alphas) else 0.0
            shadow = QRadialGradient(pos, radius + 8)
            shadow.setColorAt(0.0, QColor(5, 12, 23, 115))
            shadow.setColorAt(1.0, QColor(5, 12, 23, 0))
            painter.setPen(Qt.PenStyle.NoPen)
            painter.setBrush(shadow)
            painter.drawEllipse(pos, radius + 7, radius + 7)
            glass = QLinearGradient(pos.x(), pos.y() - radius, pos.x(), pos.y() + radius)
            glass.setColorAt(0, QColor(68, int(102 + 66 * active), int(130 + 22 * active), 220))
            glass.setColorAt(0.48, QColor(31, int(55 + 46 * active), int(76 + 20 * active), 225))
            glass.setColorAt(1, QColor(16, int(32 + 40 * active), int(47 + 17 * active), 235))
            painter.setBrush(glass)
            painter.setPen(QPen(QColor(160, 255, 218, int(65 + 130 * active)), 1.4))
            painter.drawEllipse(pos, radius, radius)
            # A soft highlight across the top edge suggests curved glass.
            painter.setBrush(Qt.BrushStyle.NoBrush)
            painter.setPen(QPen(QColor(255, 255, 255, 75), 1.1))
            painter.drawArc(QRectF(pos.x()-radius+3, pos.y()-radius+3,
                                   2*radius-6, 2*radius-6), 28*16, 124*16)
            compact = len(self._items) > 6 and active < 0.2
            self._draw_icon(painter, QPointF(pos.x(), pos.y() if compact else pos.y() - 10), str(item.get("id", "")), bool(item.get("folder")))
            if not compact and radius >= 28:
                font = QFont(self._label_font)
                font.setPixelSize(10 if radius < 42 else 11)
                painter.setFont(font)
                painter.setPen(QColor(239, 249, 250, 245))
                label_rect = QRectF(pos.x()-radius+5, pos.y()+5, radius*2-10, max(0, radius-9))
                painter.save()
                clip = QPainterPath()
                clip.addEllipse(pos, radius - 2, radius - 2)
                painter.setClipPath(clip)
                painter.drawText(label_rect, Qt.AlignmentFlag.AlignHCenter | Qt.AlignmentFlag.AlignTop | Qt.TextFlag.TextWordWrap,
                                 str(item.get("label", "")))
                painter.restore()
            if item.get("folder"):
                painter.setPen(QPen(QColor(115, 255, 197, 230), 1.7))
                x, y = pos.x()+radius*0.58, pos.y()-radius*0.58
                painter.drawLine(QPointF(x-2, y-4), QPointF(x+2, y))
                painter.drawLine(QPointF(x+2, y), QPointF(x-2, y+4))

        painter.setBrush(QColor(12, 24, 35, 205))
        painter.setPen(QPen(QColor(166, 244, 221, 105), 1.0))
        painter.drawEllipse(self._center, 19, 19)
        painter.setPen(QPen(QColor(202, 255, 234, 225), 1.8))
        if self._has_parent:
            painter.drawLine(QPointF(self._center.x()+5, self._center.y()), QPointF(self._center.x()-5, self._center.y()))
            painter.drawLine(QPointF(self._center.x()-5, self._center.y()), QPointF(self._center.x(), self._center.y()-5))
            painter.drawLine(QPointF(self._center.x()-5, self._center.y()), QPointF(self._center.x(), self._center.y()+5))
        else:
            painter.drawLine(QPointF(self._center.x()-4, self._center.y()-4), QPointF(self._center.x()+4, self._center.y()+4))
            painter.drawLine(QPointF(self._center.x()+4, self._center.y()-4), QPointF(self._center.x()-4, self._center.y()+4))
        painter.end()

    @staticmethod
    def _draw_icon(painter, center: QPointF, action_id: str, is_folder: bool) -> None:
        painter.save()
        painter.translate(center)
        pen = QPen(QColor(238, 255, 250, 242), 1.8)
        pen.setCapStyle(Qt.PenCapStyle.RoundCap)
        pen.setJoinStyle(Qt.PenJoinStyle.RoundJoin)
        painter.setPen(pen)
        painter.setBrush(Qt.BrushStyle.NoBrush)
        if action_id.startswith("screenshot"):
            painter.drawRoundedRect(QRectF(-12, -7, 24, 17), 3, 3)
            painter.drawEllipse(QPointF(0, 1), 4, 4)
            painter.drawLine(QPointF(-7, -7), QPointF(-4, -10))
            painter.drawLine(QPointF(-4, -10), QPointF(2, -10))
        elif is_folder:
            path = QPainterPath(QPointF(-12, -5))
            path.lineTo(-12, 9); path.lineTo(12, 9); path.lineTo(12, -4)
            path.lineTo(0, -4); path.lineTo(-3, -8); path.lineTo(-12, -8); path.closeSubpath()
            painter.drawPath(path)
        elif action_id == "none":
            painter.drawLine(QPointF(-8, 0), QPointF(8, 0))
            painter.drawLine(QPointF(0, -8), QPointF(0, 8))
        elif action_id in ("copy", "cut"):
            painter.drawRoundedRect(QRectF(-7, -6, 17, 16), 2, 2)
            painter.drawLine(QPointF(-11, 5), QPointF(-11, -10))
            painter.drawLine(QPointF(-11, -10), QPointF(4, -10))
        elif action_id == "paste":
            painter.drawRoundedRect(QRectF(-10, -8, 20, 19), 2, 2)
            painter.drawRoundedRect(QRectF(-5, -11, 10, 5), 2, 2)
            painter.drawLine(QPointF(-5, 0), QPointF(5, 0))
            painter.drawLine(QPointF(-5, 5), QPointF(3, 5))
        elif action_id == "undo":
            path = QPainterPath(QPointF(-9, -3)); path.cubicTo(0, -10, 11, -5, 9, 5); path.lineTo(5, 9)
            painter.drawPath(path)
            painter.drawLine(QPointF(-9, -3), QPointF(-5, -9))
            painter.drawLine(QPointF(-9, -3), QPointF(-3, -1))
        elif action_id.startswith("custom:"):
            painter.drawRoundedRect(QRectF(-12, -8, 24, 16), 3, 3)
            painter.drawLine(QPointF(-7, -3), QPointF(7, -3))
            painter.drawLine(QPointF(-7, 1), QPointF(7, 1))
            painter.drawLine(QPointF(-5, 5), QPointF(5, 5))
        elif action_id.startswith("smart:"):
            path = QPainterPath(QPointF(2, -11)); path.lineTo(-8, 2); path.lineTo(-1, 2)
            path.lineTo(-3, 11); path.lineTo(9, -3); path.lineTo(2, -3); path.closeSubpath()
            painter.drawPath(path)
        elif action_id in ("teams_toggle_mic", "zoom_toggle_mic"):
            painter.drawRoundedRect(QRectF(-4, -11, 8, 15), 4, 4)
            painter.drawArc(QRectF(-8, -6, 16, 14), 180 * 16, 180 * 16)
            painter.drawLine(QPointF(0, 8), QPointF(0, 11))
            painter.drawLine(QPointF(-5, 11), QPointF(5, 11))
        elif action_id in ("teams_toggle_video", "zoom_toggle_video"):
            painter.drawRoundedRect(QRectF(-11, -7, 15, 14), 2, 2)
            path = QPainterPath(QPointF(4, -4)); path.lineTo(11, -8); path.lineTo(11, 8); path.lineTo(4, 4)
            painter.drawPath(path)
        elif action_id == "teams_raise_hand":
            path = QPainterPath(QPointF(-7, 9)); path.lineTo(-10, 0); path.lineTo(-6, -2)
            path.lineTo(-5, -9); path.lineTo(-2, -9); path.lineTo(-2, -2)
            path.lineTo(0, -11); path.lineTo(3, -10); path.lineTo(3, -2)
            path.lineTo(6, -8); path.lineTo(9, -6); path.lineTo(8, 4); path.lineTo(4, 10)
            painter.drawPath(path)
        elif action_id == "excel_toggle_filter":
            path = QPainterPath(QPointF(-11, -9)); path.lineTo(11, -9); path.lineTo(3, 0)
            path.lineTo(3, 9); path.lineTo(-3, 11); path.lineTo(-3, 0); path.closeSubpath()
            painter.drawPath(path)
        elif action_id in ("browser_back", "browser_forward", "prev_tab", "next_tab"):
            sign = -1 if action_id in ("browser_back", "prev_tab") else 1
            painter.drawLine(QPointF(-10, 0), QPointF(10, 0))
            painter.drawLine(QPointF(sign * 10, 0), QPointF(sign * 3, -7))
            painter.drawLine(QPointF(sign * 10, 0), QPointF(sign * 3, 7))
        elif action_id in ("volume_up", "volume_down", "volume_mute"):
            path = QPainterPath(QPointF(-11, -4)); path.lineTo(-6, -4); path.lineTo(0, -9)
            path.lineTo(0, 9); path.lineTo(-6, 4); path.lineTo(-11, 4); path.closeSubpath()
            painter.drawPath(path)
            painter.drawLine(QPointF(4, 0), QPointF(12, 0))
            if action_id == "volume_up": painter.drawLine(QPointF(8, -4), QPointF(8, 4))
        elif action_id in ("task_view", "mission_control", "app_expose"):
            painter.drawRoundedRect(QRectF(-11, -7, 18, 14), 2, 2)
            painter.drawLine(QPointF(-6, -11), QPointF(11, -11))
            painter.drawLine(QPointF(11, -11), QPointF(11, 3))
        elif action_id in ("win_d", "show_desktop"):
            painter.drawRoundedRect(QRectF(-12, -9, 24, 16), 2, 2)
            painter.drawLine(QPointF(0, 7), QPointF(0, 11))
            painter.drawLine(QPointF(-6, 11), QPointF(6, 11))
        elif action_id == "play_pause":
            path = QPainterPath(QPointF(-10, -10)); path.lineTo(0, 0); path.lineTo(-10, 10); path.closeSubpath()
            painter.drawPath(path)
            painter.drawLine(QPointF(5, -9), QPointF(5, 9))
            painter.drawLine(QPointF(10, -9), QPointF(10, 9))
        else:
            painter.drawEllipse(QPointF(-7, 0), 1.5, 1.5)
            painter.drawEllipse(QPointF(0, 0), 1.5, 1.5)
            painter.drawEllipse(QPointF(7, 0), 1.5, 1.5)
        painter.restore()

    def _on_tick(self) -> None:
        import time
        now = time.monotonic()
        if self._rawxy_offset is not None:
            sector = angle_to_sector(*self._rawxy_offset, len(self._items))
        else:
            sector = self._cursor_to_sector(QCursor.pos())
        if sector != self._target_sector:
            self._target_sector = sector
            self.sector_changed.emit(sector)
            if self._interactive and len(self._items) > 6:
                if 0 <= sector < len(self._items):
                    QToolTip.showText(QCursor.pos() + QPoint(18, 18), str(self._items[sector].get("label", "")), self)
                else:
                    QToolTip.hideText()
        repaint = False
        was_appearing = self._appear_progress < 1.0
        if was_appearing:
            self._appear_progress = min(1.0, (now - self._start_time) / _APPEAR_SECONDS)
            repaint = True
        for index, value in enumerate(self._sector_alphas):
            target = 1.0 if index == sector else 0.0
            updated = value + max(-0.16, min(0.16, target - value))
            if abs(updated - value) > 0.001:
                self._sector_alphas[index] = updated
                repaint = True
        self._highlighted_sector = self._target_sector
        if self._dismiss_progress >= 0:
            self._dismiss_progress = min(1.0, (now - self._dismiss_time) / _DISMISS_SECONDS)
            repaint = True
            if self._dismiss_progress >= 1.0:
                self._tick_timer.stop()
                self._rawxy_offset = None
                self.hide()
                self.fully_hidden.emit()
                return
        if repaint:
            if was_appearing or self._dismiss_progress >= 0:
                self._apply_input_mask(self._visual_scale())
            self.update()
