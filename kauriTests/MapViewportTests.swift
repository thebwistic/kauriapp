import CoreGraphics
import Testing
@testable import kauri

/// The map's layout and zoom maths (pure).
struct MapViewportTests {
    let area = CGRect(x: 100, y: 50, width: 800, height: 600)

    @Test func centreOfWorldIsCentreOfArea() {
        let vp = MapViewport(area: area)
        let p = vp.point(x: 0.5, y: 0.5)
        #expect(p == CGPoint(x: area.midX, y: area.midY))
    }

    @Test func mapKeepsItsShapeInAnyArea() {
        // Same nodes in a wide and a tall area: the ratio of their gaps must match.
        func ratio(_ a: CGRect) -> CGFloat {
            let vp = MapViewport(area: a)
            let p0 = vp.point(x: 0.2, y: 0.2), p1 = vp.point(x: 0.8, y: 0.8)
            return (p1.x - p0.x) / (p1.y - p0.y)
        }
        let wide = ratio(CGRect(x: 0, y: 0, width: 1200, height: 600))
        let tall = ratio(CGRect(x: 0, y: 0, width: 600, height: 1200))
        #expect(abs(wide - tall) < 0.0001)
    }

    @Test func wholeMapFitsInsideArea() {
        for a in [CGRect(x: 0, y: 0, width: 1200, height: 500), CGRect(x: 0, y: 0, width: 400, height: 1000)] {
            let vp = MapViewport(area: a)
            let tl = vp.point(x: 0, y: 0), br = vp.point(x: 1, y: 1)
            #expect(tl.x >= a.minX - 0.001 && tl.y >= a.minY - 0.001)
            #expect(br.x <= a.maxX + 0.001 && br.y <= a.maxY + 0.001)
        }
    }

    @Test func pinchKeepsThePointUnderYourFingers() {
        let start = MapViewport(area: area, zoom: 1.2, pan: CGSize(width: 30, height: -20))
        let anchor = CGPoint(x: 300, y: 420)
        // Which normalised spot is under the anchor before zooming?
        let s = start.scale
        let nx = (anchor.x - area.midX - start.pan.width) / (s * MapViewport.world.width) + 0.5
        let ny = (anchor.y - area.midY - start.pan.height) / (s * MapViewport.world.height) + 0.5

        let newPan = MapViewport.pan(keeping: anchor, fromZoom: 1.2, pan: start.pan, toZoom: 3, area: area)
        let after = MapViewport(area: area, zoom: 3, pan: newPan).point(x: Double(nx), y: Double(ny))
        #expect(abs(after.x - anchor.x) < 0.001)
        #expect(abs(after.y - anchor.y) < 0.001)
    }

    @Test func zoomResistsPastLimitsButNeverJumps() {
        #expect(MapViewport.rubberBandZoom(2) == 2)
        let over = MapViewport.rubberBandZoom(MapViewport.maxZoom * 2)
        #expect(over > MapViewport.maxZoom && over < MapViewport.maxZoom * 2)
        let under = MapViewport.rubberBandZoom(MapViewport.minZoom / 2)
        #expect(under < MapViewport.minZoom && under > MapViewport.minZoom / 2)
        // Continuous at the limit.
        #expect(abs(MapViewport.rubberBandZoom(MapViewport.maxZoom) - MapViewport.maxZoom) < 0.0001)
    }

    @Test func panIsLimitedSoTheMapStaysOnScreen() {
        let far = CGSize(width: 10_000, height: -10_000)
        let clamped = MapViewport.clampPan(far, zoom: 1, area: area)
        let limit = MapViewport.panLimit(zoom: 1, area: area)
        #expect(clamped.width == limit.width && clamped.height == -limit.height)
        // More zoom → more room to pan.
        #expect(MapViewport.panLimit(zoom: 3, area: area).width > limit.width)
    }

    @Test func layoutAreaLeavesRoomForSafeAreasAndCard() {
        let a = MapViewport.layoutArea(full: CGSize(width: 1194, height: 834),
                                       safeLeading: 300, safeTop: 70, safeTrailing: 0, safeBottom: 20,
                                       insetBottom: 270)
        #expect(a.minX > 300)
        #expect(a.minY > 70)
        #expect(a.maxY < 834 - 20 - 270)
    }

    @Test func newMapNamesAreUnique() {
        #expect(StudyMap.uniqueNewName(existing: []) == "New map")
        #expect(StudyMap.uniqueNewName(existing: ["New map"]) == "New map 2")
        #expect(StudyMap.uniqueNewName(existing: ["New map", "New map 2"]) == "New map 3")
    }
}

struct MapContentFitTests {
    @Test func dotsFillTheAreaWhenFittedToContent() {
        let area = CGRect(x: 0, y: 0, width: 500, height: 1000)   // narrow portrait
        let dots = [CGPoint(x: 0.2, y: 0.3), CGPoint(x: 0.8, y: 0.6)]
        let content = MapViewport.content(of: dots)
        let whole = MapViewport(area: area)
        let fitted = MapViewport(area: area, content: content)
        #expect(fitted.scale > whole.scale)
        // Content still fits inside the area.
        let tl = fitted.point(x: content.minX, y: content.minY)
        let br = fitted.point(x: content.maxX, y: content.maxY)
        #expect(tl.x >= -0.001 && br.x <= area.maxX + 0.001)
        #expect(tl.y >= -0.001 && br.y <= area.maxY + 0.001)
    }

    @Test func noDotsMeansWholeWorld() {
        #expect(MapViewport.content(of: []) == CGRect(x: 0, y: 0, width: 1, height: 1))
    }
}
