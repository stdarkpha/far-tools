#include <QGuiApplication>
#include <QPainterPath>
#include <QQuickItem>
#include <QQuickWindow>
#include <QWaylandClientExtension>
#include <wayland-client.h>

#ifdef WHEEL_BLUR
#include <KWindowEffects>
#include <QtMath>

// Canvas uses clockwise radians; QPainterPath uses counterclockwise degrees.
static QRegion wedgeRegion(QQuickItem *item) {
  const auto arcRect = [](qreal radius) {
    return QRectF(-radius, -radius, 2 * radius, 2 * radius);
  };
  const auto outer = arcRect(item->property("outerRadius").toReal());
  const auto inner = arcRect(item->property("innerRadius").toReal());
  const auto a = qRadiansToDegrees(item->property("outerAngle").toReal());
  const auto b = qRadiansToDegrees(item->property("innerAngle").toReal());
  const auto corner = item->property("corner").toReal();
  QPainterPath path;
  path.arcMoveTo(outer, a);
  path.arcTo(outer, a, -2 * a);
  path.arcTo(inner, -b, 2 * b);
  path.closeSubpath();
  if (corner > 0) {
    QPainterPathStroker stroke;
    stroke.setJoinStyle(Qt::RoundJoin);
    stroke.setWidth(2 * corner);
    path = path.united(stroke.createStroke(path));
  }
  auto transform = item->itemTransform(item->window()->contentItem(), nullptr);
  transform.translate(item->width() / 2, item->height() / 2);
  transform.rotateRadians(item->property("direction").toReal());
  return QRegion(path.toFillPolygon(transform).toPolygon());
}

static void collectGlass(QQuickItem *item, QRegion &region) {
  if (!item->isVisible() || item->scale() <= 0)
    return;
  if (item->objectName() == "wheelGlass") {
    region += wedgeRegion(item);
    return;
  }
  for (auto *child : item->childItems())
    collectGlass(child, region);
}
#endif

// Inspect Qt's existing registry without opening another Wayland connection.
class LayerProbe final : public QWaylandClientExtension {
public:
  LayerProbe() : QWaylandClientExtension(4) { initialize(); }
  const wl_interface *extensionInterface() const override {
    static const wl_interface protocol{
        "zwlr_layer_shell_v1", 4, 0, nullptr, 0, nullptr};
    return &protocol;
  }
  void bind(wl_registry *, int, int version) override {
    supported = version >= 4;
  }
  bool supported = false;
};

extern "C" bool wheel_layer_supported() {
  return QGuiApplication::platformName().startsWith("wayland") &&
         LayerProbe().supported;
}

// Use layout coordinates, not animated scale: the hit targets stay fixed.
static void collectAreas(QQuickItem *item, QPointF origin,
                         QList<QRect> &areas) {
  if (!item->isVisible())
    return;
  origin += item->position();
  if (item->objectName() == "wheelHitArea") {
    areas.append(QRectF(origin, item->size()).toAlignedRect());
    return;
  }
  for (auto *child : item->childItems())
    collectAreas(child, origin, areas);
}

extern "C" void wheel_install_mask() {
  for (auto *window : QGuiApplication::allWindows()) {
    auto *wheel = qobject_cast<QQuickWindow *>(window);
    if (!wheel || wheel->objectName() != "fartoolsWheel")
      continue;
#ifdef WHEEL_BLUR
    // An empty enabled region means full-window blur, not zero blur.
    QObject::connect(wheel, &QQuickWindow::afterAnimating, wheel,
                     [wheel, previous = QRegion()]() mutable {
                       QRegion region;
                       collectGlass(wheel->contentItem(), region);
                       if (region == previous)
                         return;
                       previous = region;
                       KWindowEffects::enableBlurBehind(
                           wheel, !region.isEmpty(), region);
                     });
#endif
    // Track changes to the action rail on the GUI thread.
    QObject::connect(wheel, &QQuickWindow::afterAnimating, wheel,
                     [wheel, previous = QList<QRect>()]() mutable {
                       QList<QRect> areas;
                       collectAreas(wheel->contentItem(), {}, areas);
                       if (areas == previous || areas.isEmpty())
                         return;
                       previous = areas;
                       QRegion mask;
                       for (const auto &rect : areas) {
                         QPainterPath path;
                         const int radius = rect.width() == rect.height()
                                                ? rect.width() / 2
                                                : qMin(24, rect.height() / 2);
                         path.addRoundedRect(rect, radius, radius);
                         mask += QRegion(path.toFillPolygon().toPolygon());
                       }
                       wheel->setMask(mask);
                     });
    return;
  }
}
