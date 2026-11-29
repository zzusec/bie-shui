import AppKit
import CoreGraphics
import Foundation

let outputURL = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Assets/AppIcon.png")
let size = 1024
let width = size
let height = size

guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(
          data: nil,
          width: width,
          height: height,
          bitsPerComponent: 8,
          bytesPerRow: 0,
          space: colorSpace,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ) else {
    fatalError("Unable to create CGContext")
}

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r / 255.0, g / 255.0, b / 255.0, a])!
}

func squirclePath(in rect: CGRect, cornerRadius: CGFloat) -> CGPath {
    let nsPath = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
    let cgPath = CGMutablePath()
    var points = [NSPoint](repeating: .zero, count: 3)
    for i in 0 ..< nsPath.elementCount {
        let type = nsPath.element(at: i, associatedPoints: &points)
        switch type {
        case .moveTo:
            cgPath.move(to: points[0])
        case .lineTo:
            cgPath.addLine(to: points[0])
        case .curveTo, .cubicCurveTo:
            cgPath.addCurve(to: points[2], control1: points[0], control2: points[1])
        case .quadraticCurveTo:
            cgPath.addQuadCurve(to: points[1], control: points[0])
        case .closePath:
            cgPath.closeSubpath()
        @unknown default:
            break
        }
    }
    return cgPath
}

let center = CGPoint(x: 512, y: 512)
let cardRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let cardRadius: CGFloat = 185.4
let cardPath = squirclePath(in: cardRect, cornerRadius: cardRadius)

// 1. macOS 原生标准悬浮阴影
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 38, color: rgba(15, 23, 42, 0.18))
ctx.addPath(cardPath)
ctx.setFillColor(rgba(255, 255, 255, 1))
ctx.fillPath()
ctx.restoreGState()

// 2. 极简浅瓷白圆角底板（与 v1.5 App 窗口材质和色调统一）
ctx.saveGState()
ctx.addPath(cardPath)
ctx.clip()

let cardGrad = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        rgba(253, 254, 255, 1), // Top: 纯净亮白
        rgba(235, 240, 246, 1)  // Bottom: 柔和冷雾灰
    ] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawLinearGradient(
    cardGrad,
    start: CGPoint(x: 512, y: 924),
    end: CGPoint(x: 512, y: 100),
    options: []
)

// 顶部微高光与极细外缘边界
let insetBorderPath = squirclePath(in: cardRect.insetBy(dx: 2, dy: 2), cornerRadius: cardRadius - 2)
ctx.addPath(insetBorderPath)
ctx.setLineWidth(4)
ctx.setStrokeColor(rgba(255, 255, 255, 0.90))
ctx.strokePath()

ctx.addPath(cardPath)
ctx.setLineWidth(2)
ctx.setStrokeColor(rgba(15, 23, 42, 0.08))
ctx.strokePath()
ctx.restoreGState()

// 3. 中央柔和内环面（无黑线，纯净无杂色）
let innerDiscRadius: CGFloat = 248
let innerDiscRect = CGRect(
    x: center.x - innerDiscRadius,
    y: center.y - innerDiscRadius,
    width: innerDiscRadius * 2,
    height: innerDiscRadius * 2
)
ctx.saveGState()
ctx.setFillColor(rgba(255, 255, 255, 0.65))
ctx.fillEllipse(in: innerDiscRect)
ctx.restoreGState()

// 4. 圆环倒计时底轨（与 App 主界面圆环同款比例）
let ringRadius: CGFloat = 248
let ringWidth: CGFloat = 60

ctx.saveGState()
ctx.setStrokeColor(rgba(218, 225, 235, 0.92))
ctx.setLineWidth(ringWidth)
ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()
ctx.restoreGState()

// 5. 标志性翠绿倒计时进度环（顺时针约 278°）
let startAngle: CGFloat = .pi / 2.0
let endAngle: CGFloat = .pi / 2.0 - (.pi * 1.54)

let arcPath = CGMutablePath()
arcPath.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
let strokedArc = arcPath.copy(
    strokingWithWidth: ringWidth,
    lineCap: .round,
    lineJoin: .round,
    miterLimit: 10
)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgba(18, 183, 106, 0.28))
ctx.addPath(strokedArc)
ctx.setFillColor(rgba(18, 183, 106, 1))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(strokedArc)
ctx.clip()
let emeraldGrad = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        rgba(38, 222, 134, 1),
        rgba(18, 183, 106, 1), // App 主色 #12B76A
        rgba(10, 148, 84, 1)
    ] as CFArray,
    locations: [0.0, 0.55, 1.0]
)!
ctx.drawLinearGradient(
    emeraldGrad,
    start: CGPoint(x: center.x - ringRadius, y: center.y + ringRadius),
    end: CGPoint(x: center.x + ringRadius, y: center.y - ringRadius),
    options: []
)
ctx.restoreGState()

// 进度环前端纯白指示点
let tipPoint = CGPoint(
    x: center.x + cos(endAngle) * ringRadius,
    y: center.y + sin(endAngle) * ringRadius
)
ctx.saveGState()
ctx.setFillColor(rgba(255, 255, 255, 0.96))
ctx.fillEllipse(in: CGRect(x: tipPoint.x - 13, y: tipPoint.y - 13, width: 26, height: 26))
ctx.restoreGState()

// 6. 中央核心图形：极简深石板色 MacBook 轮廓 + 屏幕中央翠绿常亮圆点（代表 MacBook 保持唤醒运行）
// 6a. 屏幕外框（圆角矩形）
let lidWidth: CGFloat = 216
let lidHeight: CGFloat = 142
let lidRect = CGRect(
    x: center.x - lidWidth / 2,
    y: center.y - lidHeight / 2 + 16,
    width: lidWidth,
    height: lidHeight
)
let lidStroke: CGFloat = 18
let lidPath = CGPath(roundedRect: lidRect, cornerWidth: 22, cornerHeight: 22, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 12, color: rgba(15, 23, 42, 0.12))
ctx.addPath(lidPath)
ctx.setStrokeColor(rgba(30, 41, 59, 1)) // #1E293B
ctx.setLineWidth(lidStroke)
ctx.strokePath()
ctx.restoreGState()

// 6b. 键盘底座（胶囊横条）
let baseWidth: CGFloat = 268
let baseHeight: CGFloat = 20
let baseRect = CGRect(
    x: center.x - baseWidth / 2,
    y: lidRect.minY - baseHeight - 8,
    width: baseWidth,
    height: baseHeight
)
let basePath = CGPath(roundedRect: baseRect, cornerWidth: 10, cornerHeight: 10, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: rgba(15, 23, 42, 0.12))
ctx.addPath(basePath)
ctx.setFillColor(rgba(30, 41, 59, 1))
ctx.fillPath()
ctx.restoreGState()

// 6c. 屏幕正中翠绿唤醒呼吸灯圆点（与外圈翠绿进度环呼应）
let dotCenter = CGPoint(x: lidRect.midX, y: lidRect.midY)
let glowRadius: CGFloat = 34
ctx.saveGState()
ctx.setFillColor(rgba(18, 183, 106, 0.18))
ctx.fillEllipse(in: CGRect(
    x: dotCenter.x - glowRadius,
    y: dotCenter.y - glowRadius,
    width: glowRadius * 2,
    height: glowRadius * 2
))
ctx.restoreGState()

let coreDotRadius: CGFloat = 17
ctx.saveGState()
ctx.setFillColor(rgba(18, 183, 106, 1))
ctx.fillEllipse(in: CGRect(
    x: dotCenter.x - coreDotRadius,
    y: dotCenter.y - coreDotRadius,
    width: coreDotRadius * 2,
    height: coreDotRadius * 2
))
ctx.restoreGState()

guard let cgImage = ctx.makeImage() else {
    fatalError("Unable to make CGImage")
}

let rep = NSBitmapImageRep(cgImage: cgImage)
rep.size = NSSize(width: width, height: height)
guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode PNG")
}
try pngData.write(to: outputURL)
print("Generated icon:", outputURL.path)
